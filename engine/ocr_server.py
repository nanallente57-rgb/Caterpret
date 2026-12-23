"""Caterpret local OCR helper.

Started by Caterpret on demand, listens on 127.0.0.1 only, answers
POST /ocr {"image": "/path/to.png", "task": "formula"|"hand"|"text"} with {"latex": ...}
(for "text" it is plain text; "hand" uses the model for handwriting, see hand.py), and exits after --idle-minutes without requests.
Runs fully offline (HF_HUB_OFFLINE=1).
Only "READY <port>" is written to stdout; everything else goes to stderr.
"""
import argparse
import json
import os
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, HTTPServer

parser = argparse.ArgumentParser()
parser.add_argument("--model", required=True)
parser.add_argument("--hand")
parser.add_argument("--idle-minutes", type=float, default=10)
parser.add_argument("--prompt", default="Formula Recognition:")
args = parser.parse_args()

from mlx_vlm import generate, load  # noqa: E402
from mlx_vlm.prompt_utils import apply_chat_template  # noqa: E402

model, processor = load(args.model)
config = model.config
# PaddleOCR-VL's trained task prompts; anything else falls back to --prompt.
TASK_PROMPTS = {"formula": "Formula Recognition:", "text": "OCR:"}
TOKEN = os.environ.get("CATERPRET_TOKEN", "")
last_used = time.time()
busy = threading.Lock()
hand = None


def read_hand(image):
    """Handwriting has a model of its own, opened when it is first asked for."""
    global hand
    if hand is None:
        here = os.path.dirname(os.path.abspath(__file__))
        sys.path.insert(0, here)        # -I leaves this folder out
        from hand import HandReader
        hand = HandReader(args.hand)
    return hand.read(image)


def read(image, task):
    if task == "hand":
        return read_hand(image)
    prompt = apply_chat_template(processor, config, TASK_PROMPTS.get(task, args.prompt), num_images=1)
    out = generate(model, processor, prompt, image=[image], max_tokens=1024, temperature=0.0, verbose=False)
    return out.text if hasattr(out, "text") else str(out)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def _send(self, code, obj):
        body = json.dumps(obj, ensure_ascii=False).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        self._send(200, {"ok": True}) if self.path == "/health" else self._send(404, {"error": "not found"})

    def do_POST(self):
        global last_used
        if self.headers.get("X-Token") != TOKEN:
            return self._send(403, {"error": "bad token"})
        if self.path != "/ocr":
            return self._send(404, {"error": "not found"})
        try:
            req = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
            with busy:
                t = time.time()
                text = read(req["image"], req.get("task"))
                last_used = time.time()
            self._send(200, {"latex": text.strip(), "sec": round(time.time() - t, 3)})
        except Exception as e:  # report, keep serving
            self._send(500, {"error": f"{type(e).__name__}: {e}"})


server = HTTPServer(("127.0.0.1", 0), Handler)


PARENT = int(os.environ.get("CATERPRET_PARENT_PID", "0"))


def parent_alive():
    if os.getppid() == 1:  # re-parented to launchd: Caterpret is gone
        return False
    try:
        os.kill(PARENT, 0) if PARENT else None
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        return True


def idle_watch():
    while True:
        time.sleep(15)
        if not parent_alive():  # Caterpret quit or was killed
            os._exit(0)
        if not busy.locked() and time.time() - last_used > args.idle_minutes * 60:
            os._exit(0)


threading.Thread(target=idle_watch, daemon=True).start()
print(f"READY {server.server_address[1]}", flush=True)
server.serve_forever()
