"""Cuts the faction screen's frames out of the mockup the user drew up (build/ui/mockup.jpg, 1387x704),
into art/ui/. Text and pictures in the mockup are left behind: a stretchable middle is the median of a clean run of columns.
blender -b --factory-startup -P tools/ui.py"""
import numpy as np, OpenImageIO as oiio

src = oiio.ImageBuf("build/ui/mockup.jpg").get_pixels(oiio.FLOAT)[..., :3].astype(np.float32)

def cut(x0, y0, x1, y1): return src[y0:y1, x0:x1].copy()
def middle(x0, x1, y0, y1, wide=8): return np.repeat(np.median(src[y0:y1, x0:x1], axis=1, keepdims=True), wide, 1)
def rgba(a, alpha=1.0): return np.dstack([a, np.full(a.shape[:2], alpha, np.float32)])
def save(name, a):
    if a.shape[2] == 3: a = rgba(a)
    a = np.ascontiguousarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
    o = oiio.ImageOutput.create("art/ui/%s.png" % name); s = oiio.ImageSpec(a.shape[1], a.shape[0], 4, oiio.UINT8); s.attribute("oiio:UnassociatedAlpha", 1)
    o.open("art/ui/%s.png" % name, s); o.write_image(a); o.close()
def size(a, w, h):
    b = oiio.ImageBuf(np.ascontiguousarray(a.astype(np.float32)))
    return oiio.ImageBufAlgo.resize(b, filtername="lanczos3", roi=oiio.ROI(0, w, 0, h, 0, 1, 0, a.shape[2])).get_pixels(oiio.FLOAT)
def round_(a, r):
    """Takes the corners off."""
    a = rgba(a) if a.shape[2] == 3 else a; h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w] + .5
    d = np.hypot(np.maximum(np.maximum(r - x, x - (w - r)), 0), np.maximum(np.maximum(r - y, y - (h - r)), 0))
    a[..., 3] *= np.clip(r - d + .5, 0, 1); return a
def bar(x0, x1, y0, y1, mx0, mx1, mirror=True, r=8):
    """Left end, stretchable middle, right end (the left one turned around, as text and pictures sit near the right)."""
    left = cut(x0, y0, x1, y1)
    return round_(np.concatenate([left, middle(mx0, mx1, y0, y1), left[:, ::-1]], 1), r)

# Buttons
save("button", bar(26, 50, 628, 686, 172, 188))
save("chip", bar(428, 446, 81, 126, 434, 448))
save("chip_on", bar(535, 553, 80, 128, 541, 552))
save("start", bar(1110, 1150, 625, 690, 1160, 1198))
save("group", bar(88, 96, 75, 132, 266, 273))
# The parchment with what the choices mean, and the plate with the title.
save("note", round_(np.concatenate([cut(760, 74, 774, 133), np.repeat(np.percentile(src[74:133, 1070:1340], 85, axis=1, keepdims=True).astype(np.float32), 8, 1), cut(1350, 74, 1364, 133)], 1), 6))
plate = np.concatenate([cut(455, 0, 539, 63), middle(536, 541, 0, 63), cut(852, 0, 902, 63)], 1)
# The wall of the mockup around the plate goes: everything near its colour that can be reached from the edge.
plate = round_(plate, 10); h, w = plate.shape[:2]
near = np.abs(plate[..., :3] - np.median(plate[0, :, :3], 0)).max(-1) < .09
seen = np.zeros((h, w), bool); todo = [(y, x) for y in range(h) for x in (0, w - 1)] + [(y, x) for x in range(w) for y in (0, h - 1)]
while todo:
    y, x = todo.pop()
    if 0 <= y < h and 0 <= x < w and near[y, x] and not seen[y, x]:
        seen[y, x] = True; todo += [(y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)]
plate[seen, 3] = 0
save("title", plate)

# Cards, one for each faction, at the height they have in the game.
TALL = 112
CARDS = {"crown": (147, 296), "ember": (307, 450), "horde": (462, 607)}
def tint(a, colour):
    lum = a[..., :3] @ np.array([.3, .55, .15], np.float32)
    out = a.copy(); out[..., :3] = np.clip(lum[..., None] * np.array(colour, np.float32), 0, 1); return out
made = {}
for name, (y0, y1) in CARDS.items():
    left = cut(25, y0, 57, y1)
    fill = np.median(src[y0:y1, 360:640], axis=1).astype(np.float32)
    # Inside the frame the colour only changes slowly from top to bottom, so whatever the lettering left goes.
    soft = fill.copy()
    for r in range(24, len(fill) - 24):
        soft[r] = np.median(fill[max(24, r - 26):min(len(fill) - 24, r + 27)], axis=0)
    card = np.concatenate([left, np.repeat(soft[:, None], 8, 1), left[:, ::-1]], 1)
    gears = rgba(cut(606, y0 + 2, 692, y1 - 2))
    ramp = np.clip(np.minimum(np.arange(86), np.arange(86)[::-1]) / 16.0, 0, 1)
    gears[..., 3] *= ramp[None, :]
    k = TALL / (y1 - y0)
    made[name] = (round_(size(card, round(card.shape[1] * k), TALL), 8), size(gears, round(86 * k), round((y1 - y0 - 4) * k)))
made["rune"] = tuple(tint(a, (1.55, 1.2, .62)) for a in made["ember"])
made["plain"] = tuple(tint(a, (.95, 1.0, 1.12)) for a in made["horde"])
for name, (card, gears) in made.items():
    save("card_" + name, card); save("gears_" + name, gears)

# A base for each unit to stand on: a slab of copper seen from above, with a brass rim.
def poly(w, h, pts):
    y, x = np.mgrid[0:h * 4, 0:w * 4] / 4.0; inside = np.zeros(x.shape, bool)
    for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[:1]):
        if ay != by: inside ^= ((ay > y) != (by > y)) & (x < (bx - ax) * (y - ay) / (by - ay) + ax)
    return inside.reshape(h, 4, w, 4).mean((1, 3)).astype(np.float32)
W, H = 96, 58
def over(base, mask, colour):
    a = mask[..., None]; alpha = a + base[..., 3:] * (1 - a)
    rgb = (np.array(colour, np.float32) * a + base[..., :3] * base[..., 3:] * (1 - a)) / np.maximum(alpha, 1e-4)
    return np.dstack([rgb, alpha]).astype(np.float32)
top = [(48, 4), (92, 26), (48, 48), (4, 26)]
p = np.zeros((H, W, 4), np.float32)
p = over(p, poly(W, H, [(4, 26), (48, 48), (48, 55), (4, 33)]), (.30, .19, .11))
p = over(p, poly(W, H, [(48, 48), (92, 26), (92, 33), (48, 55)]), (.20, .13, .08))
p = over(p, poly(W, H, top), (.72, .55, .30))
p = over(p, poly(W, H, [(48, 8), (84, 26), (48, 44), (12, 26)]), (.36, .24, .15))
for x, y in ((48, 7), (87, 26), (48, 45), (9, 26)):
    p = over(p, poly(W, H, [(x - 2, y), (x, y - 2), (x + 2, y), (x, y + 2)]), (.98, .85, .55))
save("plinth", p)

# The wall behind it all: dark blue paper with a faint drawing of works on it.
W, H = 800, 450
rng = np.random.default_rng(7); y, x = np.mgrid[0:H, 0:W].astype(np.float32)
wall = np.array([.095, .135, .175], np.float32) * (1.12 - .5 * np.hypot((x - W / 2) / W, (y - H / 2) / H))[..., None]
wall += (rng.random((H, W)).astype(np.float32) - .5)[..., None] * .012
def line(ax, ay, bx, by, a=.07):
    n = int(max(abs(bx - ax), abs(by - ay))) + 1
    xs = np.linspace(ax, bx, n).astype(int); ys = np.linspace(ay, by, n).astype(int); ok = (xs >= 0) & (xs < W) & (ys >= 0) & (ys < H)
    wall[ys[ok], xs[ok]] += np.array([.5, .75, .9], np.float32) * a
for _ in range(70):
    cx, cy = rng.integers(0, W), rng.integers(0, H); a, b, c = rng.integers(12, 46), rng.integers(12, 46), rng.integers(8, 34)
    pts = [(cx, cy), (cx + a, cy + a // 2), (cx + a - b, cy + (a + b) // 2), (cx - b, cy + b // 2)]
    for k in range(4):
        (px, py), (qx, qy) = pts[k], pts[(k + 1) % 4]
        line(px, py - c, qx, qy - c); line(px, py - c, px, py)
        if k < 3: line(px, py, qx, qy, .05)
for _ in range(26):
    cx, cy, r = rng.integers(0, W), rng.integers(0, H), rng.integers(6, 24)
    for k in range(48):
        t, u = k * np.pi / 24, (k + 1) * np.pi / 24; q = r * (1.0 if k % 6 < 3 else 1.22); s = r * (1.0 if (k + 1) % 6 < 3 else 1.22)
        line(cx + q * np.cos(t), cy + q * np.sin(t), cx + s * np.cos(u), cy + s * np.sin(u), .08)
save("wall", wall)

# The sidebar of a match: the same paper, darker, behind a brass rail with rivets. It repeats downwards.
W, H = 48, 96
side = np.empty((H, W, 3), np.float32); side[:] = (.082, .112, .145)
side += (rng.random((H, W)).astype(np.float32) - .5)[..., None] * .012
for x, lum in enumerate((.25, .55, .85, 1.0, .9, .72, .55, .38, .2, .1)):
    side[:, x] = np.array((.80, .60, .32), np.float32) * lum
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
for cy in (24, 72):
    d = np.hypot(xx - 4.5, yy - cy)
    side[d < 3.6] = (.30, .21, .11); side[d < 2.6] = (.86, .68, .38); side[np.hypot(xx - 3.8, yy - cy + .8) < 1.1] = (1.0, .92, .68)
save("side", side)
