#!/bin/zsh
# icon.html → Resources/AppIcon.icns and StatusIcon.png
set -euo pipefail
cd "${0:A:h}"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
swiftc -o "$T/shoot" ../docs/tools/shoot.swift; "$T/shoot" icon.html "$T"
mkdir "$T/a.iconset"
for z in 16 32 128 256 512; do
  sips -z $z $z "$T/icon.png" --out "$T/a.iconset/icon_${z}x$z.png" >/dev/null; sips -z $((2*z)) $((2*z)) "$T/icon.png" --out "$T/a.iconset/icon_${z}x$z@2x.png" >/dev/null
done
iconutil -c icns "$T/a.iconset" -o ../Resources/AppIcon.icns
cp "$T/menu.png" ../Resources/StatusIcon@2x.png; sips -z 18 18 "$T/menu.png" --out ../Resources/StatusIcon.png >/dev/null
echo "icons are ready"
