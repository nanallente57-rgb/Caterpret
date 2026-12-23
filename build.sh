#!/bin/zsh
# Builds Caterpret.app with everything it needs inside, except the model's weights (the app downloads those).
#   zsh build.sh              → build.noindex/Caterpret.app
#   zsh build.sh --install    → also replaces /Applications/Caterpret.app (quit Caterpret first)
#   zsh build.sh --zip        → also makes build.noindex/Caterpret.zip
# Needs the Xcode Command Line Tools, Python 3.14 from python.org, and once:
#   python3.14 -m venv .venv && .venv/bin/pip install -r engine/requirements.txt
# FAST=1: no optimisation. SDK=path: another SDK (the 27 tools lack SwiftUI's macros, so 26.5 is used when it is there).
set -euo pipefail
ROOT=${0:A:h}; cd "$ROOT"
SDK=${SDK:-/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk}; [[ -d $SDK ]] || SDK=$(xcrun --sdk macosx --show-sdk-path)
OUT="$ROOT/build.noindex"; APP="$OUT/Caterpret.app"; RES="$APP/Contents/Resources"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT"

zsh runtime.sh "$OUT/python" ${CATERPRET_SITE:+"$CATERPRET_SITE"}

OPT=(-O); [[ -n ${FAST:-} ]] && OPT=(-Onone)
swiftc $OPT -sdk "$SDK" -target arm64-apple-macos26.0 Sources/*.swift -o "$TMP/Caterpret" & P1=$!
swiftc -O -sdk "$SDK" l10n/hans.swift -o "$TMP/hans" & P2=$!
wait $P1; wait $P2
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$RES"
cp "$TMP/Caterpret" "$APP/Contents/MacOS/"; cp Resources/Info.plist "$APP/Contents/"
/usr/bin/python3 -B l10n/build.py "$TMP/hans" "$RES"
cp Resources/temml.min.js Resources/temml-LICENSE.txt Resources/AppIcon.icns Resources/StatusIcon*.png THIRD_PARTY_LICENSES.md engine/ocr_server.py engine/hand.py "$RES/"
cp -R Resources/model "$RES/model"; cp -R Resources/hand "$RES/hand"; cp -R Resources/mascots "$RES/mascots"; ditto "$OUT/python" "$RES/python"
find "$APP" -name .DS_Store -delete; xattr -cr "$APP"
LEAK=$(grep -rlaE "$HOME|/Users/$(id -un)" "$APP" | head -5 || true)       # nobody's home folder belongs in there
[[ -z $LEAK ]] || { echo "Stopped, these files contain a personal path:"; echo "$LEAK"; exit 1; }

# Put the name of your own certificate in .signing: macOS then keeps the Screen Recording permission across builds.
IDENTITY=-; [[ -s .signing ]] && IDENTITY=$(<.signing)
find "$RES/python" -type f \( -name '*.so' -o -name '*.dylib' -o -name CaterpretEngine \) -print0 | xargs -0 codesign --force --sign "$IDENTITY" --timestamp=none 2>/dev/null
codesign --force --sign "$IDENTITY" --options runtime --entitlements Resources/Caterpret.entitlements --timestamp=none "$APP"
codesign --verify --strict --deep "$APP"
echo "built $APP ($(du -sh "$APP" | cut -f1 | tr -d ' '))"

for a in "$@"; do case $a in
--zip) rm -f "$OUT/Caterpret.zip"; ditto -c -k --norsrc --noextattr --noacl --keepParent "$APP" "$OUT/Caterpret.zip"; echo "zipped: $(du -h "$OUT/Caterpret.zip" | cut -f1 | tr -d ' ')" ;;
--install)
  if pgrep -xq Caterpret; then echo "Caterpret is running: quit it first"; exit 1; fi
  [[ -e /Applications/Caterpret.app ]] && mv /Applications/Caterpret.app "$TMP/old.app"
  ditto "$APP" /Applications/Caterpret.app; echo "installed /Applications/Caterpret.app" ;;
esac; done
