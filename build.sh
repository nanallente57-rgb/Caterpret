#!/bin/zsh
# Builds Picral.app with everything it needs inside, except the model's weights (the app downloads those).
#   zsh build.sh              → build.noindex/Picral.app
#   zsh build.sh --install    → also replaces /Applications/Picral.app (quit Picral first)
#   zsh build.sh --zip        → also makes build.noindex/Picral.zip
# Needs the Xcode Command Line Tools, Python 3.14 from python.org, and once:
#   python3.14 -m venv .venv && .venv/bin/pip install -r engine/requirements.txt
# FAST=1: no optimisation. SDK=path: another SDK (the 27 tools lack SwiftUI's macros, so 26.5 is used when it is there).
set -euo pipefail
ROOT=${0:A:h}; cd "$ROOT"
SDK=${SDK:-/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk}; [[ -d $SDK ]] || SDK=$(xcrun --sdk macosx --show-sdk-path)
OUT="$ROOT/build.noindex"; APP="$OUT/Picral.app"; RES="$APP/Contents/Resources"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT"

zsh runtime.sh "$OUT/python" ${PICRAL_SITE:+"$PICRAL_SITE"}

OPT=(-O); [[ -n ${FAST:-} ]] && OPT=(-Onone)
swiftc $OPT -sdk "$SDK" -target arm64-apple-macos26.0 Sources/*.swift -o "$TMP/Picral" & P1=$!
swiftc -O -sdk "$SDK" l10n/hans.swift -o "$TMP/hans" & P2=$!
wait $P1; wait $P2
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$RES"
cp "$TMP/Picral" "$APP/Contents/MacOS/"; cp Resources/Info.plist "$APP/Contents/"
/usr/bin/python3 -B l10n/build.py "$TMP/hans" "$RES"
cp Resources/temml.min.js Resources/temml-LICENSE.txt Resources/AppIcon.icns Resources/StatusIcon*.png THIRD_PARTY_LICENSES.md engine/ocr_server.py "$RES/"
cp -R Resources/model "$RES/model"; cp -R Resources/mascots "$RES/mascots"; ditto "$OUT/python" "$RES/python"
find "$APP" -name .DS_Store -delete; xattr -cr "$APP"
LEAK=$(grep -rlaE "$HOME|/Users/$(id -un)" "$APP" | head -5 || true)       # nobody's home folder belongs in there
[[ -z $LEAK ]] || { echo "Stopped, these files contain a personal path:"; echo "$LEAK"; exit 1; }

# Put the name of your own certificate in .signing: macOS then keeps the Screen Recording permission across builds.
IDENTITY=-; [[ -s .signing ]] && IDENTITY=$(<.signing)
find "$RES/python" -type f \( -name '*.so' -o -name '*.dylib' -o -name PicralEngine \) -print0 | xargs -0 codesign --force --sign "$IDENTITY" --timestamp=none 2>/dev/null
codesign --force --sign "$IDENTITY" --options runtime --entitlements Resources/Picral.entitlements --timestamp=none "$APP"
codesign --verify --strict --deep "$APP"
echo "built $APP ($(du -sh "$APP" | cut -f1 | tr -d ' '))"

for a in "$@"; do case $a in
--zip) rm -f "$OUT/Picral.zip"; ditto -c -k --norsrc --noextattr --noacl --keepParent "$APP" "$OUT/Picral.zip"; echo "zipped: $(du -h "$OUT/Picral.zip" | cut -f1 | tr -d ' ')" ;;
--install)
  if pgrep -xq Picral; then echo "Picral is running: quit it first"; exit 1; fi
  [[ -e /Applications/Picral.app ]] && mv /Applications/Picral.app "$TMP/old.app"
  ditto "$APP" /Applications/Picral.app; echo "installed /Applications/Picral.app" ;;
esac; done
