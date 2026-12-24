// CodeParser M1 测试壳（用例在 cases.swift，由 gen_cases.py 从上游 parser.rs 生成）
import Foundation

var passed = 0
var failures: [(input: String, expected: String?, actual: String?)] = []

for (input, expected) in cases {
    let actual = CodeParser.extract(from: input)
    if actual == expected {
        passed += 1
    } else {
        failures.append((input, expected, actual))
    }
}

print("总测试数: \(cases.count) · 通过: \(passed) · 失败: \(failures.count)")
if !failures.isEmpty {
    for f in failures {
        print("---")
        print("输入: \(f.input.prefix(120))")
        print("期望: \(f.expected ?? "nil")  实际: \(f.actual ?? "nil")")
    }
    exit(1)
}
print("✅ 全部通过")
