"""The window with the model half downloaded: download.py <work folder> <en|zh-TW|zh-CN> <uiLanguage>
A small server on this Mac hands out the model that is already here, slowly, so that the picture is taken half way."""
import re, subprocess, sys, tempfile, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
W, LANG, UI = Path(sys.argv[1]).resolve(), sys.argv[2], sys.argv[3]
MODEL = Path.home() / "Library/Application Support/PaddleOCR-VL/models/PaddleOCR-VL-1.6-5bit/model.safetensors"
SIZE, START, RATE = MODEL.stat().st_size, 300_000_000, 60e6


class Slow(BaseHTTPRequestHandler):
    def log_message(self, *a): pass

    def do_GET(self):
        r = self.headers.get("Range"); at = int(re.match(r"bytes=(\d+)-", r)[1]) if r else 0
        self.send_response(206 if at else 200)
        if at: self.send_header("Content-Range", f"bytes {at}-{SIZE - 1}/{SIZE}")
        self.send_header("Content-Length", str(SIZE - at)); self.end_headers()
        with open(MODEL, "rb") as f:
            f.seek(at)
            while d := f.read(1 << 20):
                try: self.wfile.write(d)
                except OSError: return
                time.sleep(len(d) / RATE)


server = ThreadingHTTPServer(("127.0.0.1", 0), Slow); threading.Thread(target=server.serve_forever, daemon=True).start()
with tempfile.TemporaryDirectory() as t:
    part = Path(t) / f".{MODEL.parent.name}.download"; part.mkdir()
    with open(MODEL, "rb") as f: (part / "model.safetensors.part").write_bytes(f.read(START))
    env = {"CATERPRET_MODEL_URL": f"http://127.0.0.1:{server.server_port}/f", "CATERPRET_MODEL_DIR": f"{t}/model", "ONLY": "download", "SNAP_JSON": W / LANG / "snap.json"}
    subprocess.run(["open", "-n", "-W", W / "Caterpret.app", *[x for k, v in env.items() for x in ("--env", f"{k}={v}")], "--args", "--ui-snapshot", W / LANG / "win",
                    "-uiLanguage", UI, "-uiTheme", "native", "-engine", "builtin", "-mascot", "nobody"], check=True)
