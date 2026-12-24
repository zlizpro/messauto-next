#!/bin/sh
# 码上（MessAuto Next）打包脚本：universal（arm64 + x86_64）→ 组装 码上.app → 自签 → 校验
set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

SIGN_ID="${SIGN_ID:-MessAuto Signing}"
APP="$ROOT/dist/码上.app"
BIN_NAME="Mashang"
ARCHS="--arch arm64 --arch x86_64"

echo "==> swift build -c release $ARCHS"
swift build -c release $ARCHS

BIN_DIR="$(swift build -c release $ARCHS --show-bin-path)"
BIN="$BIN_DIR/$BIN_NAME"
if [ ! -f "$BIN" ]; then
  echo "binary not found: $BIN" >&2
  exit 1
fi

echo "==> assemble $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$BIN_NAME"
cp "$ROOT/scripts/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/assets/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$ROOT/assets/MenuBarIconTemplate.png" "$APP/Contents/Resources/"
cp "$ROOT/assets/MenuBarIconTemplate@2x.png" "$APP/Contents/Resources/"
printf 'APPL????' > "$APP/Contents/PkgInfo"

echo "==> lipo"
lipo -info "$APP/Contents/MacOS/$BIN_NAME"

echo "==> codesign ($SIGN_ID)"
codesign --force --deep --sign "$SIGN_ID" --identifier com.sining.messauto.swift "$APP"
codesign --verify --deep --strict "$APP"
echo "==> signed:"
codesign -dvv "$APP" 2>&1 | grep -E '^(Identifier|Authority|TeamIdentifier)=' | head -5 || true
echo "==> done: $APP"
