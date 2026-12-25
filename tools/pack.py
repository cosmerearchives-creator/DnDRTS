"""Trims the rendered sheets and packs them into art/atlas0.png and up, plus scripts/art.gd and the ground pictures.
blender -b -P tools/pack.py   (from the project folder; Blender is only used for its numpy and image library)"""
import glob, json, os
import numpy as np, OpenImageIO as oiio
SRC = "build/render/out"; K = 2.5; W = 4096
def load(p): return oiio.ImageBuf(p).get_pixels(oiio.UINT8)
def save(p, a):
    o = oiio.ImageOutput.create(p); s = oiio.ImageSpec(a.shape[1], a.shape[0], a.shape[2], oiio.UINT8); s.attribute("oiio:UnassociatedAlpha", 1); s.attribute("png:compressionLevel", 9)
    o.open(p, s); o.write_image(a); o.close()
def load_raw(p):
    c = oiio.ImageSpec(); c.attribute("oiio:UnassociatedAlpha", 1); i = oiio.ImageInput.open(p, c); a = i.read_image(oiio.UINT8); i.close(); return a
def tint(a, c): a[..., :3] = np.clip(a[..., :3] * np.array(c), 0, 255).astype(np.uint8); return a
# Dusk: snow must not outshine the units standing on it.
TINT = {"forest": (.80, .82, .88), "dead": (.92, .95, 1.0), "snow": (.62, .67, .77), "dirt": (.62, .68, .76)}
# Units are kept smaller than buildings, so the sheet stays within the 4096 that every phone can load.
KEEP = {"ogre": .66, "wagon": .76, "orc": .76, "troll": .66, "giant": .54, "dragon": .43, "hound": .76, "bear": .66, "mammoth": .54, "griffin": .5, "aurochs": .62, "hellhound": .72, "wyvern": .5, "colossus": .56, "fiend": .64, "avatar": .52, "raven": .86, "leira": .86, "witch": .74, "skirmisher": .86, "bombardier": .86, "kobold": .82, "terazora": .84, "kicks": .84, "gobhound": .76, "gobbat": .66,
    "rhino": .66, "mechanist": .7, "spider": .6, "cannon": .68, "marauder": .52, "skyeye": .74, "falcon": .6, "scarab": .64, "skylance": .9,
    "serpent": .66, "eel": .66, "turtle": .6, "sub": .6}
EMBER = ("ember", "brandguard", "soulblade", "cultist", "demonlock", "prophet", "hellhound", "imp", "wyvern", "colossus", "fiend", "powers", "ashwings", "avatar", "raven", "witch", "leira", "eel"); BLACK = set()
HORDE = ("horde", "skirmisher", "bombardier", "kobold", "terazora", "kicks", "gobhound", "gobbat", "turtle"); GREEN = set()
RUNE = ("rune", "rifleman", "longeye", "tinker", "scribe", "artificer", "scarab", "skylance", "skyeye", "falcon", "rhino", "mechanist", "spider", "cannon", "marauder", "sub"); BRASS = set(); orders = {}
bare = lambda s: s[:-1] if s[-1] in "123" else s   # rhino2 is a rhino
LIFT = {"terazora": 1.38, "kicks": 1.38, "bombardier": 1.42, "skirmisher": 1.12}   # dark clothes have to stand out from dark ground
TAMED = ("hound", "bear", "mammoth", "griffin", "aurochs", "serpent")
BEASTS = ("skeleton", "shaman", "troll", "giant", "lich", "dragon")
def shrink(a, f):
    h, w = a.shape[:2]; nh, nw = max(1, round(h * f)), max(1, round(w * f)); p = a.astype(np.float32) / 255; p[..., :3] *= p[..., 3:]
    b = oiio.ImageBufAlgo.resize(oiio.ImageBuf(p), filtername="lanczos3", roi=oiio.ROI(0, nw, 0, nh, 0, 1, 0, 4)).get_pixels(oiio.FLOAT); b = np.clip(b, 0, 1)
    b[..., :3] = np.where(b[..., 3:] > 0, b[..., :3] / np.maximum(b[..., 3:], 1e-4), 0); return (np.clip(b, 0, 1) * 255 + .5).astype(np.uint8), nw / w, nh / h
sprites, marks, lights = {}, {}, {}
def read(f):
    """Cuts one sheet into its pictures. Several run at once, so what they find is put together afterwards, in order."""
    sprites, marks, lights = {}, {}, {}
    look, sheet = os.path.basename(f)[:-5].split("_"); d = json.load(open(f))
    if sheet == "ground": return sprites, marks, lights
    if not os.path.exists(f[:-5] + ".png"): print("no picture yet:", f); return sprites, marks, lights
    img = load_raw(f[:-5] + ".png")
    if look == "snow": img = tint(img, (.74, .79, .88))
    if sheet == "ogre": img = tint(img, (.74, .72, .70))
    if sheet == "commoner": img = tint(img, (.86, .86, .90))
    if sheet in ("dragon", "troll", "giant"): c = img[..., :3]; img[..., :3] = np.clip((c * .78 + c.mean(-1, keepdims=True) * .22) * (.68 if sheet == "dragon" else .84), 0, 255)
    if sheet in TAMED or sheet == "crown": c = img[..., :3]; img[..., :3] = np.clip((c * .8 + c.mean(-1, keepdims=True) * .2) * .86, 0, 255)
    if sheet in LIFT: img[..., :3] = np.clip(img[..., :3] * LIFT[sheet], 0, 255)
    if sheet in ("goblin", "orc"): c = img[..., :3]; img[..., :3] = np.clip((c * .68 + c.mean(-1, keepdims=True) * .32) * .86, 0, 255)
    # Drop the faintest haze of shadow, which would only make every sprite bigger.
    dark = img[..., :3].max(-1) < 12; img[..., 3] = np.where(dark, np.clip((img[..., 3].astype(int) - 62) * 1.45, 0, 255), img[..., 3])
    marks.update(d["marks"])
    if "order" in d: orders[sheet] = d["order"]   # which picture stands for each of the 11 frames
    for name, x, y, w, h, ax, ay in d["sprites"]:
        full = {"nature": name if name.startswith("gold") else look + "_" + name, "buildings": name + ("_snow" if look == "snow" else ""), "crown": name + ("_snow" if look == "snow" else ""), "ember": name + ("_snow" if look == "snow" else ""), "powers": name + ("_snow" if look == "snow" else ""), "horde": name + ("_snow" if look == "snow" else ""), "gloom": name + ("_snow" if look == "snow" else ""), "beacons": name + ("_snow" if look == "snow" else ""), "rune": name + ("_snow" if look == "snow" else ""), "yards": name + ("_snow" if look == "snow" else "")}.get(sheet, name)
        a = img[round(y * K):round((y + h) * K), round(x * K):round((x + w) * K)].copy(); a[a[..., 3] < 5] = 0
        r, c = np.nonzero(a[..., 3].max(1))[0], np.nonzero(a[..., 3].max(0))[0]; r0, r1, c0, c1 = r[0], r[-1] + 1, c[0], c[-1] + 1
        if r0 == 0 or c0 == 0 or r1 == a.shape[0] or c1 == a.shape[1]: print("touches the edge of its box:", full, r0, a.shape[0] - r1, c0, a.shape[1] - c1)
        a, ox, oy, k = a[r0:r1, c0:c1], (ax - x) * K - c0, (ay - y) * K - r0, 1 / K
        if "/" in name: f = KEEP.get(bare(sheet), .78); a, fx, fy = shrink(a, f); ox, oy, k = ox * fx, oy * fy, k / f
        sprites[full] = (a, ox, oy, k)
        if sheet in EMBER: BLACK.add(full)
        if sheet in HORDE: GREEN.add(full)
        if bare(sheet) in RUNE: BRASS.add(full)
        if name in d["lights"] and look == "forest": lights[name] = d["lights"][name]
    return sprites, marks, lights
from concurrent.futures import ThreadPoolExecutor
with ThreadPoolExecutor(8) as pool:
    for a, b, c in pool.map(read, sorted(glob.glob(SRC + "/*.json"))): sprites.update(a); marks.update(b); lights.update(c)
g = np.linspace(-1, 1, 256); gx, gy = np.meshgrid(g, g); v = np.clip(1 - np.hypot(gx, gy), 0, 1); glow = np.full((256, 256, 4), 255, np.uint8); glow[..., 3] = (v * v * (3 - 2 * v) * 255).astype(np.uint8)
sprites["glow"] = (glow, 128, 128, 1)
# No phone is sure to load a picture over 4096, so the classes get a sheet of their own.
COMMON = ("commoner", "goblin", "orc", "ogre", "wagon"); at = {}; sheets = []
def pack(names):
    """Tallest first, each in the lowest gap it fits. Returns the names that did not fit."""
    top, rest, mine = np.zeros(W // 4, int), [], []
    for n in sorted(names, key=lambda n: -sprites[n][0].shape[0]):
        h, w = sprites[n][0].shape[:2]; c = -(-(w + 4) // 4); y = np.lib.stride_tricks.sliding_window_view(top, c).max(1); i = int(y.argmin())
        if y[i] + h + 4 > W: rest.append(n); continue
        at[n] = (i * 4 + 2, int(y[i]) + 2, len(sheets)); top[i:i + c] = y[i] + h + 4; mine.append(n)
    H = -(-int(top.max()) // 4) * 4; sheet = np.zeros((H, W, 4), np.uint8)
    for n in mine: x, y, _ = at[n]; a = sprites[n][0]; sheet[y:y + a.shape[0], x:x + a.shape[1]] = a
    sheets.append(sheet); return rest
kind = lambda n: 6 if n in BRASS else 5 if n in GREEN else 3 if n in BLACK else 0 if "/" not in n or n.split("/")[0] in COMMON else 2 if n.split("/")[0] in BEASTS else 4 if n.split("/")[0] in TAMED else 1
groups = [[n for n in sprites if kind(n) == i] for i in range(7)]; everyone = 0
for i, g in enumerate(groups):   # never two groups in one: a match only loads the sheets of those who play
    while g: g = pack(g)
    if i == 2: everyone = len(sheets)
os.makedirs("art", exist_ok=True)
with ThreadPoolExecutor(6) as pool: list(pool.map(lambda x: save("art/atlas%d.png" % x[0], x[1]), enumerate(sheets)))
for k in ("forest", "dead", "snow", "dirt"): save("art/ground_%s.png" % k, tint(load_raw("%s/%s_ground.png" % (SRC, k))[..., :3].copy(), TINT[k]))
# Small pictures for the buttons, so that a menu does not need the big sheets.
FETCH = ("wagon", "aurochs", "fiend", "witch", "scarab"); PET = ("hound", "bear", "griffin", "mammoth", "hellhound", "imp", "wyvern", "colossus", "avatar", "gobhound", "gobbat", "serpent", "eel", "turtle")
faces, spots, x, y, row = {}, {}, 2, 2, 0
for n in sprites:
    if "/" not in n: (faces.update({n: n}) if not n.endswith("_snow") and n in {s.split("_snow")[0] for s in sprites if s.endswith("_snow")} else None); continue
    k, d, f = n.split("/")
    if (int(d), int(f)) == ((0, 4) if k in FETCH else (0, 0) if k in PET or k in orders else (1, 0)): faces[k] = n
small = {k: shrink(sprites[n][0], min(1, 190 / max(sprites[n][0].shape[:2])))[0] for k, n in faces.items()}; face = np.zeros((4096, 2048, 4), np.uint8)
for k in sorted(small, key=lambda k: -small[k].shape[0]):
    a = small[k]; h, w = a.shape[:2]
    if x + w + 2 > 2048: x, y, row = 2, y + row + 4, 0
    face[y:y + h, x:x + w] = a; spots[k] = (x, y, w, h); x += w + 4; row = max(row, h)
save("art/faces.png", face[:-(-(y + row + 2) // 4) * 4])
def entry(n): a, ax, ay, k = sprites[n]; x, y, i = at[n]; return "[Rect2(%d, %d, %d, %d), Vector2(%g, %g), %.4f, %d]" % (x, y, a.shape[1], a.shape[0], ax, ay, k, i)
units = {}
for n in sprites:
    if "/" in n: k, d, f = n.split("/"); units.setdefault(k, {})[(int(d), int(f))] = n
for k, o in orders.items():
    units[k] = {(d, i): units[k][(d, f)] for d in range(8) for i, f in enumerate(o)}; made = {n: p for n, p in marks.items() if n.startswith(k + "/")}
    for d in range(8):
        for i, f in enumerate(o): marks["%s/%d/%d" % (k, d, i)] = made["%s/%d/%d" % (k, d, f)]
out = "extends RefCounted\n## Made by tools/pack.py. Do not edit by hand.\n\nconst FACE_SHEET := preload(\"res://art/faces.png\")\nconst SHEETS := %d   # each takes 64 MB on the graphics chip, so they are loaded when first drawn; see keep()\nconst EVERYONE := EVERYONE_   # the first ones: scenery, classes and monsters, for every match\n\nstatic var _loaded := {}\n\n\nstatic func sheet(i: int) -> Texture2D:\n\tif not _loaded.has(i):\n\t\t_loaded[i] = load(\"res://art/atlas%%d.png\" %% i)\n\treturn _loaded[i]\n\n\n## Loads these sheets now and lets go of the others.\nstatic func keep(which: Array) -> void:\n\tfor i in _loaded.keys():\n\t\tif not i in which:\n\t\t\t_loaded.erase(i)\n\tfor i in which:\n\t\tsheet(i)\n\n\n" % len(sheets) + "# Where the small picture of each building and unit is on FACE_SHEET.\nconst FACES := {\n" + "".join('\t"%s": Rect2(%d, %d, %d, %d),\n' % (k, *spots[k]) for k in sorted(spots)) + "}\n\n# name: [region in the atlas, point that sits on the map position, world pixels per picture pixel, which atlas]\nconst SPRITES := {\n"
out += "".join('\t"%s": %s,\n' % (n, entry(n)) for n in sorted(sprites) if "/" not in n) + "}\n\n# Eight directions, clockwise on screen from map +x, each with every frame in turn.\nconst UNITS := {\n"
for k, fr in sorted(units.items()): out += '\t"%s": [\n' % k + "".join("\t\t%s,\n" % entry(fr[i]) for i in sorted(fr)) + "\t],\n"
out += "}\n\n# Where spells and arrows leave from in each of those frames.\nconst TIPS := {\n" + "".join('\t"%s": [' % k + ", ".join("Vector2(%g, %g)" % tuple(marks["%s/%d/%d" % (k, d, f)]) for d in range(8) for f in range(11)) + "],\n" for k in sorted({n.split("/")[0] for n in marks if "/" in n})) + "}\n\n# Building lights: offset, size, kind, strength.\nconst LIGHTS := {\n"
for k, l in sorted(lights.items()): out += '\t"%s": [%s],\n' % (k, ", ".join('[Vector2(%g, %g), %d, "%s", %g]' % (x, y, 24 + 8 * p ** .5, c, .4 if c == "fire" else .5) for x, y, c, p in l))
open("scripts/art.gd", "w", newline="\n").write(out.replace("EVERYONE_", str(everyone)) + "}\n"); print("PACKED", len(sprites), "sprites", [a.shape[:2] for a in sheets])
