#!/bin/zsh
# Everything real: reads the drawn page with the local model, then photographs the app's windows. capture.sh <work folder> [bundle id]
set -euo pipefail
NAME=Caterpret; W=${1:A}; BIN="$W/$NAME.app/Contents/MacOS/$NAME"; D=${2:-app.caterpret.Caterpret}
touch "$W/defaults-before.plist"; defaults export $D "$W/defaults-before.plist"
for l in en zh-TW zh-CN; do "$W/shoot" "$W/$l/scene.html" "$W/$l" & done; wait
python3 "${0:A:h}/read.py" "$W" > "$W/formula.json"
python3 "${0:A:h}/film.py" "$W"
python3 - "$W" <<'P'
import json, sys
from pathlib import Path
W = Path(sys.argv[1]); f = json.loads((W / "formula.json").read_text()); film = json.loads((W / "film.json").read_text())
for lang, h in (("en", "zh-Hant"), ("zh-TW", "zh-Hant"), ("zh-CN", "zh-Hans")):
    # slide: what is behind the caption bar
    j = {"formulaImage": str(W / lang / "formula.png"), "textImage": str(W / lang / "clip.png"), "slide": str(W / lang / "film.png"), "latex": f["latex"], "seconds": f["seconds"],
         "text": json.loads((W / lang / "text.json").read_text())["text"], "captions": film[h]}
    (W / lang / "snap.json").write_text(json.dumps(j, ensure_ascii=False, indent=1)); print(lang, f["seconds"], f["latex"], j["captions"])
P
python3 "${0:A:h}/surprises.py" "$W"
for p in en:en zh-TW:zh-Hant zh-CN:zh-Hans; do
  open -n -W "$W/$NAME.app" --env SNAP_JSON="$W/${p%%:*}/snap.json" --args --ui-snapshot "$W/${p%%:*}/win" -uiLanguage ${p##*:} -uiTheme native -engine builtin -mascot nobody
  # the captions once more, with a clear background: only the words are left
  open -n -W "$W/$NAME.app" --env SNAP_JSON="$W/${p%%:*}/snap.json" --env ONLY=captions --env OPACITY=0 --args --ui-snapshot "$W/${p%%:*}/clear" -uiLanguage ${p##*:} -uiTheme native -engine builtin -mascot nobody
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
