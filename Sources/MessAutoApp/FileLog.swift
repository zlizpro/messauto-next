//
//  FileLog.swift
//  MessAutoApp
//
//  日志：~/Library/Application Support/messauto/logs/app.log（与上游同路径）。
//

import Foundation

final class FileLog {
    static let shared = FileLog()
    private let queue = DispatchQueue(label: "com.sining.messauto.log")
    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()

    private init() {}

    func info(_ message: String) {
        queue.async { [weak self] in
            guard let self else { return }
            let line = "[\(self.formatter.string(from: Date()))] \(message)\n"
            Self.append(line, to: TomlConfigStore.logURL)
            if isatty(STDERR_FILENO) != 0 {
                fputs(line, stderr)
            }
        }
    }

    func ensureFile() {
        queue.sync { Self.append("", to: TomlConfigStore.logURL) }
    }

    private static func append(_ text: String, to url: URL) {
        let fm = FileManager.default
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !fm.fileExists(atPath: url.path) {
            fm.createFile(atPath: url.path, contents: nil)
        }
        guard let handle = try? FileHandle(forWritingTo: url) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data(text.utf8))
    }
}
