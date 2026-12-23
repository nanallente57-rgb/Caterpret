"""Tests the model download of a built Caterpret.app against a local server that misbehaves on purpose.
test_download.py <Caterpret.app> <the folder of a complete model> <work folder>      (about a minute, twice its size of free space)
Both models can be tested: the one for formulas and text, and the one for handwriting."""
import hashlib, os, re, shutil, subprocess, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
APP, SRC, W = Path(sys.argv[1]) / "Contents/MacOS/Caterpret", Path(sys.argv[2]), Path(sys.argv[3])
HAND = (SRC / "encoder.int8.onnx").exists()
FILES = ["encoder.int8.onnx", "decoder.int8.onnx"] if HAND else ["model.safetensors"]
NAME, KIND, SMALL = ("screen2tex-student-104m", "HAND", "vocab.json") if HAND else ("PaddleOCR-VL-1.6-5bit", "MODEL", "tokenizer.json")
SIZE = (SRC / FILES[0]).stat().st_size          # everything goes wrong during the first file
RATE = SIZE / 3.2
how, log = {}, []


class Server(BaseHTTPRequestHandler):
    def log_message(self, *a): pass

    def do_GET(self):
        rng = self.headers.get("Range"); log.append(rng)
        if how.get("status"): self.send_error(how["status"]); return
        if self.path.startswith("/moved"): self.send_response(302); self.send_header("Location", self.path.replace("/moved", "/file")); self.end_headers(); return
        src = SRC / (self.path.split("/")[-1] if HAND else FILES[0]); size = src.stat().st_size
        start = int(re.match(r"bytes=(\d+)-", rng)[1]) if rng and not how.get("no_range") else 0
        self.send_response(206 if start else 200)
        if start: self.send_header("Content-Range", f"bytes {start}-{size - 1}/{size}")
        self.send_header("Content-Length", str(size - start)); self.end_headers()
        sent, drop, rate = 0, how.pop("drop_after", None), how.get("rate")
        with open(src, "rb") as f:
            f.seek(start)
            while d := f.read(1 << 20):
                if how.get("damage") and start + sent == 0: d = b"x" + d[1:]
                try: self.wfile.write(d)
                except OSError: return
                sent += len(d)
                if drop and sent >= drop: self.connection.close(); return
                if rate: time.sleep(len(d) / rate)


srv = ThreadingHTTPServer(("127.0.0.1", 0), Server); threading.Thread(target=srv.serve_forever, daemon=True).start()
URL = f"http://127.0.0.1:{srv.server_port}/moved"


def app(folder, *args, url=URL):
    env = {**os.environ, f"CATERPRET_{KIND}_URL": url, f"CATERPRET_{KIND}_DIR": str(folder)}
    r = subprocess.run([APP, f"--download-{KIND.lower()}", *args], env=env, capture_output=True, text=True, timeout=90); return r.stdout.strip().splitlines()[-1]


def case(name, folder=None, keep=False, **h):
    how.clear(); how.update(h); log.clear(); return folder or W / name / "model"


def check(name, ok, said): print("ok  " if ok else "FAIL", name, "|", said, "|", log); results.append(bool(ok))


def digest(p): return hashlib.file_digest(open(p, "rb"), "sha256").hexdigest()


results = []; shutil.rmtree(W, ignore_errors=True); W.mkdir(parents=True); GOOD = {n: digest(SRC / n) for n in FILES}; t0 = time.time()
part = lambda f: f.parent / f".{NAME}.download/{FILES[0]}.part"  # noqa: E731
right = lambda f: all(digest(f / n) == GOOD[n] for n in FILES)  # noqa: E731

f = case("paused", rate=RATE); s = app(f, "1.5"); n = part(f).stat().st_size
check("pause keeps what is there", s.startswith("paused") and 0 < n < SIZE and not f.exists(), s)
case("", f, drop_after=SIZE // 5); s = app(f)
check("continues after a pause and after a lost connection", s.startswith("installed") and log[0] == f"bytes={n}-" and len([x for x in {*log} if x]) == 2, s)
check("the file is right, the small files are there", right(f) and (f / SMALL).exists() and not part(f).parent.exists(), "")
before = len(log); s = app(f); check("nothing is downloaded twice", s.startswith("installed") and len(log) == before, s); shutil.rmtree(f.parent)

f = case("again", rate=RATE); s = app(f, "1", "again")
check("pause and at once go on", s.startswith("installed") and right(f) and any(log), s); shutil.rmtree(f.parent)

f = case("restart", rate=RATE); app(f, "1"); case("", f, no_range=True); s = app(f)
check("a server that cannot continue starts over", s.startswith("installed") and right(f), s); shutil.rmtree(f.parent)

f = case("damaged", damage=True); s = app(f)
check("a damaged file is refused and deleted", s.startswith("failed") and not f.exists() and not part(f).exists(), s); shutil.rmtree(f.parent)

f = case("offline", rate=RATE); app(f, "1"); n = part(f).stat().st_size; t = time.time(); s = app(f, url="http://127.0.0.1:9/x")
check("no server: says so, keeps the part", s.startswith("failed") and part(f).stat().st_size == n, f"{s} ({time.time() - t:.0f} s)")
case("", f, status=503); s = app(f); check("server error: the same", s.startswith("failed") and part(f).stat().st_size == n, s); shutil.rmtree(f.parent)

img = W / "small.dmg"; subprocess.run(["hdiutil", "create", "-size", f"{SIZE * 3 // 8 // 1000000}m", "-fs", "APFS", "-volname", f"CaterpretTest{KIND}", img], capture_output=True, check=True)
mnt = W / "disk"; subprocess.run(["hdiutil", "attach", img, "-mountpoint", mnt, "-nobrowse"], capture_output=True, check=True)
try: case(""); s = app(mnt / "models/model"); check("too little space: says so before downloading", s.startswith("failed") and not log, s)
finally: subprocess.run(["hdiutil", "detach", mnt, "-force"], capture_output=True)
shutil.rmtree(W)
print(f"{sum(results)} of {len(results)} in {time.time() - t0:.0f} s"); sys.exit(0 if all(results) else 1)
