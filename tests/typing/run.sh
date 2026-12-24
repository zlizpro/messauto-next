#!/bin/sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HOME/dev/MessAutoSwift/Sources/MessAutoCore"
OUT="${TMPDIR:-/tmp}/messauto_typing_probe"
swiftc -O "$SRC/MessAutoDelivery.swift" "$HERE/main.swift" -o "$OUT"
"$OUT"
