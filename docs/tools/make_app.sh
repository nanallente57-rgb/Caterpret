#!/bin/zsh
# A copy of the app that photographs itself, for the README pictures: make_app.sh <work folder> [bundle id]
# It needs the Screen Recording permission; give the bundle id of an app signed with the same certificate that has it.
set -euo pipefail
NAME=Caterpret; W=${1:A}; ID=${2:-app.caterpret.Caterpret}; ROOT=${0:A:h:h:h}; SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk
rm -rf "$W/src" "$W/$NAME.app"; mkdir -p "$W/src" "$W/$NAME.app/Contents/MacOS" "$W/$NAME.app/Contents/Resources"
cp -R "$ROOT/Sources" "$ROOT/l10n" "$W/src/"; sed "s/app\.caterpret\.Caterpret/$ID/" "$ROOT/Resources/Info.plist" > "$W/src/Info.plist"
cp "${0:A:h}/Snapshot.swift" "$W/src/Sources/UISnapshot.swift"
python3 - "$W/src/Sources/main.swift" <<'P'
import sys
s = open(sys.argv[1]).read(); a = "let app = NSApplication.shared\n"; assert s.count(a) == 1
open(sys.argv[1], "w").write(s.replace(a, a + """if let i = args.firstIndex(of: "--ui-snapshot"), i + 1 < args.count {
    let snap = MainActor.assumeIsolated { UISnapshot(dir: URL(fileURLWithPath: args[i + 1])) }
    app.delegate = snap
    app.setActivationPolicy(.accessory)
    app.run()
    exit(0)
}
"""))
P
# The windows' behind-window material comes out grey in a picture: a solid colour close to what it looks like on a plain page.
sed -i '' 's/\.panelSurface(\.popover)/.background { PhotoSurface() }/' "$W/src/Sources/PanelUI.swift"
# The mouse may rest where the caption bar appears: no hover buttons in the picture.
sed -i '' -e 's/\.onHover { hovering = $0 }//' -e 's/\.onHover { over = $0 }//' "$W/src/Sources/CaptionOverlay.swift"
# Which of her poses is in the picture is chosen, not drawn by lot (POSE in capture.sh).
python3 - "$W/src/Sources" <<'P'
import sys
def edit(f, a, b):
    p = sys.argv[1] + "/" + f; s = open(p, encoding="utf-8").read(); assert s.count(a) == 1, (f, a); open(p, "w", encoding="utf-8").write(s.replace(a, b))
edit("CaptionOverlay.swift", "    private let company = CaptionCompany()", "    let company = CaptionCompany()")
edit("CaptionMascot.swift", "    private var asleep = true, here", "    var force: CaptionPose?\n    func redo() { run { [self] in rest = false; stage = .away; await come() } }\n    private var asleep = true, here")
edit("CaptionMascot.swift", "        guard let who else { return nil }\n", "        guard let who else { return nil }\n        if let force { return force }\n")
P
python3 - "$W/src/Sources/LiveCaption.swift" <<'P'
import re, sys
s = open(sys.argv[1]).read()
new = '''func debugFill() {
        let j = UISnapshot.data, l = j["captions"] as? [[String]] ?? []
        lines = l.dropLast().map { CaptionLine(time: Date(), source: $0[0], translation: $0[1]) }
        partialSource = l.last?[0] ?? ""; partialTranslation = l.last?[1] ?? ""
        level = 0.55; phase = .listening
    }
'''
s, n = re.subn(r"func debugFill\(\) \{.*?\n    \}\n", lambda m: new, s, flags=re.S); assert n == 1
open(sys.argv[1], "w").write(s)
P
A="$W/$NAME.app/Contents"
swiftc -Onone -sdk $SDK -target arm64-apple-macos26.0 "$W"/src/Sources/*.swift -o "$A/MacOS/$NAME" 2>&1 | grep "error:" && exit 1
swiftc -sdk $SDK "$W/src/l10n/hans.swift" -o "$W/hans"
python3 -B "$W/src/l10n/build.py" "$W/hans" "$A/Resources" > /dev/null
cp "$W/src/Info.plist" "$A/"; cp "$ROOT"/Resources/{temml.min.js,StatusIcon*.png,AppIcon.icns} "$ROOT"/engine/{ocr_server,hand}.py "$A/Resources/"; cp -R "$ROOT/Resources/mascots" "$A/Resources/"; ln -s "$ROOT/build.noindex/python" "$A/Resources/python"
codesign --force --sign "$(<"$ROOT/.signing")" --options runtime --entitlements "$ROOT/Resources/Caterpret.entitlements" --timestamp=none "$W/$NAME.app"
echo "built $W/$NAME.app"
