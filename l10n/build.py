"""打包時產生介面語言的對照表。
收集 Swift 裡的 T("…")、UIText("…")；English 查 en.json；简体用系統的繁→簡轉換（hans 工具）＋zh-Hans-terms.json 的用詞，個別句子寫在 zh-Hans-fix.json。
用法：build.py <hans 工具> <Resources 資料夾>     只檢查：build.py --check"""
import json
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True
from scan import swift_literals  # noqa: E402

CJK = re.compile(r"[\u3400-\u9fff\u3000-\u3003\uff01-\uff5e]")
SKIP = {"UISnapshot", "UICheck", "Chinese"}                  # 開發用的工具（裡面是範例文字）；繁簡對照的字
DATA = {"繁體中文", "简体中文", "大家早安，謝謝各位參加這次會議。", "今天我們要討論鋁合金的熱處理。", "在高溫下時效處理會讓材料更堅固"}


def collect():
    keys, bare = {}, []
    for f in sorted((HERE.parent / "Sources").glob("*.swift")):
        src = f.read_text(encoding="utf-8")
        for a, _, key in swift_literals(src):
            if src[:a].endswith(("T(", "UIText(")):
                if CJK.search(key):
                    keys.setdefault(key, f.stem)
            elif CJK.search(key) and key not in DATA and f.stem not in SKIP:
                bare.append((f.stem, src.count("\n", 0, a) + 1, key))
    return keys, bare


keys, bare = collect()
bare = [b for b in bare if b[2] != "、"]
load = lambda n: json.loads((HERE / n).read_text(encoding="utf-8")) if (HERE / n).exists() else {}  # noqa: E731
en, fix, terms = load("en.json"), load("zh-Hans-fix.json"), load("zh-Hans-terms.json")
missing = [k for k in keys if k not in en]
nums = lambda s: set(re.findall(r"\{(\d+)", s))  # noqa: E731
if sys.argv[1:] == ["--check"]:
    print(f"要翻的字 {len(keys)} 段；English 缺 {len(missing)} 段")
    for k in missing:
        print(json.dumps(k, ensure_ascii=False))
    print("沒有包 T() 的中文字：", bare)
    print("en.json 裡已經沒在用的：", [k for k in en if k not in keys])
    print("插值對不上的：", [k for k in keys if k in en and nums(k) != nums(en[k])])
    sys.exit()
tool, res = sys.argv[1], Path(sys.argv[2])
hans = json.loads(subprocess.run([tool], input=json.dumps(list(keys)), capture_output=True, text=True, check=True).stdout)
for k in hans:
    for a, b in terms:
        hans[k] = hans[k].replace(a, b)
hans.update({k: v for k, v in fix.items() if k in hans})
dump = lambda p, d: p.write_text(json.dumps(d, ensure_ascii=False, indent=0), encoding="utf-8")  # noqa: E731
dump(res / "en.json", {k: en[k] for k in keys if k in en})
dump(res / "zh-Hans.json", hans)
for lang, strings in load("InfoPlist.json").items():       # 系統的權限說明
    (res / f"{lang}.lproj").mkdir(exist_ok=True)
    (res / f"{lang}.lproj" / "InfoPlist.strings").write_text("".join(f'"{k}" = "{v}";\n' for k, v in strings.items()), encoding="utf-8")
print(f"介面語言：{len(keys)} 段" + (f"，English 還缺 {len(missing)} 段：{missing[:5]}…" if missing else "，English、简体都齊了"))
if bare:
    print("注意，這些中文字沒有包 T()：", bare[:5])
