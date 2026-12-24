#!/usr/bin/env python3
"""从 LeeeSe/MessAuto parser.rs 的 test_cases 生成 Swift 测试数据 cases.swift。"""
import pathlib
import re

SRC = pathlib.Path('/Users/zliz/.hermes/cache/scratch/MessAuto/src/parser.rs')
OUT = pathlib.Path(__file__).with_name('cases.swift')

src = SRC.read_text()
start = src.index('let test_cases = vec![')
end = src.index('];', start)
block = src[start:end]

pat = re.compile(
    r'\(\s*"((?:[^"\\]|\\.)*)"\s*,\s*(?:Some\(\s*"((?:[^"\\]|\\.)*)"\s*\.to_string\(\)\s*\)|None)\s*,?\s*\)',
    re.S,
)
cases = [(m.group(1), m.group(2)) for m in pat.finditer(block)]


def unescape_rust(s):
    out, i = [], 0
    mapping = {'n': '\n', 't': '\t', 'r': '\r', '"': '"', '\\': '\\', "'": "'", '0': '\0'}
    while i < len(s):
        c = s[i]
        if c == '\\' and i + 1 < len(s):
            n = s[i + 1]
            if n in mapping:
                out.append(mapping[n])
                i += 2
                continue
        out.append(c)
        i += 1
    return ''.join(out)


def swift_escape(s):
    return (s.replace('\\', '\\\\').replace('"', '\\"')
             .replace('\n', '\\n').replace('\t', '\\t').replace('\r', '\\r'))


lines = [
    '// 由 gen_cases.py 从 LeeeSe/MessAuto parser.rs 自动生成，勿手改',
    f'// 用例数: {len(cases)}',
    'let cases: [(String, String?)] = [',
]
for inp, exp in cases:
    u_inp = unescape_rust(inp)
    if exp is None:
        lines.append(f'    ("{swift_escape(u_inp)}", nil),')
    else:
        lines.append(f'    ("{swift_escape(u_inp)}", "{swift_escape(unescape_rust(exp))}"),')
lines.append(']')

OUT.write_text('\n'.join(lines) + '\n')
print('cases:', len(cases))
