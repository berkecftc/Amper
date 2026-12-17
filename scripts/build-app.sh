#!/usr/bin/env bash
# Amper.app'i derler ve build/ klasörüne paketler.
#   ./scripts/build-app.sh            -> build/Amper.app
#   ./scripts/build-app.sh --zip      -> ayrıca build/Amper.zip
set -euo pipefail
cd "$(dirname "$0")/.."

APP=build/Amper.app
mkdir -p build

echo "▸ Derleniyor (release, universal)…"
if swift build -c release --arch arm64 --arch x86_64 >/dev/null 2>&1; then
  BIN_DIR=$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)
else
  echo "  universal derleme başarısız, yalnızca bu Mac'in mimarisi için derleniyor"
  swift build -c release
  BIN_DIR=$(swift build -c release --show-bin-path)
fi

echo "▸ Uygulama paketi oluşturuluyor…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Amper" "$APP/Contents/MacOS/Amper"
cp Resources/Info.plist "$APP/Contents/Info.plist"

if [[ ! -f Resources/AppIcon.icns ]]; then
  echo "▸ İkon oluşturuluyor…"
  TMP=$(mktemp -d)
  swift scripts/make-icon.swift "$TMP/icon_1024.png" >/dev/null
  ICONSET="$TMP/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for s in 16 32 128 256 512; do
    sips -z $s $s "$TMP/icon_1024.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) "$TMP/icon_1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o Resources/AppIcon.icns
  rm -rf "$TMP"
fi
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

echo "▸ İmzalanıyor (ad-hoc)…"
codesign --force --deep --sign - "$APP" >/dev/null

if [[ "${1:-}" == "--zip" ]]; then
  rm -f build/Amper.zip
  ditto -c -k --keepParent "$APP" build/Amper.zip
  echo "✓ build/Amper.zip"
fi
echo "✓ $APP hazır"
