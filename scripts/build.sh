#!/bin/bash
# Compila PomoMac (universal arm64 + x86_64), arma PomoMac.app y genera build/PomoMac.dmg
set -euo pipefail
cd "$(dirname "$0")/.."

APP=PomoMac
OUT=build
BUNDLE="$OUT/$APP.app"

echo "→ Compilando (release, universal)…"
swift build -c release --arch arm64 --arch x86_64
BIN_DIR=$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)

echo "→ Armando $APP.app…"
rm -rf "$OUT" && mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"
cp "$BIN_DIR/$APP" "$BUNDLE/Contents/MacOS/$APP"
cp Resources/Info.plist "$BUNDLE/Contents/Info.plist"

echo "→ Generando icono…"
swift scripts/make_icon.swift "$OUT/AppIcon.iconset"
iconutil -c icns "$OUT/AppIcon.iconset" -o "$BUNDLE/Contents/Resources/AppIcon.icns"
rm -rf "$OUT/AppIcon.iconset"

echo "→ Firmando (ad-hoc)…"
codesign --force --deep --sign - "$BUNDLE"

echo "→ Creando DMG…"
STAGE="$OUT/dmg"
mkdir -p "$STAGE"
cp -R "$BUNDLE" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "$APP" -srcfolder "$STAGE" -ov -format UDZO "$OUT/$APP.dmg" >/dev/null
rm -rf "$STAGE"

echo "✓ Listo: $OUT/$APP.dmg"
