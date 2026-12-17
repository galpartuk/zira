"""Renders promo/index.html frame by frame into promo/out.

  python render.py stills 2 12 37.8   -> out/still_<t>.png for a quick look
  python render.py video              -> out/duel-network-promo.mp4 (with music.wav)
"""

import functools
import http.server
import subprocess
import sys
import threading
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "out"
FPS, DURATION = 30, 47
OUTNAME = sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == "video" else "duel-network-promo.mp4"


def serve():
    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(ROOT))
    handler.log_message = lambda *a: None
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv


def main():
    OUT.mkdir(exist_ok=True)
    mode = sys.argv[1]
    srv = serve()
    with sync_playwright() as p:
        browser = p.chromium.launch(channel="chrome")
        page = browser.new_page(viewport={"width": 1080, "height": 1920})
        errors = []
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.goto(f"http://127.0.0.1:{srv.server_port}/index.html")
        page.evaluate("window.ready")
        canvas = page.locator("#c")
        if mode == "stills":
            for t in sys.argv[2:]:
                page.evaluate(f"render({float(t)})")
                canvas.screenshot(path=str(OUT / f"still_{t}.png"))
        else:
            silent = OUT / "silent.mp4"
            ff = subprocess.Popen(["ffmpeg", "-loglevel", "error", "-y", "-f", "image2pipe", "-framerate", str(FPS),
                                   "-c:v", "mjpeg", "-i", "-", "-c:v", "libx264", "-preset", "medium", "-crf", "20",
                                   "-pix_fmt", "yuv420p", str(silent)], stdin=subprocess.PIPE)
            n = FPS * DURATION
            for i in range(n):
                page.evaluate(f"render({i / FPS})")
                ff.stdin.write(canvas.screenshot(type="jpeg", quality=92))
                if i % 150 == 0:
                    print(f"frame {i}/{n}", flush=True)
            ff.stdin.close()
            ff.wait()
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(silent), "-i", str(ROOT / "work" / "music.wav"),
                            "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart",
                            str(OUT / OUTNAME)], check=True)
        if errors:
            print("PAGE ERRORS:", errors)
        browser.close()
    srv.shutdown()


if __name__ == "__main__":
    main()
