"""Blobby launch ad: 1080x1080, 30 fps, ~15.5 s. Drawn with cairo, piped to ffmpeg.
Usage: python3 ad.py preview 1.2 4.9 ...   (writes prev_<t>.png)
       python3 ad.py render                (writes blobby-launch.mp4)
"""
import math, sys, subprocess, random
import cairo
from PIL import Image, ImageDraw, ImageFont

W = H = 1080
FPS = 30
DUR = 15.5

def rgb(h, a=1.0):
    return ((h >> 16) / 255, ((h >> 8) & 255) / 255, (h & 255) / 255, a)

INK = 0x212133; PAPER = 0xFFFAF0; SUNNY = 0xFFC233
OCEAN = (0x4094FA, 0x1A52B3, 0xE0F0FF)
GRAPE = (0x9E75F5, 0x6138B8, 0xF0E8FF)
MINT = (0x38CC9E, 0x0D8061, 0xDEFAED)
CORAL = 0xFF756B; LEAF = 0x4DBD5C

# ---------- easing ----------
def clamp(x, a=0.0, b=1.0): return max(a, min(b, x))
def seg(t, a, b): return clamp((t - a) / (b - a))
def ease_out(x): return 1 - (1 - x) ** 3
def ease_in_out(x): return 3 * x * x - 2 * x * x * x
def back_out(x, s=1.9):
    x -= 1
    return x * x * ((s + 1) * x + s) + 1
def bounce_out(x):
    n, d = 7.5625, 2.75
    if x < 1 / d: return n * x * x
    if x < 2 / d: x -= 1.5 / d; return n * x * x + 0.75
    if x < 2.5 / d: x -= 2.25 / d; return n * x * x + 0.9375
    x -= 2.625 / d; return n * x * x + 0.984375

# ---------- text sprites (PIL -> cairo) ----------
FONT = {w: f"nunito{w}.ttf" for w in (800, 900)}
_cache = {}
def text_surface(txt, size, color=INK, weight=900):
    key = (txt, size, color, weight)
    if key in _cache: return _cache[key]
    f = ImageFont.truetype(FONT[weight], size)
    l, t, r, b = f.getbbox(txt)
    pad = 8
    im = Image.new("RGBA", (r - l + pad * 2, b - t + pad * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = rgb(color)
    d.text((pad - l, pad - t), txt, font=f, fill=(int(c[0]*255), int(c[1]*255), int(c[2]*255), 255))
    s = pil_to_cairo(im)
    _cache[key] = s
    return s

_KEEP = []
def pil_to_cairo(im):
    im = im.convert("RGBA")
    r, g, b, a = im.split()
    # premultiply
    from PIL import ImageChops
    r = ImageChops.multiply(r, a); g = ImageChops.multiply(g, a); b = ImageChops.multiply(b, a)
    data = bytearray(Image.merge("RGBA", (b, g, r, a)).tobytes())
    s = cairo.ImageSurface.create_for_data(data, cairo.FORMAT_ARGB32, im.width, im.height, im.width * 4)
    _KEEP.append(data)
    return s

def draw_sprite(cr, s, cx, cy, scale=1.0, alpha=1.0):
    if alpha <= 0 or scale <= 0: return
    cr.save()
    cr.translate(cx, cy); cr.scale(scale, scale)
    cr.set_source_surface(s, -s.get_width() / 2, -s.get_height() / 2)
    cr.paint_with_alpha(alpha)
    cr.restore()

def caption(cr, lines, t_in, t, t_out=None, y0=170, size=92, gap=104):
    """Pop-in caption block; each line springs in 0.12 s after the previous."""
    for i, (txt, sz, col) in enumerate(lines):
        a = seg(t, t_in + i * 0.12, t_in + i * 0.12 + 0.35)
        if t_out is not None:
            a *= 1 - seg(t, t_out, t_out + 0.25)
        if a <= 0: continue
        sc = 0.6 + 0.4 * back_out(a)
        y = y0 + sum(l[1] * 1.13 for l in lines[:i])
        draw_sprite(cr, text_surface(txt, sz, col), W / 2, y + (1 - a) * 30, sc, clamp(a * 1.4))

# ---------- shapes ----------
def pt(r, x, y): return (r[0] + x * r[2], r[1] + y * r[3])

def drop_path(cr, r, phase=0.0):
    s = math.sin(phase) * 0.025
    r = (r[0] + r[2] * s / 2, r[1] - r[3] * s, r[2] * (1 - s), r[3] * (1 + s))
    cr.move_to(*pt(r, 0.5 + s, 0.03))
    cr.curve_to(*pt(r, 0.58, 0.20), *pt(r, 0.88, 0.40), *pt(r, 0.88, 0.62))
    cr.curve_to(*pt(r, 0.88, 0.82), *pt(r, 0.72, 0.97), *pt(r, 0.5, 0.97))
    cr.curve_to(*pt(r, 0.28, 0.97), *pt(r, 0.12, 0.82), *pt(r, 0.12, 0.62))
    cr.curve_to(*pt(r, 0.12, 0.40), *pt(r, 0.42, 0.20), *pt(r, 0.5 + s, 0.03))
    cr.close_path()

def blob_path(cr, r, phase=0.0, wobble=0.035):
    cx = r[0] + r[2] / 2; cy = r[1] + r[3] / 2 + r[3] * 0.04
    rx = r[2] * 0.46; ry = r[3] * 0.44
    n = 72
    for i in range(n + 1):
        a = i / n * 2 * math.pi
        w = 1 + wobble * math.sin(a * 3 + phase) + wobble * 0.6 * math.sin(a * 2 - phase * 1.3)
        s = math.sin(a)
        ys = s ** 0.75 if s > 0 else s
        x = cx + math.cos(a) * w * rx; y = cy + ys * w * ry
        (cr.move_to if i == 0 else cr.line_to)(x, y)
    cr.close_path()

def pot_path(cr, r):
    rimH = r[3] * 0.24
    rr = rimH * 0.35
    x, y, w = r[0], r[1], r[2]
    cr.new_sub_path()
    cr.arc(x + w - rr, y + rr, rr, -math.pi / 2, 0)
    cr.arc(x + w - rr, y + rimH - rr, rr, 0, math.pi / 2)
    cr.arc(x + rr, y + rimH - rr, rr, math.pi / 2, math.pi)
    cr.arc(x + rr, y + rr, rr, math.pi, 1.5 * math.pi)
    cr.close_path()
    cr.move_to(*pt(r, 0.08, 0.24)); cr.line_to(*pt(r, 0.92, 0.24)); cr.line_to(*pt(r, 0.80, 0.94))
    cr.curve_to(*pt(r, 0.79, 1.0), *pt(r, 0.79, 1.0), *pt(r, 0.74, 1.0))
    cr.line_to(*pt(r, 0.26, 1.0))
    cr.curve_to(*pt(r, 0.21, 1.0), *pt(r, 0.21, 1.0), *pt(r, 0.20, 0.94))
    cr.close_path()

def leaf_path(cr, r):
    cr.move_to(*pt(r, 0, 0.5))
    x0, y0 = pt(r, 0, 0.5); c = pt(r, 0.5, -0.35); x1, y1 = pt(r, 1, 0.5)
    cr.curve_to(x0 + 2 / 3 * (c[0] - x0), y0 + 2 / 3 * (c[1] - y0), x1 + 2 / 3 * (c[0] - x1), y1 + 2 / 3 * (c[1] - y1), x1, y1)
    c = pt(r, 0.5, 1.35)
    cr.curve_to(x1 + 2 / 3 * (c[0] - x1), y1 + 2 / 3 * (c[1] - y1), x0 + 2 / 3 * (c[0] - x0), y0 + 2 / 3 * (c[1] - y0), x0, y0)
    cr.close_path()

def stroke_ink(cr, lw):
    cr.set_source_rgba(*rgb(INK)); cr.set_line_width(lw)
    cr.set_line_join(cairo.LINE_JOIN_ROUND); cr.set_line_cap(cairo.LINE_CAP_ROUND); cr.stroke()

def liquid(cr, path_fn, r, level, t, colors, size):
    main, deep, pastel = colors
    cr.save()
    path_fn(cr, r); cr.clip()
    cr.set_source_rgba(*rgb(pastel)); cr.paint()
    if level > 0.001:
        top = r[1] + r[3] * (1 - level * 0.94) - r[3] * 0.02
        for amp, ph, fill in ((size * 0.03, t * 2.0 + 1.6, rgb(main, 0.45)), (size * 0.035, t * 2.6, None)):
            cr.move_to(r[0] - 10, r[1] + r[3] + 10)
            for i in range(0, 41):
                x = r[0] - 10 + (r[2] + 20) * i / 40
                y = top + math.sin(i / 40 * 2 * math.pi * 1.2 + ph) * amp
                cr.line_to(x, y)
            cr.line_to(r[0] + r[2] + 10, r[1] + r[3] + 10); cr.close_path()
            if fill:
                cr.set_source_rgba(*fill)
            else:
                g = cairo.LinearGradient(0, top, 0, r[1] + r[3])
                g.add_color_stop_rgba(0, *rgb(main)); g.add_color_stop_rgba(1, *rgb(deep))
                cr.set_source(g)
            cr.fill()
        # bubbles
        random.seed(5)
        for i in range(6):
            bx = r[0] + r[2] * (0.25 + 0.5 * random.random())
            sp = 0.25 + random.random() * 0.3
            yy = (random.random() + t * sp) % 1.0
            by = r[1] + r[3] - yy * r[3] * level * 0.9
            if by > top + 10:
                cr.arc(bx, by, size * (0.012 + 0.01 * random.random()), 0, 2 * math.pi)
                cr.set_source_rgba(1, 1, 1, 0.55); cr.fill()
    cr.restore()

def face(cr, cx, cy, size, t, mood="normal", progress=0.5, glasses=False, bow=False):
    """mood: normal | happy | sleepy"""
    lw = max(3, size * 0.03)
    ex = size * 0.135; ew = size * 0.12; eh = size * 0.16
    blink = (t % 3.7) < 0.13 and mood == "normal"
    look = math.sin(t * 0.8) * size * 0.012
    for sx in (-1, 1):
        x = cx + sx * ex; y = cy - size * 0.05
        if mood == "sleepy":
            cr.move_to(x - ew / 2, y); cr.curve_to(x - ew / 4, y + eh * 0.25, x + ew / 4, y + eh * 0.25, x + ew / 2, y)
            stroke_ink(cr, lw * 0.95)
        elif mood == "happy":
            cr.move_to(x - ew / 2, y + eh * 0.1); cr.curve_to(x - ew / 4, y - eh * 0.28, x + ew / 4, y - eh * 0.28, x + ew / 2, y + eh * 0.1)
            stroke_ink(cr, lw)
        else:
            cr.save(); cr.translate(x, y); cr.scale(ew / 2, (eh / 2) * (0.1 if blink else 1)); cr.arc(0, 0, 1, 0, 2 * math.pi); cr.restore()
            cr.set_source_rgba(1, 1, 1, 1); cr.fill_preserve(); stroke_ink(cr, size * 0.018)
            if not blink:
                cr.arc(x + look, y + eh * 0.1, ew * 0.275, 0, 2 * math.pi); cr.set_source_rgba(*rgb(INK)); cr.fill()
                cr.arc(x + look + ew * 0.1, y - eh * 0.02, ew * 0.09, 0, 2 * math.pi); cr.set_source_rgba(1, 1, 1, 1); cr.fill()
    if glasses:
        for sx in (-1, 1):
            x = cx + sx * ex; y = cy - size * 0.04
            w, h = size * 0.2, size * 0.13
            rr = h * 0.45
            cr.new_sub_path()
            cr.arc(x + w / 2 - rr, y - h / 2 + rr, rr, -math.pi / 2, 0); cr.arc(x + w / 2 - rr, y + h / 2 - rr, rr, 0, math.pi / 2)
            cr.arc(x - w / 2 + rr, y + h / 2 - rr, rr, math.pi / 2, math.pi); cr.arc(x - w / 2 + rr, y - h / 2 + rr, rr, math.pi, 1.5 * math.pi)
            cr.close_path(); cr.set_source_rgba(*rgb(INK)); cr.fill()
            cr.move_to(x - w * 0.3, y - h * 0.18); cr.line_to(x - w * 0.05, y - h * 0.28)
            cr.set_source_rgba(1, 1, 1, 0.7); cr.set_line_width(h * 0.14); cr.stroke()
        cr.move_to(cx - size * 0.045, cy - size * 0.04); cr.line_to(cx + size * 0.045, cy - size * 0.04); stroke_ink(cr, lw * 1.2)
    my = cy + size * 0.07
    if mood == "happy":
        mw, mh = size * 0.26, size * 0.11
        cr.move_to(cx - mw / 2, my - mh * 0.3); cr.curve_to(cx - mw / 2, my + mh, cx + mw / 2, my + mh, cx + mw / 2, my - mh * 0.3)
        cr.close_path(); cr.set_source_rgba(*rgb(INK)); cr.fill()
        cr.save(); cr.translate(cx, my + mh * 0.42); cr.scale(size * 0.06, size * 0.025); cr.arc(0, 0, 1, 0, 2 * math.pi); cr.restore()
        cr.set_source_rgba(1.0, 0.45, 0.5, 1); cr.fill()
    elif mood == "sleepy":
        cr.save(); cr.translate(cx, my); cr.scale(size * 0.035, size * 0.025); cr.arc(0, 0, 1, 0, 2 * math.pi); cr.restore()
        stroke_ink(cr, lw * 0.8)
        zt = (t * 0.6) % 1.0
        draw_sprite(cr, text_surface("z", int(size * 0.2), INK, 900), cx + size * 0.28 + zt * size * 0.05, cy - size * 0.2 - zt * size * 0.12, 1, 0.7 * (1 - zt * 0.8))
        draw_sprite(cr, text_surface("z", int(size * 0.13), INK, 900), cx + size * 0.2, cy - size * 0.12 - ((zt + 0.5) % 1) * size * 0.1, 1, 0.5)
    else:
        mw = size * 0.22; curve = -0.25 + progress * 1.1
        cr.move_to(cx - mw / 2, my); cr.curve_to(cx - mw / 4, my + curve * size * 0.09, cx + mw / 4, my + curve * size * 0.09, cx + mw / 2, my)
        stroke_ink(cr, lw)
    if mood == "happy" or progress > 0.45:
        for sx in (-1, 1):
            cr.save(); cr.translate(cx + sx * size * 0.26, cy + size * 0.06); cr.scale(size * 0.06, size * 0.035); cr.arc(0, 0, 1, 0, 2 * math.pi); cr.restore()
            cr.set_source_rgba(1.0, 0.55, 0.6, 0.55); cr.fill()
    if bow:
        bw, bh = size * 0.3, size * 0.13
        by = cy + size * 0.2
        cr.move_to(cx, by); cr.line_to(cx - bw / 2, by - bh / 2); cr.line_to(cx - bw / 2, by + bh / 2); cr.close_path()
        cr.move_to(cx, by); cr.line_to(cx + bw / 2, by - bh / 2); cr.line_to(cx + bw / 2, by + bh / 2); cr.close_path()
        cr.set_source_rgba(*rgb(CORAL)); cr.fill_preserve(); stroke_ink(cr, lw * 0.7)
        cr.arc(cx, by, bh * 0.25, 0, 2 * math.pi); cr.set_source_rgba(*rgb(CORAL)); cr.fill_preserve(); stroke_ink(cr, lw * 0.7)

def gloss(cr, x, y, size):
    cr.save(); cr.translate(x, y); cr.rotate(math.radians(-28)); cr.scale(size * 0.06, size * 0.11)
    cr.arc(0, 0, 1, 0, 2 * math.pi); cr.restore(); cr.set_source_rgba(1, 1, 1, 0.6); cr.fill()

def party_hat(cr, cx, bottom, size, tilt=-12):
    w, h = size * 0.2, size * 0.25
    cr.save(); cr.translate(cx, bottom); cr.rotate(math.radians(tilt))
    cr.move_to(0, -h); cr.line_to(w / 2, 0); cr.curve_to(w / 4, h * 0.1, -w / 4, h * 0.1, -w / 2, 0); cr.close_path()
    cr.set_source_rgba(*rgb(GRAPE[0])); cr.fill_preserve(); stroke_ink(cr, max(3, size * 0.022))
    for k in (0.35, 0.65):
        cr.move_to(-w / 2 * (1 - k) * 0.95, -h * k + h * 0.02); cr.line_to(w / 2 * (1 - k) * 0.95, -h * k - h * 0.06)
        cr.set_source_rgba(*rgb(SUNNY)); cr.set_line_width(size * 0.022); cr.stroke()
    cr.arc(0, -h, size * 0.035, 0, 2 * math.pi); cr.set_source_rgba(*rgb(SUNNY)); cr.fill_preserve(); stroke_ink(cr, max(2, size * 0.016))
    cr.restore()

def crown(cr, cx, bottom, size, tilt=8):
    w, h = size * 0.3, size * 0.18
    cr.save(); cr.translate(cx - w / 2, bottom - h); cr.rotate(math.radians(tilt))
    r = (0, 0, w, h)
    cr.move_to(*pt(r, 0.04, 1.0)); cr.line_to(*pt(r, 0.0, 0.15)); cr.line_to(*pt(r, 0.27, 0.5)); cr.line_to(*pt(r, 0.5, 0.0))
    cr.line_to(*pt(r, 0.73, 0.5)); cr.line_to(*pt(r, 1.0, 0.15)); cr.line_to(*pt(r, 0.96, 1.0)); cr.close_path()
    cr.set_source_rgba(*rgb(SUNNY)); cr.fill_preserve(); stroke_ink(cr, max(3, size * 0.022))
    for x in (0.27, 0.5, 0.73):
        cr.arc(*pt(r, x, 0.75), size * 0.018, 0, 2 * math.pi); cr.set_source_rgba(*rgb(CORAL)); cr.fill()
    cr.restore()

# ---------- characters ----------
def draw_drop(cr, cx, cy, size, t, level, mood="normal", glasses=False, bow=False, squash=0.0):
    cr.save(); cr.translate(cx, cy + size / 2); cr.scale(1 + squash, 1 - squash); cr.translate(-cx, -cy - size / 2)
    r = (cx - size / 2, cy - size / 2, size, size)
    liquid(cr, lambda c, rr: drop_path(c, rr, t * 2.2), r, level, t, OCEAN, size)
    gloss(cr, cx - size * 0.2, cy + size * 0.05, size)
    drop_path(cr, r, t * 2.2); stroke_ink(cr, max(4, size * 0.03))
    face(cr, cx, cy + size * 0.15, size * 0.82, t, mood, level, glasses, bow)
    cr.restore()

def draw_blob(cr, cx, cy, size, t, level, colors=GRAPE, mood="normal", squash=0.0):
    cr.save(); cr.translate(cx, cy + size / 2); cr.scale(1 + squash, 1 - squash); cr.translate(-cx, -cy - size / 2)
    r = (cx - size / 2, cy - size / 2, size, size)
    liquid(cr, lambda c, rr: blob_path(c, rr, t * 2.2), r, level, t, colors, size)
    gloss(cr, cx - size * 0.27, cy - size * 0.16, size)
    blob_path(cr, r, t * 2.2); stroke_ink(cr, max(4, size * 0.03))
    face(cr, cx, cy, size, t, mood, level)
    cr.restore()

def draw_sprout(cr, cx, cy, size, t, p, mood="normal"):
    lw = max(3, size * 0.026)
    maxStem = size * 0.44
    stemH = max(size * 0.05, maxStem * p)
    potTop = cy + size * 0.5 - size * 0.5  # pot occupies bottom half
    pot = (cx - size * 0.39, cy, size * 0.78, size * 0.5)
    base = (cx, cy + size * 0.02)
    sway = math.radians(math.sin(t * 1.6) * 5)
    cr.save(); cr.translate(*base); cr.rotate(sway)
    # stem
    sw = size * 0.05
    cr.new_sub_path(); cr.arc(0, -stemH + sw / 2, sw / 2, math.pi, 0); cr.line_to(sw / 2, 0); cr.line_to(-sw / 2, 0); cr.close_path()
    cr.set_source_rgba(*rgb(LEAF)); cr.fill_preserve(); stroke_ink(cr, lw * 0.7)
    for i, f in enumerate((0.22, 0.42, 0.62, 0.80)):
        g = clamp((p - f) * 5)
        if g <= 0.01: continue
        left = i % 2 == 0
        cr.save(); cr.translate(0, -f * maxStem)
        cr.rotate(math.radians((200 if left else -20) + math.sin(t * 2.4 + i) * 6)); cr.scale(g, g)
        leaf_path(cr, (0, -size * 0.05, size * 0.2, size * 0.1))
        cr.set_source_rgba(*rgb(LEAF)); cr.fill_preserve(); stroke_ink(cr, lw * 0.7 / max(g, 0.3))
        cr.restore()
    bloom = clamp((p - 0.97) * 33)
    if bloom > 0:
        cr.save(); cr.translate(0, -stemH + size * 0.02); cr.rotate(t * 0.6); cr.scale(bloom, bloom)
        pr = size * 0.045
        for i in range(6):
            a = i * math.pi / 3
            cr.arc(math.sin(a) * pr * 1.24, -math.cos(a) * pr * 1.24, pr, 0, 2 * math.pi)
            cr.set_source_rgba(*rgb(CORAL)); cr.fill_preserve(); stroke_ink(cr, lw * 0.6)
        cr.arc(0, 0, pr * 0.85, 0, 2 * math.pi); cr.set_source_rgba(*rgb(SUNNY)); cr.fill_preserve(); stroke_ink(cr, lw * 0.6)
        cr.restore()
    cr.restore()
    # soil + pot
    cr.save(); cr.translate(cx, cy + size * 0.035); cr.scale(size * 0.33, size * 0.04); cr.arc(0, 0, 1, 0, 2 * math.pi); cr.restore()
    cr.set_source_rgba(0.36, 0.24, 0.16, 1); cr.fill()
    pot_path(cr, pot)
    g = cairo.LinearGradient(0, pot[1], 0, pot[1] + pot[3])
    g.add_color_stop_rgba(0, *rgb(GRAPE[0])); g.add_color_stop_rgba(1, *rgb(GRAPE[1]))
    cr.set_source(g); cr.fill_preserve(); stroke_ink(cr, lw)
    face(cr, cx, cy + size * 0.31, size * 0.58, t, mood, p)

# ---------- background ----------
random.seed(11)
SPARKS = [(random.uniform(60, W - 60), random.uniform(60, H - 60), random.uniform(16, 30), random.uniform(0, 6)) for _ in range(10)]
CONF = [(random.uniform(-1, 1), random.uniform(0.6, 1.2), random.choice([CORAL, OCEAN[0], MINT[0], GRAPE[0], PAPER]), random.uniform(0, 6)) for _ in range(40)]

def background(cr, t):
    cr.set_source_rgba(*rgb(SUNNY)); cr.paint()
    for i, (bx, by, r) in enumerate(((180, 880, 300), (930, 260, 250), (980, 980, 200), (90, 150, 160))):
        dx = math.sin(t * 0.5 + i) * 30; dy = math.cos(t * 0.4 + i * 2) * 24
        cr.arc(bx + dx, by + dy, r, 0, 2 * math.pi); cr.set_source_rgba(*rgb(PAPER, 0.35)); cr.fill()
    for (x, y, s, ph) in SPARKS:
        a = 0.35 + 0.35 * math.sin(t * 2 + ph)
        draw_sprite(cr, spark_surface(int(s)), x, y + math.sin(t + ph) * 6, 1, a)

_sp = {}
def spark_surface(s):
    if s in _sp: return _sp[s]
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, s * 2 + 4, s * 2 + 4)
    c = cairo.Context(surf); c.translate(s + 2, s + 2)
    pts=[(0,-s),(s,0),(0,s),(-s,0)]
    c.move_to(*pts[0])
    for k in range(1,5):
        x,y=pts[k%4]; c.curve_to(0,0,0,0,x,y)
    c.close_path(); c.set_source_rgba(*rgb(INK)); c.fill()
    _sp[s] = surf
    return surf

def confetti(cr, t, t0, cx, cy):
    u = t - t0
    if u < 0 or u > 1.6: return
    for (dx, sp, col, ph) in CONF:
        x = cx + dx * 420 * ease_out(clamp(u / 0.6)) + math.sin(u * 4 + ph) * 20
        y = cy - 300 * sp * ease_out(clamp(u / 0.5)) + 600 * max(0, u - 0.4) ** 2 * sp
        cr.save(); cr.translate(x, y); cr.rotate(u * 6 + ph)
        cr.rectangle(-9, -5, 18, 10); cr.set_source_rgba(*rgb(col, 1 - clamp((u - 1.1) / 0.5))); cr.fill()
        cr.restore()

def chip(cr, txt, cx, cy, alpha, scale=1.0, fill=PAPER, size=48):
    if alpha <= 0: return
    s = text_surface(txt, size, INK, 900)
    w = s.get_width() + 50; h = size * 1.45
    cr.save(); cr.translate(cx, cy); cr.scale(scale, scale)
    r = h / 2
    cr.new_sub_path(); cr.arc(w / 2 - r, 0, r, -math.pi / 2, math.pi / 2); cr.arc(-w / 2 + r, 0, r, math.pi / 2, 1.5 * math.pi); cr.close_path()
    cr.set_source_rgba(*rgb(fill, alpha)); cr.fill_preserve()
    cr.set_source_rgba(*rgb(INK, alpha)); cr.set_line_width(6); cr.stroke()
    cr.restore()
    draw_sprite(cr, s, cx, cy, scale, alpha)

ICON = None
def icon_surface():
    global ICON
    if ICON is None:
        im = Image.open("/home/claude/ios-blobby/Blobby/Assets.xcassets/AppIcon.appiconset/AppIcon.png").convert("RGBA").resize((300, 300), Image.LANCZOS)
        mask = Image.new("L", im.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, 299, 299), radius=68, fill=255)
        im.putalpha(mask)
        ICON = pil_to_cairo(im)
    return ICON

# ---------- timeline ----------
S1, S2, S3, S4, S5, S6 = 0.0, 2.6, 5.6, 8.6, 11.2, 12.8
SIZE = 460
CY = 660

def slide_x(t, t_in, t_out):
    """enter from right, exit to left"""
    a = back_out(seg(t, t_in, t_in + 0.45), 1.3)
    x = W / 2 + (1 - a) * 800
    if t_out is not None:
        b = seg(t, t_out, t_out + 0.35)
        x -= ease_in_out(b) * 900
    return x

def frame(t):
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
    cr = cairo.Context(surf)
    background(cr, t)

    if t < S2 + 0.1:
        # Meet Blobby: drop in with bounce
        f = seg(t, 0.15, 1.0)
        y = -400 + (CY + 400) * bounce_out(f)
        impact = 0.0
        for ti in (0.15 + 0.85 * 0.364, 0.15 + 0.85 * 0.727, 0.15 + 0.85 * 0.909):
            d = t - ti
            if 0 <= d < 0.18: impact = max(impact, math.sin(d / 0.18 * math.pi) * 0.12)
        x = W / 2 - ease_in_out(seg(t, S2 - 0.3, S2 + 0.05)) * 900
        draw_blob(cr, x, y, SIZE, t, 0.55, GRAPE, "happy" if t > 1.1 else "normal", impact)
        caption(cr, [("Meet Blobby", 110, INK), ("A little buddy for every habit", 54, INK)], 0.9, t, S2 - 0.35)

    if S2 - 0.1 <= t < S3 + 0.1:
        taps = [3.2, 3.75, 4.3, 4.85]
        lv = 0.08
        for i, tp in enumerate(taps):
            lv += (0.23) * ease_out(seg(t, tp, tp + 0.35))
        lv = min(lv, 1.0)
        full = t > taps[-1] + 0.3
        sq = 0
        for tp in taps:
            d = t - tp
            if 0 <= d < 0.2: sq = math.sin(d / 0.2 * math.pi) * 0.06
        x = slide_x(t, S2, S3 - 0.3)
        draw_drop(cr, x, CY - 20, SIZE + 30, t, lv, "happy" if full else "normal", squash=sq)
        for tp in taps:
            u = t - tp
            if 0 <= u < 0.9:
                draw_sprite(cr, text_surface("+250 ml", 56, OCEAN[1], 900), x + 250, CY - 120 - u * 140, 1, 1 - clamp((u - 0.5) / 0.4))
        confetti(cr, t, taps[-1] + 0.3, x, CY - 60)
        caption(cr, [("Drink water,", 96, INK), ("Droplet fills up", 96, INK)], S2 + 0.25, t, S3 - 0.35)

    if S3 - 0.1 <= t < S4 + 0.1:
        p = 0.0
        steps = [6.1, 6.6, 7.1, 7.6]
        for tp in steps:
            p += 0.25 * ease_out(seg(t, tp, tp + 0.4))
        p = min(1.0, p)
        x = slide_x(t, S3, S4 - 0.3)
        draw_sprout(cr, x, CY + 10, SIZE + 60, t, p, "happy" if p >= 0.999 else "normal")
        confetti(cr, t, 8.0, x, CY - 120)
        caption(cr, [("Read a page,", 96, INK), ("Sprout grows", 96, INK)], S3 + 0.25, t, S4 - 0.35)

    if S4 - 0.1 <= t < S5 + 0.1:
        x = slide_x(t, S4, S5 - 0.3)
        days = 1 + int(clamp((t - 8.95) / 1.5) * 6.999)
        hat = seg(t, 9.55, 9.85)        # day 3
        bow = t > 10.05                 # day 5
        crn = seg(t, 10.45, 10.75)      # day 7
        size = SIZE - 20
        dy = CY + 60
        draw_drop(cr, x, dy, size, t, 0.7, "happy" if t > 10.45 else "normal", glasses=t > 10.45, bow=bow)
        topY = dy - size / 2 + size * 0.05
        if hat > 0 and crn < 1:
            party_hat(cr, x + size * 0.02, topY - (1 - bounce_out(hat)) * 300 + crn * -200, size * 1.1, -12 - crn * 40)
        if crn > 0:
            crown(cr, x + 6, topY + 14 - (1 - bounce_out(crn)) * 300, size * 1.1)
        a = seg(t, 8.85, 9.1) * (1 - seg(t, S5 - 0.35, S5 - 0.1))
        pop = 1 + 0.12 * math.sin(clamp((t - 8.95) % 0.25 / 0.25) * math.pi) if 8.95 < t < 10.5 else 1
        chip(cr, f"{days}-day streak", x, dy + size / 2 + 60, a, pop, PAPER, 50)
        confetti(cr, t, 10.5, x, dy - 140)
        caption(cr, [("Streaks earn", 96, INK), ("hats and crowns", 96, INK)], S4 + 0.25, t, S5 - 0.35)

    if S5 - 0.1 <= t < S6 + 0.1:
        x = slide_x(t, S5, S6 - 0.3)
        awake = t > 12.0
        hop = 0
        if awake:
            u = t - 12.0
            hop = -abs(math.sin(clamp(u / 0.5) * math.pi)) * 70
        draw_blob(cr, x, CY + 70 + hop, SIZE - 20, t, 0.55, MINT, "happy" if awake else "sleepy",
                  0.08 * math.sin(clamp((t - 12.0) / 0.25) * math.pi) if awake else 0)
        if awake:
            party_hat(cr, x + 20, CY + 70 + hop - (SIZE - 20) * 0.35, (SIZE - 20) * 1.1, 10)
        if not awake:
            caption(cr, [("Missed a day?", 100, INK)], S5 + 0.25, t, 11.9)
        else:
            caption(cr, [("No guilt.", 100, INK), ("Your buddy keeps it all", 60, INK)], 12.05, t, S6 - 0.3)

    if t >= S6:
        u = t - S6
        a = back_out(seg(u, 0.0, 0.5), 1.6)
        draw_sprite(cr, icon_surface(), W / 2, 330, a, clamp(u / 0.2))
        # icon outline shadow
        draw_sprite(cr, text_surface("Blobby", 118, INK), W / 2, 590, 0.7 + 0.3 * back_out(seg(u, 0.25, 0.6)), seg(u, 0.25, 0.5))
        draw_sprite(cr, text_surface("Habit Tracker", 60, INK, 800), W / 2, 680, 1, seg(u, 0.4, 0.65))
        draw_sprite(cr, text_surface("Free to start · No subscription · No ads", 40, INK, 800), W / 2, 765, 1, seg(u, 0.55, 0.8))
        chip(cr, "Now on the App Store", W / 2, 885, seg(u, 0.75, 1.0), 0.85 + 0.15 * back_out(seg(u, 0.75, 1.1)), INK if False else PAPER, 52)
    return surf

def main():
    if sys.argv[1] == "preview":
        for ts in sys.argv[2:]:
            frame(float(ts)).write_to_png(f"prev_{ts}.png")
        return
    n = int(DUR * FPS)
    tmp = "blobby-launch.tmp.mp4"
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "bgr0", "-s", f"{W}x{H}", "-r", str(FPS),
                          "-i", "-", "-c:v", "libx264", "-crf", "18", "-preset", "veryfast", "-pix_fmt", "yuv420p", "-movflags", "+faststart", tmp],
                         stdin=subprocess.PIPE)
    for i in range(n):
        s = frame(i / FPS)
        s.flush()
        p.stdin.write(bytes(s.get_data()))
    p.stdin.close(); p.wait()
    import os
    if p.returncode == 0: os.replace(tmp, "blobby-launch.mp4")
    print("rc", p.returncode)

if __name__ == "__main__":
    main()
