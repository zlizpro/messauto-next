// M3.5 通知中心监听源测试：NotificationMonitor
import Foundation
import SQLite3

var passed = 0
var failed = 0
func check(_ condition: Bool, _ name: String) {
    if condition { passed += 1; print("  ✓ \(name)") }
    else { failed += 1; print("  ✗ \(name)") }
}

let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

func openSQLite(_ path: String) -> OpaquePointer {
    var db: OpaquePointer?
    precondition(sqlite3_open(path, &db) == SQLITE_OK)
    return db!
}
func exec(_ db: OpaquePointer, _ sql: String) {
    var err: UnsafeMutablePointer<CChar>?
    if sqlite3_exec(db, sql, nil, nil, &err) != SQLITE_OK, let err {
        print("SQL 错误: \(String(cString: err))")
        sqlite3_free(err)
    }
}

func plist(app: String, req: [String: Any]) -> Data {
    let root: [String: Any] = ["app": app, "date": Date(timeIntervalSinceReferenceDate: 700_000_000), "req": req]
    return try! PropertyListSerialization.data(fromPropertyList: root, format: .binary, options: 0)
}

func insertRecord(_ db: OpaquePointer, recID: Int64, appID: Int64, data: Data?, delivered: Double?) {
    var stmt: OpaquePointer?
    precondition(sqlite3_prepare_v2(db, "INSERT INTO record (rec_id, app_id, data, delivered_date) VALUES (?, ?, ?, ?);", -1, &stmt, nil) == SQLITE_OK)
    sqlite3_bind_int64(stmt, 1, recID)
    sqlite3_bind_int64(stmt, 2, appID)
    if let data {
        data.withUnsafeBytes { _ = sqlite3_bind_blob(stmt, 3, $0.baseAddress, Int32(data.count), SQLITE_TRANSIENT) }
    } else {
        sqlite3_bind_null(stmt, 3)
    }
    if let delivered { sqlite3_bind_double(stmt, 4, delivered) } else { sqlite3_bind_null(stmt, 4) }
    precondition(sqlite3_step(stmt) == SQLITE_DONE)
    sqlite3_finalize(stmt)
}

let schema = """
    CREATE TABLE app (app_id INTEGER PRIMARY KEY, identifier TEXT);
    CREATE TABLE record (rec_id INTEGER PRIMARY KEY, app_id INTEGER, uuid BLOB, data BLOB,
                         request_date REAL, request_last_date REAL, delivered_date REAL,
                         presented INTEGER, style INTEGER);
    """

print("A. candidateDBPaths")
let candidates = NotificationMonitor.candidateDBPaths()
check(candidates.count == 2, "两个候选路径")
check(candidates[0].hasSuffix("Library/Group Containers/group.com.apple.usernoted/db2/db"), "首选：group container（macOS 15+）")
check(candidates[1].hasSuffix("com.apple.notificationcenter/db2/db"), "备选：DARWIN_USER_DIR 路径（macOS 14-）")

print("B. parsePlist")
let p1 = plist(app: "com.tdesktop.Telegram", req: ["titl": "Telegram", "subt": "Login", "body": "Code: 777888"])
let parsed1 = NotificationMonitor.parsePlist(p1)
check(parsed1?.title == "Telegram" && parsed1?.subtitle == "Login" && parsed1?.body == "Code: 777888", "req → titl/subt/body")
let pAlias: [String: Any] = ["title": "T", "subtitle": "S", "body": "B"]
let aliasData = try! PropertyListSerialization.data(fromPropertyList: pAlias, format: .binary, options: 0)
let parsedAlias = NotificationMonitor.parsePlist(aliasData)
check(parsedAlias?.title == "T" && parsedAlias?.body == "B", "无 req → root 自身 + title/subtitle 别名")
let emptyData = try! PropertyListSerialization.data(fromPropertyList: [String: Any](), format: .binary, options: 0)
check(NotificationMonitor.parsePlist(emptyData) == nil, "空 plist → nil")
check(NotificationMonitor.parsePlist(Data("garbage".utf8)) == nil, "非 plist → nil")

print("C. NotificationMonitor")
let tmpRoot = NSTemporaryDirectory() + "messauto_m35_" + UUID().uuidString
let dbDir = tmpRoot + "/db2"
try! FileManager.default.createDirectory(atPath: dbDir, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(atPath: tmpRoot) }
let dbPath = dbDir + "/db"

do {
    let db = openSQLite(dbPath)
    exec(db, schema)
    exec(db, "INSERT INTO app (app_id, identifier) VALUES (1, 'com.tdesktop.Telegram'), (2, 'com.apple.Mail'), (3, 'com.zliz.eavesparrow');")
    insertRecord(db, recID: 1, appID: 1, data: plist(app: "com.tdesktop.Telegram", req: ["body": "old code 111111"]), delivered: 700_000_000)
    insertRecord(db, recID: 2, appID: 2, data: plist(app: "com.apple.Mail", req: ["body": "mail code 222222"]), delivered: 700_000_000)
    sqlite3_close(db)
}

let monitor = NotificationMonitor(dbPath: dbPath)
check(monitor.establishWatermark() == true, "establishWatermark 成功")
check(monitor.watermark == 2, "水位 = 2")
check(monitor.poll().isEmpty, "对齐后首轮 poll 为空（不回扫）")

// 新通知：Telegram 验证码
do {
    let db = openSQLite(dbPath)
    insertRecord(db, recID: 3, appID: 1,
                 data: plist(app: "com.tdesktop.Telegram", req: ["titl": "Telegram", "body": "Your login code is 777888"]),
                 delivered: 700_000_123)
    sqlite3_close(db)
}
let got = monitor.poll()
check(got.count == 1, "新通知 1 条")
check(got.first?.recID == 3 && got.first?.appIdentifier == "com.tdesktop.Telegram", "recID / app 正确")
check(got.first?.title == "Telegram" && got.first?.body.contains("777888") == true, "title / body 正确")
check(got.first.flatMap { CodeParser.extract(from: $0.searchableText) } == "777888", "searchableText → 777888")
check(got.first?.deliveredDate == Date(timeIntervalSinceReferenceDate: 700_000_123), "deliveredDate = 2001 参考日期秒数")
check(monitor.poll().isEmpty, "水位推进后再次 poll 为空")

// 跳过 Mail / 自身通知，但水位照推
do {
    let db = openSQLite(dbPath)
    insertRecord(db, recID: 4, appID: 2, data: plist(app: "com.apple.Mail", req: ["body": "mail code 333333"]), delivered: 700_000_200)
    insertRecord(db, recID: 5, appID: 3, data: plist(app: "com.zliz.eavesparrow", req: ["body": "self 444444"]), delivered: 700_000_201)
    sqlite3_close(db)
}
let skipped = monitor.poll()
check(skipped.isEmpty, "Mail / 檐雀自身通知被跳过")
check(monitor.watermark == 5, "跳过的行水位照推到 5")

// 别名键 + 无 req 的 plist 也能解析
do {
    let db = openSQLite(dbPath)
    insertRecord(db, recID: 6, appID: 1, data: aliasData, delivered: 700_000_300)
    sqlite3_close(db)
}
let aliasGot = monitor.poll()
check(aliasGot.count == 1 && aliasGot.first?.title == "T" && aliasGot.first?.body == "B", "别名键 / 无 req 解析")

// 空 payload 跳过，水位推进
do {
    let db = openSQLite(dbPath)
    insertRecord(db, recID: 7, appID: 1, data: emptyData, delivered: 700_000_400)
    sqlite3_close(db)
}
check(monitor.poll().isEmpty && monitor.watermark == 7, "空 payload 跳过，水位到 7")

// 水位守卫：库一开始不存在（模拟无 FDA）→ 恢复后第一轮只对齐不回扫
let laterDir = tmpRoot + "/later"
let laterPath = laterDir + "/db"
let m2 = NotificationMonitor(dbPath: laterPath)
check(m2.establishWatermark() == false, "库不可读 → establish 失败")
check(m2.poll().isEmpty && !m2.isWatermarkReady, "未就绪 poll 空且不就绪")
try! FileManager.default.createDirectory(atPath: laterDir, withIntermediateDirectories: true)
do {
    let db = openSQLite(laterPath)
    exec(db, schema)
    exec(db, "INSERT INTO app (app_id, identifier) VALUES (1, 'com.tdesktop.Telegram');")
    insertRecord(db, recID: 1, appID: 1, data: plist(app: "com.tdesktop.Telegram", req: ["body": "old 111111"]), delivered: 700_000_000)
    sqlite3_close(db)
}
check(m2.poll().isEmpty, "恢复后第一轮只对齐、不返回旧通知")
check(m2.isWatermarkReady == true && m2.watermark == 1, "水位就绪 = 1")
do {
    let db = openSQLite(laterPath)
    insertRecord(db, recID: 2, appID: 1, data: plist(app: "com.tdesktop.Telegram", req: ["body": "new 999999"]), delivered: 700_000_100)
    sqlite3_close(db)
}
let m2got = m2.poll()
check(m2got.count == 1 && m2got.first?.body.contains("999999") == true, "后续新通知正常返回")

print("D. FSEvents 集成")
let sem = DispatchSemaphore(value: 0)
let lock = NSLock()
var received: [NotificationMonitor.Notification] = []
// 复用 monitor（水位 7）
monitor.onNotifications = { items in
    lock.lock(); received.append(contentsOf: items); lock.unlock()
    sem.signal()
}
check(monitor.start(), "NotificationMonitor.start 成功")
do {
    let db = openSQLite(dbPath)
    insertRecord(db, recID: 8, appID: 1, data: plist(app: "com.tdesktop.Telegram", req: ["body": "live code 246810"]), delivered: 700_000_500)
    sqlite3_close(db)
}
let waited = sem.wait(timeout: .now() + 5) == .success
lock.lock(); let receivedNow = received; lock.unlock()
check(waited, "FSEvents 收到通知库变化事件")
check(receivedNow.first.flatMap { CodeParser.extract(from: $0.searchableText) } == "246810", "回调 → 246810")
monitor.stop()

print("M3.5 测试: 通过 \(passed) · 失败 \(failed)")
exit(failed == 0 ? 0 : 1)
