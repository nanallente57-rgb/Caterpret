"""The formulas for the pictures of Claude's surprises: surprises.py <work folder>
Takes them, with what the model read and how long it took, from <work folder>/bench (made by bench.py) and adds them to every snap.json."""
import json, sys
from pathlib import Path
PICK = (("magnifier", "Bragg"), ("typing", "Attention"), ("cake", "Euler product"), ("cat_ears", "Schrodinger"))
W = Path(sys.argv[1]); rows = json.loads((W / "bench/result.json").read_text()); at = {r["name"]: i for i, r in enumerate(rows)}
s = [{"egg": e, "image": str(W / f"bench/original/{at[n]:02d}.png"), "latex": rows[at[n]]["read"], "seconds": rows[at[n]]["seconds"]} for e, n in PICK]
for l in ("en", "zh-TW", "zh-CN"):
    f = W / l / "snap.json"; f.write_text(json.dumps({**json.loads(f.read_text()), "surprises": s}, ensure_ascii=False, indent=1))
