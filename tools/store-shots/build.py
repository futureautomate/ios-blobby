"""Builds the headline App Store screenshot strip for Blobby.

One continuous canvas (N panels x 1206 wide, 2622 tall) so background shapes flow
across panel edges, rendered with Playwright, then sliced into one PNG per panel.
Usage: python3 build.py   (reads src/*.png, writes out/NN.png and out/strip.jpg)
"""
import json, os, sys
from PIL import Image
from playwright.sync_api import sync_playwright

W, H = 1206, 2622
INK, PAPER, SUNNY, NIGHT = "#212133", "#FFFAF0", "#FFC233", "#1B1733"

# (headline, kind, source, options)
PANELS = [
    ("Every habit gets\na buddy", "phone", "01-today.png", {"pills": ["No ads", "No account", "Private"]}),
    ("Tap + and watch\nit fill up", "phone", "02-water.png", {"tilt": -2}),
    ("Streaks earn hats\nand crowns", "phone", "03-levelup.png", {"tilt": 2}),
    ("Miss a day?\nNo guilt.", "phone", "09-comeback.png", {}),
    ("Log right from your\nHome Screen", "widgets", "10-widgets.png", {}),
    ("See your week\nat a glance", "phone", "05-reports.png", {"tilt": -2}),
    ("Share your\nprogress", "phone", "06-share.png", {"tilt": 2}),
    ("Easy on the eyes\nat night", "phone", "07-night.png", {"night": True}),
]


def widget_crops(path):
    """Finds the three widget cards in the gallery screenshot (cards on black)."""
    im = Image.open(path).convert("RGB")
    w, h = im.size
    px = im.load()
    rows = []
    in_card, start = False, 0
    top = int(h * 0.06)  # skip status bar
    for y in range(top, h):
        lit = sum(1 for x in range(0, w, 6) if sum(px[x, y]) > 60) > 8
        if lit and not in_card:
            in_card, start = True, y
        elif not lit and in_card:
            in_card = False
            if y - start > 120:
                rows.append((start, y))
    boxes = []
    for (y0, y1) in rows:
        mid = (y0 + y1) // 2
        xs = [x for x in range(w) if sum(px[x, mid]) > 60]
        boxes.append((min(xs), y0, max(xs) + 1, y1))
    out = []
    for i, b in enumerate(boxes[:3]):
        name = f"_widget{i}.png"
        im.crop(b).save(name)
        out.append((name, b[2] - b[0], b[3] - b[1]))
    return out


def panel_html(i, p):
    head, kind, src, opt = p
    x0 = i * W
    night = opt.get("night")
    color = PAPER if night else INK
    lines = "<br>".join(head.split("\n"))
    html = [f'<div class="head" style="left:{x0}px;color:{color}">{lines}</div>']
    if opt.get("pills"):
        pills = "".join(f'<span class="pill">{t}</span>' for t in opt["pills"])
        html.append(f'<div class="pills" style="left:{x0}px">{pills}</div>')
    top = 640 if opt.get("pills") else 560
    if kind == "phone":
        pw = 960
        tilt = opt.get("tilt", 0)
        html.append(
            f'<div class="phone{" nightp" if night else ""}" style="left:{x0 + (W - pw)//2}px;top:{top}px;width:{pw}px;'
            f'transform:rotate({tilt}deg)"><img src="src/{src}"></div>')
    else:
        crops = opt["crops"]
        # small + medium + large stacked, slight alternating tilt
        y = 610
        layout = [(0.62, -3, 0.5), (0.98, 2, 0.5), (0.98, -1.5, 0.5)]
        for (name, cw, ch), (scale, tilt, cx) in zip(crops, layout):
            dw = int(W * scale * 0.9) if cw > 700 else int(cw * 1.25)
            dh = int(ch * dw / cw)
            html.append(
                f'<div class="widget" style="left:{x0 + (W - dw)//2}px;top:{y}px;width:{dw}px;'
                f'height:{dh}px;transform:rotate({tilt}deg)"><img src="{name}"></div>')
            y += dh + 60
    return "\n".join(html)


def background(n):
    """Sunny strip with cream blobs crossing panel seams; the last panel is night."""
    total = n * W
    shapes = []
    # cream blobs straddling seams (centre on the seam so they flow across)
    for k in range(1, n - 1):
        cx = k * W + (180 if k % 2 else -160)
        cy = 1900 if k % 2 else 900
        r = 520 if k % 2 else 420
        shapes.append(f'<div class="blob" style="left:{cx - r}px;top:{cy - r}px;width:{2*r}px;height:{2*r}px"></div>')
    # sparkles
    import random
    random.seed(7)
    for k in range(n - 1):
        for _ in range(3):
            x = k * W + random.randint(60, W - 60)
            y = random.choice([random.randint(90, 160), random.randint(470, 560)])
            s = random.randint(34, 58)
            shapes.append(f'<div class="spark" style="left:{x}px;top:{y}px;font-size:{s}px">✦</div>')
    # night panel: wavy edge entering from the previous panel, plus stars
    nx = (n - 1) * W
    shapes.append(f'<div class="night" style="left:{nx - 140}px;width:{W + 140}px"></div>')
    random.seed(3)
    for _ in range(26):
        x = nx + random.randint(-60, W - 40)
        y = random.randint(40, H - 80)
        s = random.randint(8, 18)
        shapes.append(f'<div class="star" style="left:{x}px;top:{y}px;width:{s}px;height:{s}px"></div>')
    shapes.append(f'<div class="moon" style="left:{nx + W - 250}px;top:470px"></div>')
    return total, "\n".join(shapes)


def main():
    os.makedirs("out", exist_ok=True)
    panels = []
    for p in PANELS:
        head, kind, src, opt = p
        if not os.path.exists(os.path.join("src", src)):
            alt = {"09-comeback.png": "04-add.png", "10-widgets.png": "04-add.png"}[src]
            print(f"missing {src}, using {alt} as a stand-in")
            p = (head, "phone", alt, {})
        elif kind == "widgets":
            opt = dict(opt, crops=widget_crops(os.path.join("src", src)))
            p = (head, kind, src, opt)
        panels.append(p)
    n = len(panels)
    total, bg = background(n)
    body = bg + "\n" + "\n".join(panel_html(i, p) for i, p in enumerate(panels))
    html = f"""<!doctype html><html><head><meta charset="utf-8"><style>
@font-face {{ font-family: N; src: url(nunito-latin-900-normal.woff2); font-weight: 900; }}
@font-face {{ font-family: N; src: url(nunito-latin-800-normal.woff2); font-weight: 800; }}
html,body {{ margin:0; }}
#c {{ position:relative; width:{total}px; height:{H}px; background:{SUNNY}; overflow:hidden; }}
.blob {{ position:absolute; border-radius:50%; background:{PAPER}; opacity:.55; }}
.spark {{ position:absolute; color:{INK}; opacity:.85; line-height:1; }}
.night {{ position:absolute; top:0; height:{H}px; background:{NIGHT};
  clip-path: path('M140 0 C 40 300, 230 600, 140 900 S 40 1500, 140 1800 S 240 2400, 140 {H} L {W+140} {H} L {W+140} 0 Z'); }}
.star {{ position:absolute; background:#FFF3DC; border-radius:50%; opacity:.8; }}
.moon {{ position:absolute; width:120px; height:120px; border-radius:50%; background:#FFD34D;
  box-shadow: inset -34px -10px 0 0 {NIGHT}; transform: rotate(-20deg); }}
.head {{ position:absolute; top:150px; width:{W}px; text-align:center; font-family:N; font-weight:900;
  font-size:112px; line-height:1.04; letter-spacing:-1.5px; }}
.pills {{ position:absolute; top:430px; width:{W}px; display:flex; justify-content:center; gap:22px; }}
.pill {{ font-family:N; font-weight:800; font-size:44px; color:{INK}; background:#fff; border:6px solid {INK};
  border-radius:999px; padding:10px 34px; box-shadow:0 8px 0 {INK}; }}
.phone {{ position:absolute; border:16px solid {INK}; border-radius:150px; overflow:hidden; background:{INK};
  box-shadow: 0 30px 0 {INK}; transform-origin: 50% 0; }}
.nightp {{ border-color:#5A4FA0; box-shadow:0 30px 0 #0C0A1A; }}
.phone img {{ display:block; width:100%; border-radius:134px; }}
.widget {{ position:absolute; border:12px solid {INK}; border-radius:84px; overflow:hidden;
  box-shadow: 0 22px 0 {INK}; background:#fff; }}
.widget img {{ display:block; width:100%; height:100%; object-fit:cover; }}
</style></head><body><div id="c">{body}</div></body></html>"""
    open("strip.html", "w").write(html)
    with sync_playwright() as pw:
        b = pw.chromium.launch()
        pg = b.new_page(viewport={"width": total, "height": H})
        pg.goto("file://" + os.path.abspath("strip.html"))
        pg.wait_for_timeout(800)
        pg.locator("#c").screenshot(path="out/strip.png")
        b.close()
    strip = Image.open("out/strip.png").convert("RGB")
    for i in range(n):
        strip.crop((i * W, 0, (i + 1) * W, H)).save(f"out/{i+1:02d}.png")
    strip.resize((total // 8, H // 8)).save("out/strip_small.jpg", quality=88)
    print("done", n, "panels")


if __name__ == "__main__":
    main()
