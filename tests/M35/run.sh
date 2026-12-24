#!/bin/sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HOME/dev/MessAutoSwift/Sources/MessAutoCore"
OUT="${TMPDIR:-/tmp}/messauto_m35_tests"
swiftc -O "$SRC/CodeParser.swift" "$SRC/FileEventWatcher.swift" "$SRC/NotificationMonitor.swift" "$HERE/main.swift" -o "$OUT"
"$OUT"
