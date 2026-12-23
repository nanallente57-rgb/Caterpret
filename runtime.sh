#!/bin/zsh
# Makes the small Python that goes inside the app: python.org's Python 3.14 and only the packages (and only the model
# code) that reading a formula needs. Everything is found by relative paths, Apple silicon only.
#   runtime.sh <where to put it> [site-packages to copy from]
# The packages come from .venv (python3.14 -m venv .venv && .venv/bin/pip install -r engine/requirements.txt).
# Nothing is redone when the versions are the same.
set -euo pipefail
ROOT=${0:A:h}; DEST=${1:A}; V=3.14
SITE=${2:-$ROOT/.venv/lib/python$V/site-packages}
FW=/Library/Frameworks/Python.framework/Versions/$V
KEY="$("$FW/bin/python$V" -V) $(ls "$SITE" | grep dist-info | tr '\n' ' ') $(md5 -q "$0")"
[[ -f "$DEST/.key" && "$(<"$DEST/.key")" == "$KEY" ]] && exit 0

# What the helper imports (looked up in sys.modules after reading a formula and a paragraph).
PACKAGES=(numpy transformers PIL mlx mlx_vlm huggingface_hub requests idna jinja2 h11 filelock yaml _yaml anyio tokenizers httpcore2 httpx2 tqdm
  truststore certifi markupsafe regex safetensors urllib3 packaging sentencepiece charset_normalizer typing_extensions.py)
LICENSED=(numpy transformers pillow mlx mlx_metal mlx_vlm huggingface_hub requests idna jinja2 h11 filelock pyyaml anyio tokenizers httpcore2 httpx2 tqdm
  truststore certifi markupsafe regex safetensors urllib3 packaging sentencepiece charset_normalizer typing_extensions)
# transformers and mlx_vlm know hundreds of models: only these are kept.
TF_MODELS=(auto encoder_decoder gemma gpt2 llama paddleocr_vl qwen2 qwen3_5 t5)
VLM_MODELS=(paddleocr_vl)

echo "Packing Python…"
rm -rf "$DEST"; LIB="$DEST/lib/python$V"; mkdir -p "$DEST/bin" "$LIB/site-packages"
rsync -a --exclude __pycache__ --exclude site-packages --exclude test --exclude tests --exclude idlelib --exclude tkinter --exclude turtledemo \
  --exclude turtle.py --exclude ensurepip --exclude venv --exclude pydoc_data --exclude curses --exclude 'config-*' --exclude '*.a' \
  --exclude '_tkinter*' --exclude '_test*' --exclude '_xxtest*' --exclude 'xx*' --exclude '_ctypes_test*' --exclude '_curses*' --exclude 'readline.*' \
  --exclude '_dbm.*' --exclude '_gdbm.*' --exclude '_sqlite3.*' --exclude sqlite3 "$FW/lib/python$V/" "$LIB/"
for p in $PACKAGES; do
  rsync -a --exclude __pycache__ --exclude tests --exclude '*.pyi' --exclude '*.pxd' --exclude '*.h' --exclude '*.a' --exclude '*.c' --exclude '*.cpp' \
    --exclude 'cmake' --exclude '/include' --exclude '/mlx/include' --exclude '/transformers/models' --exclude '/mlx_vlm/models' "$SITE/$p" "$LIB/site-packages/"
done
for p in $LICENSED; do cp -R "$SITE"/$p-*.dist-info "$LIB/site-packages/"; done
for d in "$LIB"/site-packages/{sentencepiece,tokenizers}-*.dist-info; do cp "$SITE"/requests-*.dist-info/licenses/LICENSE "$d/LICENSE-Apache-2.0.txt"; done   # their packages come without the text
for m in $TF_MODELS; do mkdir -p "$LIB/site-packages/transformers/models"; rsync -a --exclude __pycache__ "$SITE/transformers/models/$m" "$LIB/site-packages/transformers/models/"; done
cp "$SITE"/transformers/models/*.py "$LIB/site-packages/transformers/models/"
mkdir -p "$LIB/site-packages/mlx_vlm/models"; cp "$SITE"/mlx_vlm/models/*.py "$LIB/site-packages/mlx_vlm/models/"
for m in $VLM_MODELS; do rsync -a --exclude __pycache__ "$SITE/mlx_vlm/models/$m" "$LIB/site-packages/mlx_vlm/models/"; done

cp "$FW/Resources/Python.app/Contents/MacOS/Python" "$DEST/bin/CaterpretEngine"
cp "$FW/Python" "$DEST/lib/libpython$V.dylib"; cp "$FW"/lib/lib{ssl,crypto}.3.dylib "$DEST/lib/"
chmod -R u+w "$DEST"; chmod +x "$DEST/bin/CaterpretEngine"

binaries() { find "$DEST" -type f \( -name '*.so' -o -name '*.dylib' -o -name CaterpretEngine \) }
binaries | while read -r f; do                       # Apple silicon only, and no path back to the installed Python
  [[ "$(lipo -archs "$f")" == *" "* ]] && { lipo "$f" -thin arm64 -output "$f.thin"; mv "$f.thin" "$f"; }
  for l in $(otool -L "$f" | awk '{print $1}' | grep "^$FW" | sort -u); do
    case ${l:t} in Python) n=libpython$V.dylib ;; *) n=${l:t} ;; esac
    install_name_tool -change "$l" "@executable_path/../lib/$n" "$f" 2>/dev/null
  done
  [[ $f == */lib/lib*.dylib && ${f:h} == "$DEST/lib" ]] && install_name_tool -id "@rpath/${f:t}" "$f" 2>/dev/null
  codesign --force --sign - "$f" 2>/dev/null
done
bad=$(binaries | tr '\n' '\0' | xargs -0 otool -L | grep -v ':$' | grep 'Python.framework' || true)
[[ -z $bad ]] || { echo "Still linked to the installed Python:"; echo "$bad"; exit 1; }
PYTHONHOME="$DEST" "$DEST/bin/CaterpretEngine" -m compileall -q -j 0 -s "$DEST" -p Caterpret/python --invalidation-mode unchecked-hash "$LIB" >/dev/null || true
print -r -- "$KEY" > "$DEST/.key"
echo "Python is ready: $(du -sh "$DEST" | cut -f1 | tr -d ' ')"
