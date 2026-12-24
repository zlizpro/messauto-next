#!/bin/sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HOME/dev/MessAutoSwift/Sources/MessAutoCore"
OUT="${TMPDIR:-/tmp}/messauto_m3_tests"
swiftc -O "$SRC/CodeParser.swift" "$SRC/MIMEParser.swift" "$SRC/EmlxParser.swift" "$SRC/FileEventWatcher.swift" "$SRC/MailMonitor.swift" "$HERE/main.swift" -o "$OUT"
"$OUT"
