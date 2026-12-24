//
//  MessAutoSettings.swift
//  MessAutoCore
//
//  宿主与内核之间的设置快照：
//    檐雀插件版从 Defaults 映射；码上独立版从 config.toml 映射。
//

import Foundation

public struct MessAutoSettings: Equatable {
    public var autoPaste: Bool
    public var autoEnter: Bool
    public var directInput: Bool
    public var floatingWindow: Bool
    public var listenMessages: Bool
    public var listenMail: Bool
    public var listenNotifications: Bool
    public var keywords: [String]
    public var regex: String

    public init(autoPaste: Bool = false,
                autoEnter: Bool = false,
                directInput: Bool = false,
                floatingWindow: Bool = true,
                listenMessages: Bool = true,
                listenMail: Bool = true,
                listenNotifications: Bool = true,
                keywords: [String] = CodeParser.defaultKeywords,
                regex: String = CodeParser.defaultRegex) {
        self.autoPaste = autoPaste
        self.autoEnter = autoEnter
        self.directInput = directInput
        self.floatingWindow = floatingWindow
        self.listenMessages = listenMessages
        self.listenMail = listenMail
        self.listenNotifications = listenNotifications
        self.keywords = keywords
        self.regex = regex
    }
}
