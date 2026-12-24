//
//  DebugDump.swift
//  MessAutoApp
//
//  诊断工具：--dump-messages 打印信息库最近几条消息的解析结果（需要 FDA 由 App 进程读 chat.db）。
//

import Foundation
import SQLite3
import MessAutoCore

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
