#!/bin/sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HOME/dev/MessAutoSwift/Sources/MessAutoCore"
OUT="${TMPDIR:-/tmp}/messauto_m2_tests"
swiftc -O "$SRC/AttributedBodyParser.swift" "$SRC/FileEventWatcher.swift" "$SRC/MessagesMonitor.swift" "$HERE/main.swift" -o "$OUT"
"$OUT"
