// M3 邮件链路测试：MIMEParser / EmlxParser / MailMonitor
import Foundation

var passed = 0
var failed = 0
func check(_ condition: Bool, _ name: String) {
    if condition { passed += 1; print("  ✓ \(name)") }
    else { failed += 1; print("  ✗ \(name)") }
}

func code(of mail: String) -> String? {
    guard let text = MIMEParser.extractPlainText(from: Data(mail.utf8)) else { return nil }
    return CodeParser.extract(from: text)
}

func makeEmlx(_ message: String) -> Data {
    let m = Data(message.utf8)
    var d = Data("\(m.count)\n".utf8)
    d.append(m)
    d.append(Data("<?xml version=\"1.0\"?><plist version=\"1.0\"><dict><key>flags</key><integer>0</integer></dict></plist>".utf8))
    return d
}

print("A. MIMEParser")

// 1. 纯文本
let plainMail = "From: a@b.com\r\nTo: c@d.com\r\nSubject: code\r\nContent-Type: text/plain; charset=UTF-8\r\n\r\n【测试】您的验证码为 123456，5分钟内有效。"
check(code(of: plainMail) == "123456", "纯文本邮件")

// 2. multipart/alternative：text/plain(base64) 优先于 text/html
let b64Plain = "44CQ5rWL6K+V44CR6aqM6K+B56CBIDY1NDMyMe+8jOivt+WLv+azhOmcsg=="
let multipartMail = "From: x@y.com\r\nMIME-Version: 1.0\r\nContent-Type: multipart/alternative; boundary=\"BOUND1\"\r\n\r\n--BOUND1\r\nContent-Type: text/plain; charset=UTF-8\r\nContent-Transfer-Encoding: base64\r\n\r\n\(b64Plain)\r\n--BOUND1\r\nContent-Type: text/html; charset=UTF-8\r\n\r\n<html><body>验证码 999999</body></html>\r\n--BOUND1--\r\n"
check(code(of: multipartMail) == "654321", "multipart/alternative + base64（取 text/plain，不取 html 里的 999999）")

// 3. quoted-printable + GBK + 软换行
let gbkMail = "Content-Type: text/plain; charset=GBK\r\nContent-Transfer-Encoding: quoted-printable\r\n\r\n=C4=FA=B5=C4=D1=E9=D6=A4=C2=EB=CA=C7 246810=A3=AC10=B7=D6=D6=D3=C4=DA=D3=D0=\n=D0=A7=A1=A3"
let gbkText = MIMEParser.extractPlainText(from: Data(gbkMail.utf8))
check(gbkText?.contains("您的验证码是 246810") == true, "quoted-printable + GBK 解码正确")
check(gbkText.flatMap { CodeParser.extract(from: $0) } == "246810", "GBK 邮件验证码 246810")

// 4. 折行头部
let foldedMail = "From: a@b.com\r\nContent-Type: text/plain;\r\n\tcharset=\"utf-8\"\r\n\r\n【测试】验证码 135790，请勿泄露。"
check(code(of: foldedMail) == "135790", "折行 Content-Type 头部")

// 5. 只有 text/html → 去标签兜底
let htmlMail = "Content-Type: text/html; charset=UTF-8\r\n\r\n<html><body><div style=\"font-family:Arial\">【测试】验证码：<b>112233</b></div></body></html>"
check(code(of: htmlMail) == "112233", "仅 text/html → 去标签兜底")

// 5b. 主题含关键词、正文只有数字（真实 QQ 邮箱 HTML 邮件）→ 主题 + 正文合并提取
let subjectMail = "Subject: =?UTF-8?B?5rWL6K+V6aqM6K+B56CB?=\r\nContent-Type: text/html; charset=UTF-8\r\n\r\n<html><body><style>p{color:red}</style><p>221133</p><p>5分钟内有效</p></body></html>"
check(MIMEParser.subject(from: Data(subjectMail.utf8)) == "测试验证码", "Subject RFC2047 解码")
let subjectCombined = (MIMEParser.subject(from: Data(subjectMail.utf8)) ?? "") + "\n" + (MIMEParser.extractPlainText(from: Data(subjectMail.utf8)) ?? "")
check(CodeParser.extract(from: subjectCombined) == "221133", "主题关键词 + 正文数字 → 提取 221133")

// 5c. 邮箱路径过滤（中文本地化收件箱）
check(MailMonitor.isInboxPath("/x/V10/u/收件箱.mbox/m/1.emlx"), "收件箱.mbox 识别为收件箱")
check(!MailMonitor.isInboxPath("/x/V10/u/Junk.mbox/m/1.emlx"), "Junk.mbox 排除")
check(!MailMonitor.isInboxPath("/x/V10/u/已删除邮件.mbox/m/1.emlx"), "已删除邮件.mbox 排除")

// 5d. 新关键词 / 4 位 / 字母数字混合 / 时限短语兜底（方案 1 + 方案 2）
check(CodeParser.extract(from: "您的校验码：4821，请勿泄露") == "4821", "校验码 + 4 位数字")
check(CodeParser.extract(from: "安全码 A7B9C2 请勿泄露") == "A7B9C2", "安全码 + 字母数字混合")
check(CodeParser.extract(from: "确认码：ab12cd，10分钟内有效") == "ab12cd", "确认码 + 小写字母数字")
check(CodeParser.extract(from: "OTP: 9K3M") == "9K3M", "英文 OTP 关键词 + 4 位字母数字")
check(CodeParser.extract(from: "Your passcode is 482913") == "482913", "英文 passcode 关键词")
check(CodeParser.extract(from: "221133 5分钟内有效 发自我的手机") == "221133", "无关键词 → 时限短语兜底")
check(CodeParser.extract(from: "482913 expires in 5 minutes") == "482913", "无关键词 → 英文时限兜底")
check(CodeParser.extract(from: "221133 5分钟内有效 发自我的手机", allowFallback: false) == nil, "关闭兜底时无关键词返回 nil")

// 6. 既没有 text/plain 也没有 text/html
let binaryMail = "Content-Type: application/pdf\r\nContent-Transfer-Encoding: base64\r\n\r\nJVBERi0xLjQ=\r\n"
check(MIMEParser.extractPlainText(from: Data(binaryMail.utf8)) == nil, "无文本部件 → nil")

// 7. 有正文但没验证码
let nocodeMail = "Content-Type: text/plain; charset=UTF-8\r\n\r\nhello world, see you soon."
let nocodeText = MIMEParser.extractPlainText(from: Data(nocodeMail.utf8))
check(nocodeText != nil && CodeParser.extract(from: nocodeText!) == nil, "有正文无验证码 → nil")
check(MIMEParser.extractPlainText(from: Data("no header at all".utf8)) == nil, "无头无体结构 → nil")

print("B. EmlxParser")
let emlx = makeEmlx(plainMail)
check(EmlxParser.messageData(from: emlx) == Data(plainMail.utf8), "emlx 首行字节数拆分")
check(EmlxParser.plainText(from: emlx).flatMap { CodeParser.extract(from: $0) } == "123456", "emlx → 正文 → 123456")
check(EmlxParser.messageData(from: Data("abc\nnot a number".utf8)) == nil, "非法 emlx → nil")

print("C. MailMonitor")
let tmpRoot = NSTemporaryDirectory() + "messauto_m3_" + UUID().uuidString
try! FileManager.default.createDirectory(atPath: tmpRoot, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(atPath: tmpRoot) }

// V* 探测
let base1 = tmpRoot + "/Mail1"
for sub in ["V9", "V10", "V11", "Foo", "V", "Vabc"] {
    try! FileManager.default.createDirectory(atPath: base1 + "/" + sub, withIntermediateDirectories: true)
}
check(MailMonitor.latestVersionDirectory(in: base1) == base1 + "/V11", "V* 最高版本 → V11")
let base2 = tmpRoot + "/Mail2"
try! FileManager.default.createDirectory(atPath: base2 + "/V2", withIntermediateDirectories: true)
check(MailMonitor.latestVersionDirectory(in: base2) == base2 + "/V2", "只有 V2 → V2")
let base3 = tmpRoot + "/Mail3"
try! FileManager.default.createDirectory(atPath: base3, withIntermediateDirectories: true)
check(MailMonitor.latestVersionDirectory(in: base3) == nil, "空目录 → nil")
check(MailMonitor.latestVersionDirectory(in: tmpRoot + "/nope") == nil, "不存在目录 → nil")

// .emlx 文件读取
let emlxPath = tmpRoot + "/one.emlx"
try! emlx.write(to: URL(fileURLWithPath: emlxPath))
check(EmlxParser.plainText(atPath: emlxPath).flatMap { CodeParser.extract(from: $0) } == "123456", "读 .emlx 文件 → 123456")

// MailMonitor 集成：FSEvents 盯 V10 → INBOX.mbox 里的新 .emlx → onMailText
let base4 = tmpRoot + "/Mail4"
let v10 = base4 + "/V10"
let inboxDir = v10 + "/00/INBOX.mbox/1/Data/Messages"
try! FileManager.default.createDirectory(atPath: inboxDir, withIntermediateDirectories: true)

let monitor = MailMonitor(baseDir: base4)
let sem = DispatchSemaphore(value: 0)
let lock = NSLock()
var captured: [String] = []
monitor.onMailText = { text in
    lock.lock(); captured.append(text); lock.unlock()
    sem.signal()
}
check(monitor.start(), "MailMonitor.start 成功")
check(monitor.versionDir == v10, "versionDir = V10")

let mail2 = "From: q@w.com\r\nContent-Type: text/plain; charset=UTF-8\r\n\r\n【测试】验证码 778899，请勿泄露。"
try! makeEmlx(mail2).write(to: URL(fileURLWithPath: inboxDir + "/2.emlx"))
let waited = sem.wait(timeout: .now() + 5) == .success
lock.lock(); let firstText = captured.first; lock.unlock()
check(waited, "FSEvents 收到新 .emlx 事件")
check(firstText.flatMap { CodeParser.extract(from: $0) } == "778899", "回调正文 → 778899")

// .tmp / .partial.emlx 规范化
let mail3 = "Content-Type: text/plain; charset=UTF-8\r\n\r\n【测试】验证码 445566，请勿泄露。"
try! makeEmlx(mail3).write(to: URL(fileURLWithPath: inboxDir + "/3.emlx"))
monitor.consider(inboxDir + "/3.emlx.tmp")
lock.lock(); let textsAfterTmp = captured; lock.unlock()
check(textsAfterTmp.contains(where: { CodeParser.extract(from: $0) == "445566" }), ".emlx.tmp 规范化后处理")

// 非 INBOX.mbox 忽略
let junkDir = v10 + "/Junk/Data/Messages"
try! FileManager.default.createDirectory(atPath: junkDir, withIntermediateDirectories: true)
try! makeEmlx(mail3).write(to: URL(fileURLWithPath: junkDir + "/4.emlx"))
monitor.consider(junkDir + "/4.emlx")
lock.lock(); let afterJunk = captured.count; lock.unlock()
check(afterJunk == textsAfterTmp.count, "非 INBOX.mbox 的 .emlx 被忽略")

// 同一文件重复事件去重
let firstProcess = monitor.process(path: inboxDir + "/2.emlx")
check(firstProcess == nil, "同文件（同大小同 mtime）重复处理被去重")

monitor.stop()

print("M3 测试: 通过 \(passed) · 失败 \(failed)")
exit(failed == 0 ? 0 : 1)
