//
//  L10n.swift
//  MessAutoApp
//
//  中英双语：跟随系统 / 简体中文 / English（config.toml 的 language 字段）。
//

import Foundation
import MessAutoCore

enum L10n {
    static var language: String = "system" {
        didSet {
            switch language {
            case "zh-Hans": MessAutoCoreLocale.forceChinese = true
            case "en": MessAutoCoreLocale.forceChinese = false
            default: MessAutoCoreLocale.forceChinese = nil
            }
        }
    }

    static func t(_ zh: String, _ en: String) -> String {
        MessAutoCoreLocale.t(zh, en)
    }
}
