#!/bin/sh
# 码上（MessAuto Next）发版脚本：构建 universal → zip → Sparkle appcast → 推送 → GitHub Release → 校验
# 用法: scripts/release.sh <version> <build> [--notes-file <md>] [--skip-build]
set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

REPO="zlizpro/messauto-next"
OUT_DIR="$HOME/dev/messauto-release"
KEY="$HOME/.config/messauto/sparkle_private_key"
APP="$ROOT/dist/码上.app"
FEED="https://zlizpro.github.io/messauto-next/appcast.xml"

if [ $# -lt 2 ]; then
  echo "用法: scripts/release.sh <version> <build> [--notes-file <md>] [--skip-build]"
  exit 1
fi
VERSION="$1"; BUILD="$2"; shift 2
NOTES_FILE=""; SKIP_BUILD=0
while [ $# -gt 0 ]; do
  case "$1" in
    --notes-file) NOTES_FILE="$2"; shift 2 ;;
    --skip-build) SKIP_BUILD=1; shift ;;
    *) echo "未知参数: $1"; exit 1 ;;
  esac
done
TAG="v$VERSION"
ZIP="$OUT_DIR/Mashang-$VERSION.zip"
DL_URL="https://github.com/$REPO/releases/download/$TAG/Mashang-$VERSION.zip"

echo "== 码上发版 $TAG (build $BUILD)"

if [ -n "$(git status --porcelain)" ]; then
  echo "✗ 工作区不干净，先提交/清理："; git status --short; exit 1
fi

if [ "$SKIP_BUILD" = "0" ]; then
  echo "== 1/6 构建 (universal)"
  if ! sh scripts/build_app.sh > /tmp/mashang-build.log 2>&1; then
    echo "✗ 构建失败："; tail -15 /tmp/mashang-build.log; exit 1
  fi
  tail -3 /tmp/mashang-build.log
else
  echo "== 1/6 跳过构建（--skip-build）"
fi

GOT_V="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")"
GOT_B="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Contents/Info.plist")"
if [ "$GOT_V" != "$VERSION" ] || [ "$GOT_B" != "$BUILD" ]; then
  echo "✗ 构建产物版本 $GOT_V ($GOT_B) 与参数 $VERSION ($BUILD) 不符（先改 scripts/Info.plist）"; exit 1
fi
echo "== 2/6 版本校验通过: $GOT_V ($GOT_B)"
codesign --verify --deep --strict "$APP"
echo "   签名: $(codesign -dvv "$APP" 2>&1 | grep -m1 '^Authority=' || true)"

echo "== 3/6 打包 zip"
mkdir -p "$OUT_DIR"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
du -h "$ZIP" | awk '{print "   " $1, $2}'

echo "== 4/6 appcast 签名"
NOTES="码上 $TAG"
if [ -n "$NOTES_FILE" ] && [ -f "$NOTES_FILE" ]; then
  NOTES="$(cat "$NOTES_FILE")"
fi
KEY_ARG=""
[ -f "$KEY" ] && KEY_ARG="--key-file $KEY"
# shellcheck disable=SC2086
env -u PYTHONPATH /usr/bin/python3 scripts/sparkle_appcast.py \
  --version "$VERSION" --build "$BUILD" --zip "$ZIP" \
  --download-url "$DL_URL" --notes "$NOTES" --min-system 13.0 $KEY_ARG

echo "== 5/6 提交并推送"
if [ -n "$(git status --porcelain updater/appcast.xml)" ]; then
  git add updater/appcast.xml
  git commit -q -m "release: $TAG (appcast)"
fi
git push origin main
if ! git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
  git tag "$TAG"
fi
git push origin "$TAG" >/dev/null 2>&1 || true

echo "== 6/6 校验 feed & 建 Release"
OK=""
for _ in $(seq 1 12); do
  if curl -sS -m 8 "$FEED" 2>/dev/null | grep -q "<sparkle:shortVersionString>$VERSION<"; then OK=1; break; fi
  sleep 5
done
if [ -n "$OK" ]; then echo "   feed 已包含 $VERSION ✓"; else echo "   ⚠️ feed 未在 60s 内出现 $VERSION（Pages 可能还在部署）"; fi

if gh release view "$TAG" -R "$REPO" >/dev/null 2>&1; then
  echo "   Release $TAG 已存在（跳过创建）"
else
  REL_NOTES="${NOTES_FILE:-/tmp/mashang-release-notes-$TAG.md}"
  if [ ! -f "$REL_NOTES" ]; then printf '# 码上 %s\n\n%s\n' "$TAG" "$NOTES" > "$REL_NOTES"; fi
  gh release create "$TAG" "$ZIP" -R "$REPO" --target main --title "码上 $TAG" --notes-file "$REL_NOTES" | tail -1
fi
curl -sSL -m 30 -o /dev/null -w "   资产: HTTP %{http_code}, %{size_download} bytes\n" "$DL_URL"
echo "== 完成: $TAG"
