#!/bin/zsh
# Everything real: reads the drawn page with the local model, then photographs the app's windows. capture.sh <work folder> [bundle id]
set -euo pipefail
NAME=Picral; W=${1:A}; BIN="$W/$NAME.app/Contents/MacOS/$NAME"; D=${2:-app.picral.Picral}
touch "$W/defaults-before.plist"; defaults export $D "$W/defaults-before.plist"
for l in en zh-TW zh-CN; do "$W/shoot" "$W/$l/scene.html" "$W/$l" & done; wait
python3 "${0:A:h}/read.py" "$W" > "$W/formula.json"
"$BIN" --translate "The errors are small, and they are random." en zh-Hant > "$W/c.zh-Hant.json" & "$BIN" --translate "The errors are small, and they are random." en zh-Hans > "$W/c.zh-Hans.json" &
"$BIN" --transcribe "$W/say/en.aiff" en-US zh-Hans > "$W/say/en-hans.txt" & wait
python3 - "$W" <<'P'
import json, re, sys
from pathlib import Path
W = Path(sys.argv[1]); f = json.loads((W / "formula.json").read_text())
def said(n): return [[o["final"], o["translation"]] for o in (json.loads(x) for x in re.findall(r"\{.*?\n\}", (W / "say" / n).read_text(), re.S)) if "final" in o]
for lang, src, h in (("en", "en-hant.txt", "zh-Hant"), ("zh-TW", "en-hant.txt", "zh-Hant"), ("zh-CN", "en-hans.txt", "zh-Hans")):
    last = json.loads((W / f"c.{h}.json").read_text())["text"]
    j = {"formulaImage": str(W / lang / "formula.png"), "textImage": str(W / lang / "clip.png"), "slide": str(W / lang / "slide.png"), "latex": f["latex"], "seconds": f["seconds"],
         "text": json.loads((W / lang / "text.json").read_text())["text"], "captions": said(src)[:2] + [["The errors are small, and they are random", last]]}
    (W / lang / "snap.json").write_text(json.dumps(j, ensure_ascii=False, indent=1)); print(lang, f["seconds"], f["latex"], j["captions"])
P
python3 "${0:A:h}/surprises.py" "$W"
for p in en:en zh-TW:zh-Hant zh-CN:zh-Hans; do
  open -n -W "$W/$NAME.app" --env SNAP_JSON="$W/${p%%:*}/snap.json" --args --ui-snapshot "$W/${p%%:*}/win" -uiLanguage ${p##*:} -uiTheme native -engine builtin -mascot nobody
  # one window with each of the characters, in her colours
  for w in working,formula,surprises:claude translate:gpt script:gemini; do
    open -n -W "$W/$NAME.app" --env SNAP_JSON="$W/${p%%:*}/snap.json" --env ONLY=${w%%:*} --args --ui-snapshot "$W/${p%%:*}/with" -uiLanguage ${p##*:} -uiTheme auto -engine builtin -mascot ${w##*:}
  done
  # the menu bar panel with each of them: the cat in its corner changes its coat
  for m in claude gpt gemini; do
    open -n -W "$W/$NAME.app" --env SNAP_JSON="$W/${p%%:*}/snap.json" --env ONLY=status --args --ui-snapshot "$W/${p%%:*}/with-$m" -uiLanguage ${p##*:} -uiTheme auto -engine builtin -mascot $m
  done
  python3 "${0:A:h}/download.py" "$W" ${p%%:*} ${p##*:}
  # the caption bar in the three places she lives in
  for m in claude:bottom:boba gpt:top:write gemini:side:tea; do q=(${(s.:.)m})
    open -n -W "$W/$NAME.app" --env SNAP_JSON="$W/${p%%:*}/snap.json" --env ONLY=captions --env BAR=$q[2] --env POSE=$q[3] --args --ui-snapshot "$W/${p%%:*}/bar-$q[1]" -uiLanguage ${p##*:} -uiTheme auto -engine builtin -live.mascotDown NO -mascot $q[1]
  done
done
/usr/bin/python3 "${0:A:h}/restore.py" "$W/defaults-before.plist" $D
