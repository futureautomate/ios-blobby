"""Film ad3d.html frame by frame.
python3 cap3d.py preview 1.5 4.2 ...   -> p3_<t>.jpg
python3 cap3d.py render                -> blobby-launch-3d.mp4
"""
import sys, os, subprocess, threading, http.server, functools, time
from playwright.sync_api import sync_playwright

ROOT = os.path.dirname(os.path.abspath(__file__))
FPS, DUR = 30, 19.0

def serve():
    h = functools.partial(http.server.SimpleHTTPRequestHandler, directory=ROOT)
    h.log_message = lambda *a: None
    s = http.server.ThreadingHTTPServer(("127.0.0.1", 8765), h)
    threading.Thread(target=s.serve_forever, daemon=True).start()
    return s

def main():
    srv = serve()
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path="/usr/bin/google-chrome",
                              args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        pg = b.new_page(viewport={"width": 1080, "height": 1080})
        errs = []
        pg.on("console", lambda m: errs.append(m.text) if m.type == "error" else None)
        pg.on("pageerror", lambda e: errs.append(str(e)))
        pg.goto("http://127.0.0.1:8765/ad3d.html")
        pg.evaluate("window.ready()")
        for t in (10.0, 17.0, 0.5):
            pg.evaluate(f"render({t})")
        time.sleep(1.5)
        if errs: print("ERR", errs[:5])
        if sys.argv[1] == "preview":
            for ts in sys.argv[2:]:
                pg.evaluate(f"render({float(ts)})")
                pg.screenshot(path=f"p3_{ts}.jpg", type="jpeg", quality=90)
        else:
            os.makedirs("fr", exist_ok=True)
            n = int(DUR * FPS)
            t0 = time.time()
            for i in range(n):
                pg.evaluate(f"render({i / FPS})")
                pg.screenshot(path=f"fr/{i:04d}.jpg", type="jpeg", quality=92)
                if i % 60 == 0: print(i, round(time.time() - t0, 1), flush=True)
            tmp = "blobby-launch-3d.tmp.mp4"
            r = subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", str(FPS), "-i", "fr/%04d.jpg", "-c:v", "libx264", "-crf", "18",
                                "-preset", "veryfast", "-pix_fmt", "yuv420p", "-movflags", "+faststart", tmp])
            if r.returncode == 0: os.replace(tmp, "blobby-launch-3d.mp4")
            print("rc", r.returncode)
        b.close()
    srv.shutdown()

if __name__ == "__main__":
    main()
