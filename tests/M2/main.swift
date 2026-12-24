// MessagesMonitor / AttributedBodyParser / FileEventWatcher 测试（M2）
import Foundation
import SQLite3

var passed = 0
var failed = 0
func check(_ condition: Bool, _ name: String) {
    if condition { passed += 1; print("  ✓ \(name)") }
    else { failed += 1; print("  ✗ \(name)") }
}

let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

// ---------- A. AttributedBodyParser ----------

func buildBlob(_ text: String) -> Data {
    var v: [UInt8] = [0x04, 0x0b]
    v += Array("streamtyped".utf8)
    v += [0x81, 0xe8, 0x03, 0x84, 0x01, 0x40, 0x84, 0x84, 0x84, 0x12]
    v += Array("NSAttributedString".utf8)
    v += [0x84, 0x84, 0x84, 0x08]
    v += Array("NSString".utf8)
    v += [0x01, 0x94, 0x84, 0x01, 0x2b]
    let bytes = Array(text.utf8)
    if bytes.count < 0x80 {
        v.append(UInt8(bytes.count))
    } else {
        v.append(0x81)
        let l = UInt16(bytes.count)
        v.append(UInt8(l & 0xff))
        v.append(UInt8((l >> 8) & 0xff))
    }
    v += bytes
    v += [0x86, 0x84, 0x02, 0x69, 0x49, 0x01, 0x2b, 0x03, 0x41, 0x42, 0x43]
    return Data(v)
}

func hexToData(_ hex: String) -> Data {
    var out = [UInt8]()
    var i = hex.startIndex
    while i < hex.endIndex {
        let j = hex.index(i, offsetBy: 2)
        out.append(UInt8(hex[i..<j], radix: 16)!)
        i = j
    }
    return Data(out)
}

print("A. AttributedBodyParser")
let shortText = "【某某银行】验证码 654321，5分钟内有效。"
check(AttributedBodyParser.extractText(from: buildBlob(shortText)) == shortText, "短中文正文")
let longText = "【测试】您的验证码为 123456，" + String(repeating: "细节说明", count: 80)
check(AttributedBodyParser.extractText(from: buildBlob(longText)) == longText, "长正文（0x81 两字节长度）")
check(AttributedBodyParser.extractText(from: Data()) == nil, "空二进制 nil")
check(AttributedBodyParser.extractText(from: Data([0x84, 0x84])) == nil, "无内容二进制 nil")
let sampleHex = "040B73747265616D747970656481E803840140848484124E5341747472696275746564537472696E67848484084E53537472696E67019484012B1CE38090E6B58BE8AF95E38091E9AA8CE8AF81E7A081203733373337338684026949"
check(AttributedBodyParser.extractText(from: hexToData(sampleHex)) == "【测试】验证码 737373", "真实形态样本（hex）")
let fallback = Data([0x84, 0x84, 0x84] + Array("hello world 888999".utf8) + [0x00, 0x00])
check(AttributedBodyParser.extractText(from: fallback)?.contains("888999") == true, "无 NSString 标记时兜底")

// ---------- B. MessagesMonitor ----------

print("B. MessagesMonitor")
let tmpRoot = NSTemporaryDirectory() + "messauto_m2_" + UUID().uuidString
try! FileManager.default.createDirectory(atPath: tmpRoot, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(atPath: tmpRoot) }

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
func insertMessage(_ db: OpaquePointer, text: String?, blob: Data?, handleID: Int64?) {
    var stmt: OpaquePointer?
    precondition(sqlite3_prepare_v2(db, "INSERT INTO message (text, attributedBody, handle_id) VALUES (?, ?, ?);", -1, &stmt, nil) == SQLITE_OK)
    if let text {
        sqlite3_bind_text(stmt, 1, text, -1, SQLITE_TRANSIENT)
    } else {
        sqlite3_bind_null(stmt, 1)
    }
    if let blob {
        blob.withUnsafeBytes { _ = sqlite3_bind_blob(stmt, 2, $0.baseAddress, Int32(blob.count), SQLITE_TRANSIENT) }
    } else {
        sqlite3_bind_null(stmt, 2)
    }
    if let handleID { sqlite3_bind_int64(stmt, 3, handleID) } else { sqlite3_bind_null(stmt, 3) }
    precondition(sqlite3_step(stmt) == SQLITE_DONE)
    sqlite3_finalize(stmt)
}

let dbPath = tmpRoot + "/chat.db"
do {
    let db = openSQLite(dbPath)
    exec(db, "CREATE TABLE message (ROWID INTEGER PRIMARY KEY AUTOINCREMENT, text TEXT, attributedBody BLOB, handle_id INTEGER, date INTEGER);")
    exec(db, "CREATE TABLE handle (ROWID INTEGER PRIMARY KEY AUTOINCREMENT, id TEXT);")
    exec(db, "INSERT INTO handle (ROWID, id) VALUES (1, '+861****0000');")
    insertMessage(db, text: "【旧】验证码 111111", blob: nil, handleID: 1)
    insertMessage(db, text: nil, blob: buildBlob("【旧】验证码 222222"), handleID: 1)
    sqlite3_close(db)
}

let monitor = MessagesMonitor(dbPath: dbPath, watchDir: tmpRoot)
check(monitor.establishWatermark() == true, "establishWatermark 成功")
check(monitor.watermark == 2, "水位 = 2")
check(monitor.poll().isEmpty, "对齐后首轮 poll 为空（不回扫）")

do {
    let db = openSQLite(dbPath)
    insertMessage(db, text: "【某某】验证码：333333，请勿泄露", blob: nil, handleID: 1)
    sqlite3_close(db)
}
let got = monitor.poll()
check(got.count == 1, "新消息 1 条")
check(got.first?.rowid == 3 && got.first?.body.contains("333333") == true, "rowid / 正文正确")
check(got.first?.handle == "+861****0000", "handle 读取")
check(monitor.poll().isEmpty, "水位推进后再次 poll 为空")

do {
    let db = openSQLite(dbPath)
    insertMessage(db, text: nil, blob: nil, handleID: nil) // ROWID 4：空
    insertMessage(db, text: nil, blob: buildBlob("【新】验证码 444444"), handleID: 1) // ROWID 5
    sqlite3_close(db)
}
let got2 = monitor.poll()
check(got2.count == 1 && got2.first?.rowid == 5 && got2.first?.body.contains("444444") == true, "attributedBody 兜底 + 空消息跳过")
check(monitor.watermark == 5, "水位推进到 5")

// 水位守卫：库一开始读不到（模拟无 FDA），权限恢复后第一轮只对齐、不回扫
let laterDir = tmpRoot + "/later"
let dbPath2 = laterDir + "/chat.db"
let m2 = MessagesMonitor(dbPath: dbPath2, watchDir: tmpRoot)
check(m2.establishWatermark() == false, "库不可读 → establish 失败")
check(m2.poll().isEmpty && !m2.isWatermarkReady, "未就绪 poll 返回空且不就绪")
try! FileManager.default.createDirectory(atPath: laterDir, withIntermediateDirectories: true)
do {
    let db = openSQLite(dbPath2)
    exec(db, "CREATE TABLE message (ROWID INTEGER PRIMARY KEY AUTOINCREMENT, text TEXT, attributedBody BLOB, handle_id INTEGER);")
    exec(db, "CREATE TABLE handle (ROWID INTEGER PRIMARY KEY AUTOINCREMENT, id TEXT);")
    insertMessage(db, text: "旧验证码 111111", blob: nil, handleID: nil)
    sqlite3_close(db)
}
check(m2.poll().isEmpty, "权限恢复后第一轮只对齐、不返回旧码")
check(m2.isWatermarkReady == true, "水位就绪")
do {
    let db = openSQLite(dbPath2)
    insertMessage(db, text: "新验证码 999999", blob: nil, handleID: nil)
    sqlite3_close(db)
}
let got3 = m2.poll()
check(got3.count == 1 && got3.first?.body.contains("999999") == true, "后续新消息正常返回")

// ---------- C. FileEventWatcher ----------

print("C. FileEventWatcher")
let wdir = tmpRoot + "/watch"
try! FileManager.default.createDirectory(atPath: wdir, withIntermediateDirectories: true)
let sem = DispatchSemaphore(value: 0)
let lock = NSLock()
var seen = false
let watcher = FileEventWatcher(paths: [wdir], latency: 0.05) { paths in
    if paths.contains(where: { $0.hasSuffix("b.txt") }) {
        lock.lock(); seen = true; lock.unlock()
        sem.signal()
    }
}
check(watcher.start(), "FSEvents 启动")
try! "hello".write(toFile: wdir + "/b.txt", atomically: true, encoding: .utf8)
let waited = sem.wait(timeout: .now() + 5) == .success
lock.lock(); let seenNow = seen; lock.unlock()
check(waited && seenNow, "FSEvents 文件事件到达")
watcher.stop()

print("M2 测试: 通过 \(passed) · 失败 \(failed)")
exit(failed == 0 ? 0 : 1)
