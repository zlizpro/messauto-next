#!/bin/sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HOME/dev/MessAutoSwift/Sources/MessAutoCore/CodeParser.swift"
OUT="${TMPDIR:-/tmp}/messauto_code_parser_tests"
swiftc -O "$SRC" "$HERE/cases.swift" "$HERE/main.swift" -o "$OUT"
"$OUT"
