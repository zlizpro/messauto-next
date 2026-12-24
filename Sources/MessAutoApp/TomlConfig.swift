//
//  TomlConfig.swift
//  MessAutoApp
//
//  config.toml 读写（与上游 MessAuto 同路径同字段，新增 listen_notifications / language）。
//  路径：~/Library/Application Support/messauto/config.toml
//

import Foundation
import MessAutoCore

struct AppConfig: Equatable {
    var autoPaste = false
    var autoEnter = false
    var directInput = false
    var launchAtLogin = false
    var listenMessage = true
    var listenEmail = true
    var listenNotifications = true
    var floatingWindow = true
    var verificationKeywords: [String] = CodeParser.defaultKeywords
    var verificationRegex: String = CodeParser.defaultRegex
    var version: Int = 1
    /// system | zh-Hans | en（独立版新增的可选字段，上游会忽略未知键）
    var language: String = "system"

    func toSettings() -> MessAutoSettings {
        MessAutoSettings(autoPaste: autoPaste,
                          autoEnter: autoEnter,
                          directInput: directInput,
                          floatingWindow: floatingWindow,
                          listenMessages: listenMessage,
                          listenMail: listenEmail,
                          listenNotifications: listenNotifications,
                          keywords: verificationKeywords,
                          regex: verificationRegex)
    }
}

// MARK: - 迷你 TOML

enum TomlValue: Equatable {
    case bool(Bool)
    case string(String)
    case int(Int)
    case strings([String])
}

enum Toml {
    static func parse(_ text: String) -> [String: TomlValue] {
        var result: [String: TomlValue] = [:]
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var i = 0
        while i < lines.count {
            let line = stripComment(lines[i]).trimmingCharacters(in: .whitespaces)
            i += 1
            guard !line.isEmpty, let eq = line.firstIndex(of: "=") else { continue }
            let key = line[..<eq].trimmingCharacters(in: .whitespaces)
            var valueText = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
            // 多行数组
            while valueText.hasPrefix("[") && bracketBalance(valueText) > 0 && i < lines.count {
                let next = stripComment(lines[i]).trimmingCharacters(in: .whitespaces)
                i += 1
                valueText += " " + next
            }
            if let value = parseValue(valueText) {
                result[key] = value
            }
        }
        return result
    }

    static func encode(_ c: AppConfig) -> String {
        var lines: [String] = []
        lines.append("auto_paste = \(c.autoPaste)")
        lines.append("auto_enter = \(c.autoEnter)")
        lines.append("direct_input = \(c.directInput)")
        lines.append("launch_at_login = \(c.launchAtLogin)")
        lines.append("listen_message = \(c.listenMessage)")
        lines.append("listen_email = \(c.listenEmail)")
        lines.append("listen_notifications = \(c.listenNotifications)")
        lines.append("floating_window = \(c.floatingWindow)")
        lines.append("verification_keywords = [\(c.verificationKeywords.map(quote).joined(separator: ", "))]")
        lines.append("verification_regex = \(quote(c.verificationRegex))")
        lines.append("version = \(c.version)")
        lines.append("language = \(quote(c.language))")
        return lines.joined(separator: "\n") + "\n"
    }

    static func quote(_ s: String) -> String {
        var out = "\""
        for ch in s {
            switch ch {
            case "\\": out += "\\\\"
            case "\"": out += "\\\""
            case "\n": out += "\\n"
            case "\t": out += "\\t"
            case "\r": out += "\\r"
            default: out.append(ch)
            }
        }
        return out + "\""
    }

    // MARK: - 内部

    private static func stripComment(_ line: String) -> String {
        var inDouble = false, inSingle = false, escaped = false
        var out = ""
        for ch in line {
            if escaped {
                out.append(ch)
                escaped = false
                continue
            }
            if inDouble && ch == "\\" {
                out.append(ch)
                escaped = true
                continue
            }
            if ch == "\"" && !inSingle {
                inDouble.toggle()
                out.append(ch)
                continue
            }
            if ch == "'" && !inDouble {
                inSingle.toggle()
                out.append(ch)
                continue
            }
            if ch == "#" && !inDouble && !inSingle { break }
            out.append(ch)
        }
        return out
    }

    private static func bracketBalance(_ s: String) -> Int {
        var balance = 0, inDouble = false, inSingle = false, escaped = false
        for ch in s {
            if escaped {
                escaped = false
                continue
            }
            if inDouble && ch == "\\" {
                escaped = true
                continue
            }
            if ch == "\"" && !inSingle {
                inDouble.toggle()
                continue
            }
            if ch == "'" && !inDouble {
                inSingle.toggle()
                continue
            }
            if inDouble || inSingle { continue }
            if ch == "[" { balance += 1 } else if ch == "]" { balance -= 1 }
        }
        return balance
    }

    private static func parseValue(_ text: String) -> TomlValue? {
        let t = text.trimmingCharacters(in: .whitespaces)
        if t == "true" { return .bool(true) }
        if t == "false" { return .bool(false) }
        if t.hasPrefix("\"") { return parseDoubleQuoted(t).map { .string($0) } }
        if t.hasPrefix("'"), t.hasSuffix("'"), t.count >= 2 {
            return .string(String(t.dropFirst().dropLast()))
        }
        if t.hasPrefix("[") && t.hasSuffix("]") {
            return .strings(parseArray(t))
        }
        if let n = Int(t) { return .int(n) }
        return nil
    }

    private static func parseDoubleQuoted(_ s: String) -> String? {
        guard s.count >= 2, s.hasPrefix("\""), s.hasSuffix("\"") else { return nil }
        let inner = String(s.dropFirst().dropLast())
        var out = ""
        var escaped = false
        for ch in inner {
            if escaped {
                switch ch {
                case "n": out.append("\n")
                case "t": out.append("\t")
                case "r": out.append("\r")
                case "\"": out.append("\"")
                case "\\": out.append("\\")
                default: out.append(ch)
                }
                escaped = false
            } else if ch == "\\" {
                escaped = true
            } else {
                out.append(ch)
            }
        }
        return out
    }

    private static func parseArray(_ text: String) -> [String] {
        let inner = String(text.dropFirst().dropLast())
        var items: [String] = []
        var current = ""
        var inDouble = false, inSingle = false, escaped = false
        for ch in inner {
            if escaped {
                current.append(ch)
                escaped = false
                continue
            }
            if inDouble && ch == "\\" {
                current.append(ch)
                escaped = true
                continue
            }
            if ch == "\"" && !inSingle {
                inDouble.toggle()
                current.append(ch)
                continue
            }
            if ch == "'" && !inDouble {
                inSingle.toggle()
                current.append(ch)
                continue
            }
            if ch == "," && !inDouble && !inSingle {
                items.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
                continue
            }
            current.append(ch)
        }
        let tail = current.trimmingCharacters(in: .whitespaces)
        if !tail.isEmpty { items.append(tail) }
        return items.compactMap { item -> String? in
            switch parseValue(item) {
            case .string(let s)?: return s
            case .int(let n)?: return String(n)
            default: return nil
            }
        }
    }
}

// MARK: - 配置存储

final class TomlConfigStore {
    static let supportDir: URL = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("messauto", isDirectory: true)
    static var configURL: URL { supportDir.appendingPathComponent("config.toml") }
    static var logURL: URL {
        supportDir.appendingPathComponent("logs", isDirectory: true).appendingPathComponent("app.log")
    }

    /// 读取 config.toml；不存在则用默认值并创建。缺字段按默认值。
    func load() -> AppConfig {
        var config = AppConfig()
        let url = Self.configURL
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            save(config)
            return config
        }
        let values = Toml.parse(text)
        if case .bool(let v)? = values["auto_paste"] { config.autoPaste = v }
        if case .bool(let v)? = values["auto_enter"] { config.autoEnter = v }
        if case .bool(let v)? = values["direct_input"] { config.directInput = v }
        if case .bool(let v)? = values["launch_at_login"] { config.launchAtLogin = v }
        if case .bool(let v)? = values["listen_message"] { config.listenMessage = v }
        if case .bool(let v)? = values["listen_email"] { config.listenEmail = v }
        if case .bool(let v)? = values["listen_notifications"] { config.listenNotifications = v }
        if case .bool(let v)? = values["floating_window"] { config.floatingWindow = v }
        if case .strings(let v)? = values["verification_keywords"], !v.isEmpty { config.verificationKeywords = v }
        if case .string(let v)? = values["verification_regex"], !v.isEmpty { config.verificationRegex = v }
        if case .int(let v)? = values["version"] { config.version = v }
        if case .string(let v)? = values["language"] { config.language = v }
        return config
    }

    func save(_ config: AppConfig) {
        do {
            try FileManager.default.createDirectory(at: Self.supportDir, withIntermediateDirectories: true)
            try Toml.encode(config).write(to: Self.configURL, atomically: true, encoding: .utf8)
        } catch {
            FileLog.shared.info("config save failed: \(error)")
        }
    }
}
