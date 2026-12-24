//
//  DebugDump.swift
//  MessAutoApp
//
//  诊断工具：--dump-messages 打印信息库最近几条消息的解析结果（需要 FDA 由 App 进程读 chat.db）。
//

import Foundation
import SQLite3
import MessAutoCore

enum DebugMailInject {
    static var testDir: String? {
        guard let v10 = MailMonitor.latestVersionDirectory(in: MailMonitor.defaultBaseDir) else { return nil }
        return v10 + "/ZZTestINBOX.mbox"
    }

    /// 在真实 Mail V10 目录下写一个 .emlx（路径含 INBOX.mbox）→ 验证 FSEvents + MailMonitor + MIME + 悬浮窗整链
    static func inject(code: String = "556677", fromPath: String? = nil) -> String {
        guard let dir = testDir else { return "no Mail V10 dir found" }
        let path = dir + "/1.emlx"
        let emlx: Data
        if let fromPath, let src = FileManager.default.contents(atPath: fromPath) {
            emlx = src
        } else {
            let raw = "From: 码上测试 <test@example.com>\r\n"
                + "To: 测试 <test@example.com>\r\n"
                + "Subject: Mail Test\r\n"
                + "Date: Wed, 24 Dec 2026 13:30:00 +0800\r\n"
                + "MIME-Version: 1.0\r\n"
                + "Content-Type: text/plain; charset=utf-8\r\n"
                + "Content-Transfer-Encoding: 8bit\r\n"
                + "\r\n"
                + "【测试】验证码：\(code)，5分钟内有效\r\n"
            let rawData = Data(raw.utf8)
            emlx = Data("\(rawData.count)\n".utf8) + rawData
        }
        do {
            try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            try emlx.write(to: URL(fileURLWithPath: path), options: .atomic)
            return "wrote \(path) (\(emlx.count) bytes)"
        } catch {
            return "inject failed: \(error)"
        }
    }

    static func clean() -> String {
        guard let dir = testDir else { return "no Mail V10 dir found" }
        do {
            try FileManager.default.removeItem(atPath: dir)
            return "removed \(dir)"
        } catch {
            return "clean failed: \(error)"
        }
    }
}

enum DebugMailExport {
    /// 把 V10 里最新的几个 .emlx（不限邮箱目录）导出到 Application Support/messauto/maildebug 供本地分析
    static func exportRecent(limit: Int = 6) -> [String] {
        guard let v10 = MailMonitor.latestVersionDirectory(in: MailMonitor.defaultBaseDir) else { return ["no Mail V10 dir found"] }
        let fm = FileManager.default
        var files: [(String, Date, Int64)] = []
        if let en = fm.enumerator(atPath: v10) {
            while let rel = en.nextObject() as? String {
                guard rel.hasSuffix(".emlx") else { continue }
                let full = v10 + "/" + rel
                if let attrs = try? fm.attributesOfItem(atPath: full),
                   let m = attrs[.modificationDate] as? Date {
                    files.append((full, m, (attrs[.size] as? NSNumber)?.int64Value ?? 0))
                }
            }
        }
        files.sort { $0.1 > $1.1 }
        guard !files.isEmpty else { return ["no .emlx found"] }
        let outDir = TomlConfigStore.supportDir.appendingPathComponent("maildebug", isDirectory: true)
        try? fm.createDirectory(at: outDir, withIntermediateDirectories: true)
        var out: [String] = []
        var idx = 0
        for f in files.prefix(limit) {
            let dest = outDir.appendingPathComponent("\(idx).emlx")
            try? fm.removeItem(at: dest)
            let name = (f.0 as NSString).lastPathComponent
            do {
                try fm.copyItem(atPath: f.0, toPath: dest.path)
                out.append("#\(idx) \(f.0)  size=\(f.2)  mtime=\(f.1)")
                idx += 1
            } catch {
                out.append("#\(idx) copy failed: \(error) (\(name))")
                idx += 1
            }
        }
        return out
    }
}

enum DebugDump {
    static func dumpRecentMessages(limit: Int = 6) -> [String] {
        var out: [String] = []
        let path = MessagesMonitor.defaultDBPath
        var db: OpaquePointer?
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }
            return ["open chat.db failed"]
        }
        defer { sqlite3_close(db) }
        let sql = "SELECT m.ROWID, COALESCE(m.text,''), m.attributedBody FROM message m ORDER BY m.ROWID DESC LIMIT ?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return ["prepare failed"] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int(stmt, 1, Int32(limit))
        while sqlite3_step(stmt) == SQLITE_ROW {
            let rowid = sqlite3_column_int64(stmt, 0)
            let text: String = {
                if let c = sqlite3_column_text(stmt, 1) { return String(cString: c) }
                return ""
            }()
            var body = text
            var recovered = false
            if body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let blobPtr = sqlite3_column_blob(stmt, 2) {
                let n = Int(sqlite3_column_bytes(stmt, 2))
                if n > 0 {
                    let data = Data(bytes: blobPtr, count: n)
                    if let t = AttributedBodyParser.extractText(from: data) {
                        body = t
                        recovered = true
                    }
                }
            }
            let preview = body.prefix(70).replacingOccurrences(of: "\n", with: "¶")
            let code = CodeParser.extract(from: body)
            out.append("rowid=\(rowid) textLen=\(text.count) recovered=\(recovered) bodyLen=\(body.count) code=\(code ?? "nil") preview=\(preview)")
        }
        return out
    }
}
