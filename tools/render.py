"""Renders one sheet of sprites. blender -b -P tools/render.py -- <look> <sheet> <output folder> [samples]
Every model stands in its own box on one big plain, so one picture holds them all."""
import sys, os, json, math, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
import models as m, crown, ember, powers, horde, hero, lights, beacons, rune, machines, sea
import numpy as np
from mathutils import Vector, Matrix, Euler
look, sheet, out = sys.argv[sys.argv.index("--") + 1:][:3]
spp = int((sys.argv[sys.argv.index("--") + 1:] + ["64"])[3])
sc = bpy.context.scene
CELL = 32 * math.sqrt(2)      # world pixels per map cell
K = 2.0 if sheet == "ground" else 2.5   # picture pixels per world pixel
lit = bpy.data.collections.new("lit")  # torches light the models but not the ground: the game adds that glow

def ground_at(sx, sy):
    """Where on the plain a picture position (world pixels, y down) lies."""
    r, u = sx / CELL, -sy / (CELL / 2); return Vector(((r - u) / math.sqrt(2), (r + u) / math.sqrt(2), 0))
def project(p):
    return [round((p[0] + p[1]) * 32, 1), round((p[0] - p[1]) * 16 - p[2] * CELL * math.cos(math.radians(30)), 1)]

info = {"scale": K, "sprites": [], "marks": {}, "lights": {}}
W = H = 0
def lay(items, cols, w, h, ax, ay):
    """items: (name, model or mesh, rotation, scale, bevel, smooth)"""
    global W, H
    y0 = H
    for i, (name, mod, rot, scale, bevel, smooth) in enumerate(items):
        x, y = (i % cols) * w, y0 + i // cols * h
        at = ground_at(x + ax, y + ay)
        me = mod
        if isinstance(mod, m.Model):
            if not hasattr(mod, "me"): mod.me = mod.mesh(name)
            me = mod.me
        o = m.place(me, at, rot, scale, bevel, smooth); lit.objects.link(o)
        spin = Matrix.Rotation(rot, 3, 'Z')
        if isinstance(mod, m.Model):
            L = list(mod.lights) + [(p, m.TIP_LIGHT[sheet], .9) for p in mod.marks.values() if sheet in m.TIP_LIGHT]
            for p, kind, power in L:
                l = bpy.data.lights.new("p", 'POINT'); l.color = m.rgb({"fire": "ff8a35", "eld": "5dff6a", "mana": "3aa8ff", "frost": "4aa8ff", "leaf": "b8ff3a", "holy": "ffcf6a", "spark": "a8c8ff", "gloom": "9a4cff"}[kind]); l.energy = power; l.shadow_soft_size = .06
                lo = bpy.data.objects.new("p", l); sc.collection.objects.link(lo); q = spin @ (Vector(p) * scale); lo.location = at + q + (spin @ Vector((0, -.05, .03)) if mod.marks else Vector())
                lo.light_linking.receiver_collection = lit
            if mod.lights: info["lights"][name] = [[*project(spin @ (Vector(p) * scale)), kind, power] for p, kind, power in mod.lights]
            for k, p in mod.marks.items(): info["marks"][name] = project(spin @ (Vector(p) * scale))
        info["sprites"].append([name, x, y, w, h, x + ax, y + ay])
    W = max(W, min(cols, len(items)) * w); H = y0 + math.ceil(len(items) / cols) * h

QUICK = os.environ.get("QUICK"); DIRS = (0, 1, 3, 6) if QUICK else range(8)   # QUICK=1 gives a small first look at a sheet
if QUICK: K = 1.6
BIG = {"ogre": 1.75, "orc": 1.22, "goblin": 0.82, "wagon": 1.2, "barbarian": 1.08, "shaman": 1.36, "lich": 1.46, "troll": 1.85, "giant": 2.5, "dragon": 2.1, "hound": 1.2, "bear": 1.35, "mammoth": 1.65, "griffin": 1.6, "aurochs": 1.4,
    "hellhound": 1.3, "imp": .95, "wyvern": 1.55, "colossus": 2.2, "fiend": 1.35, "soulblade": 1.08, "avatar": 3.0, "witch": 1.2, "gobhound": 1.12, "gobbat": 1.1, "scarab": 1.25}
# Pictures of the big ones: width, height, and where their feet are.
ROOM = {"shaman": (200, 170, 85, 118), "lich": (200, 170, 85, 118), "ogre": (210, 180, 90, 125), "troll": (240, 190, 95, 135), "giant": (330, 270, 130, 190), "dragon": (430, 330, 190, 235), "hound": (170, 135, 80, 92), "bear": (220, 180, 105, 122), "mammoth": (330, 260, 150, 180), "griffin": (330, 250, 160, 172), "hellhound": (200, 160, 95, 110), "imp": (180, 160, 85, 118), "wyvern": (340, 270, 165, 190), "colossus": (320, 260, 130, 185), "avatar": (480, 380, 215, 280), "gobhound": (170, 135, 80, 92), "gobbat": (220, 190, 105, 135),
    "skirmisher": (160, 140, 72, 95), "bombardier": (150, 130, 68, 88), "kobold": (180, 150, 85, 100), "terazora": (170, 150, 80, 102), "serpent": (230, 200, 112, 130), "eel": (230, 200, 112, 130), "turtle": (240, 180, 118, 105)}
# The Runeforged's machines: which picture stands for each of the 11 frames (None: see machines.py), how much larger, and the room for one picture.
MACHINES = {"rhino": (None, 1.35, (230, 190, 110, 125)), "mechanist": (None, 1.3, (200, 190, 95, 140)), "spider": (None, 1.5, (270, 240, 130, 165)), "cannon": (None, 1.3, (230, 190, 115, 130)), "marauder": (None, 1.75, (330, 280, 155, 200)),
    "sub": (tuple(range(11)), 1.0, (280, 220, 140, 135)),
    "skyeye": ((0, 1) * 5 + (0,), 1.15, (150, 160, 70, 122)), "falcon": ((0, 0, 1, 1, 2, 3, 3, 4, 4, 4, 1), 1.25, (230, 200, 110, 145))}
def turned(d): return math.pi / 2 - d * math.pi / 4   # d: map direction, 0 = +x, 2 = +y
if sheet == "buildings":
    three = [("hall", m.hall, .95), ("refinery", m.refinery, 1), ("stronghold", m.stronghold, 1)]
    two = [("house", m.house, .98), ("range", m.archery, .97), ("barracks", m.barracks, .97), ("shrine", m.pillar_shrine, .95), ("hut", m.hut, .98), ("tower", m.watch, .8)]
    lay([(n, f(), 0, s, .011, False) for n, f, s in three], 3, 420, 330, 150, 250)
    lay([(n, f(), 0, s, .011, False) for n, f, s in two], 6, 300, 240, 100, 175)
elif sheet == "gloom": lay([("gloom", m.gloom(), 0, .85, .011, False)], 1, 300, 260, 100, 190)
elif sheet in ("crown", "ember", "horde", "rune"):
    B = {"crown": crown, "ember": ember, "horde": horde, "rune": rune}[sheet].BUILDINGS
    lay([(n, f(), 0, s, .011, False) for n, f, s in B["three"]], len(B["three"]), 420, 380, 150, 290)
    lay([(n, f(), 0, s, .011, False) for n, f, s in B["two"]], len(B["two"]), 300, 260, 100, 190)
    lay([(n, f(), 0, s, .011, False) for n, f, s in B["one"]], len(B["one"]), 200, 220, 75, 170)
elif sheet == "yards": lay([(n, f(), 0, s, .011, False) for n, f, s in sea.BUILDINGS], 4, 300, 280, 110, 200)
elif sheet == "powers": lay([(n, f(), 0, s, .011, False) for n, f, s in powers.BUILDINGS["two"]], 2, 340, 280, 115, 205)
elif sheet == "beacons": lay([(n, f(), 0, s, .011, False) for n, f, s in beacons.BUILDINGS], 3, 300, 260, 110, 200)
elif sheet == "lights": lay([(n, f(), 0, .95, .006, False) for n, f in (("torch", lights.torch), ("crystals", lights.crystals))], 2, 240, 200, 80, 140)
elif sheet == "nature":
    tree = m.dead_tree if m.L["trees"] == "dead" else m.pine
    lay([("tree%d" % i, tree(i + (3 if look == "dead" else 0)), i * 1.7, (.92, .8, 1.0, .72)[i], 0, False) for i in range(4)], 4, 260, 200, 90, 160)
    lay([("rock%d" % i, m.boulder(i), i * 2.1, (.62, .52, .56)[i], 0, False) for i in range(3)], 4, 260, 130, 90, 85)
    if look == "forest": lay([("gold%d" % i, crown.hoard((9, 20, 34)[i], i), 0, 1.05, .008, False) for i in range(3)], 4, 260, 100, 90, 60)
elif sheet in ("wagon", "aurochs", "fiend", "witch", "scarab"):
    fr = [getattr(m, sheet)(i % 4, i >= 4) for i in range(8)]
    lay([("%s/%d/%d" % (sheet, d, i), fr[i], turned(d), BIG[sheet], .004 if sheet == "wagon" else 0, sheet != "wagon") for d in DIRS for i in range(8)], 8, *((180, 150, 80, 95) if sheet == "wagon" else (230, 190, 110, 125)))
elif sheet == "kicks":   # the second, third and fourth kick
    lay([("terazora%d/%d/%d" % (2 + i // 4, d, i % 4), m.terazora(11 + i), turned(d), 1.17, 0, True) for d in DIRS for i in range(12)], 12, *ROOM["terazora"])
elif sheet == "ashwings": lay([("ashwings/%d/%d" % (d, i), m.ashwings(i), turned(d), 1.17, 0, True) for d in DIRS for i in range(4)], 4, 180, 140, 80, 100)
elif sheet == "skylance":   # the rocket: climbing, level and coming down, without a shadow of its own
    fr = machines.rocket(); lay([("skylance/%d/%d" % (d, i), fr[i], turned(d), 1.0, 0, True) for d in DIRS for i in range(3)], 3, 130, 130, 65, 85)
    for o in lit.objects: o.visible_shadow = False
elif sheet[:-1] in MACHINES:   # the same machine at one of its three Marks. Only the pictures that differ are made; ORDER says which one stands for each of the 11
    order, s, room = MACHINES[sheet[:-1]]; order = order or machines.MACHINES[sheet[:-1]]["order"]; n = max(order) + 1
    fr = [getattr(m, sheet)(i) for i in range(n)]; info["order"] = order
    lay([("%s/%d/%d" % (sheet, d, i), fr[i], turned(d), s, 0, True) for d in DIRS for i in range(n)], n, *room)
elif sheet != "ground":
    s = BIG[sheet] if sheet in ROOM and sheet in BIG else 1.17 * BIG.get(sheet, 1)
    fr = [getattr(m, sheet)(i) for i in range(m.FRAMES)]
    lay([("%s/%d/%d" % (sheet, d, i), fr[i], turned(d), s, 0, True) for d in DIRS for i in range(m.FRAMES)], m.FRAMES, *ROOM.get(sheet, (140, 120, 60, 82)))

if sheet == "ground":
    # A patch that repeats every P cells, so the picture repeats too.
    P = 12; n = 1100; kind = look; rg = np.random.default_rng(["forest", "dead", "snow", "dirt"].index(kind))
    def fractal(lo, hi, slope):
        f = np.fft.fftfreq(n, 1 / n); fx, fy = np.meshgrid(f, f); k = np.hypot(fx, fy); k[0, 0] = 1
        a = np.where((k >= lo) & (k <= hi), k ** -slope, 0); z = np.fft.ifft2(np.fft.fft2(rg.normal(size=(n, n))) * a).real; return z / z.std()
    broad, mid, fine = fractal(2, 14, 1.2), fractal(8, 90, 1.3), fractal(60, 550, 1.0)
    C = {"forest": ("343c20", "454b27", "4a3a28"), "dead": ("38322c", "4b433a", "26211d"), "snow": ("c4cfdb", "dde4ec", "a9b6c6"), "dirt": ("49392a", "5a4835", "33271c")}[kind]
    c = [np.array(m.rgb(x)) for x in C]
    t = np.clip(.5 + .25 * mid + .1 * broad, 0, 1)[..., None]; col = c[0] * (1 - t) + c[1] * t
    p_ = np.clip((broad * .5 + mid * .6 + fine * .15 - 1.0) * 2, 0, 1)[..., None] * (.8 if kind != "snow" else .5); col = col * (1 - p_) + c[2] * p_
    col = col * np.clip(1 + .16 * fine, .4, 1.7)[..., None]
    amp = {"forest": .035, "dead": .04, "snow": .045, "dirt": .035}[kind]; z = amp * (.8 * mid + .5 * broad) + {"snow": .004}.get(kind, .009) * fine
    g = np.arange(n + 1) * P / n; gx, gy = np.meshgrid(g, g); wrap = lambda a: np.pad(a, ((0, 1), (0, 1)) + ((0, 0),) * (a.ndim - 2), mode="wrap")
    zz, cc = wrap(z), wrap(col); N = n + 1; idx = np.arange(N * N).reshape(N, N)
    me = bpy.data.meshes.new("soil"); me.from_pydata(np.stack([gx.ravel(), gy.ravel(), zz.ravel()], 1), [], np.stack([idx[:-1, :-1].ravel(), idx[:-1, 1:].ravel(), idx[1:, 1:].ravel(), idx[1:, :-1].ravel()], 1))
    at = me.attributes.new("col", 'FLOAT_COLOR', 'POINT'); at.data.foreach_set("color", np.concatenate([cc.reshape(-1, 3), np.ones((N * N, 1))], 1).astype(np.float32).ravel())
    mt = bpy.data.materials.new("soil"); mt.use_nodes = True; nt = mt.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); b.inputs['Roughness'].default_value = .95; a = nt.nodes.new('ShaderNodeAttribute'); a.attribute_name = "col"; nt.links.new(a.outputs['Color'], b.inputs['Base Color'])
    me.materials.append(mt); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); meshes = [me]
    hz = lambda x, y: z[(y / P * n).astype(int) % n, (x / P * n).astype(int) % n]
    count = {"forest": 70000, "dead": 22000, "snow": 5000, "dirt": 2500}[kind]; base = {"forest": "434d21", "dead": "564b32", "snow": "7a6c4c", "dirt": "4d4a2a"}[kind]
    cl = rg.uniform(0, P, (count // 14, 2)); bb = broad[(cl[:, 1] / P * n).astype(int), (cl[:, 0] / P * n).astype(int)]; cl = cl[bb + rg.normal(0, .6, len(cl)) < .8]
    p = np.repeat(cl, 14, 0) + rg.normal(0, .055, (len(cl) * 14, 2)); k = len(p); q = hz(p[:, 0] % P, p[:, 1] % P); an = rg.uniform(0, 6.283, k); h = rg.uniform(.05, .17, k); lean = rg.normal(0, .05, (k, 2)); dx, dy = np.cos(an) * .009, np.sin(an) * .009
    v = np.empty((k * 3, 3)); v[0::3] = np.stack([p[:, 0] - dx, p[:, 1] - dy, q - .02], 1); v[1::3] = np.stack([p[:, 0] + dx, p[:, 1] + dy, q - .02], 1); v[2::3] = np.stack([p[:, 0] + lean[:, 0], p[:, 1] + lean[:, 1], q + h], 1)
    me = bpy.data.meshes.new("grass"); me.from_pydata(v, [], np.arange(k * 3).reshape(-1, 3)); at = me.attributes.new("tone", 'FLOAT', 'POINT'); at.data.foreach_set("value", np.repeat(rg.uniform(.45, 1.5, k), 3).astype(np.float32)); me.materials.append(m.material("grass", base, .9, 0, .01, 0, .2, moss=False)); meshes.append(me)
    M = m.Model()
    for _ in range({"forest": 160, "dead": 520, "snow": 110, "dirt": 1100}[kind]):
        x, y = rg.uniform(0, P, 2); s = rg.uniform(.014, .045) * (1.8 if rg.random() < .06 else 1); m.ball(M, (x, y, float(hz(np.array([x]), np.array([y]))[0]) + s * .15), s, "rock", rg.uniform(.5, 1.1), rg.uniform(.8, 1.3), rg.uniform(.8, 1.3), .65, 6)
    meshes.append(M.mesh("stones"))
    for i in range(-2, 3):
        for j in range(-2, 3):
            for me in meshes: o = bpy.data.objects.new(me.name, me); sc.collection.objects.link(o); o.location = (i * P, j * P, 0)
    W, H = 64 * P, 32 * P
else:
    me = bpy.data.meshes.new("floor"); s = 200; me.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)]); o = bpy.data.objects.new("floor", me); sc.collection.objects.link(o); o.is_shadow_catcher = True
    mt = bpy.data.materials.new("floor"); mt.use_nodes = True; next(x for x in mt.node_tree.nodes if x.type == 'BSDF_PRINCIPLED').inputs['Base Color'].default_value = (.06, .055, .04, 1); me.materials.append(mt)
    sc.render.film_transparent = True

# One light for the whole game, low from the front left, so every sprite and the ground agree.
s = bpy.data.lights.new("sun", 'SUN'); s.energy = 5.6; s.color = m.rgb("ffe2bd"); s.angle = .03; o = bpy.data.objects.new("sun", s); sc.collection.objects.link(o); o.rotation_euler = Euler((math.radians(46), 0, math.radians(-8)))
wd = bpy.data.worlds.new("w"); sc.world = wd; wd.use_nodes = True; bg = next(x for x in wd.node_tree.nodes if x.type == 'BACKGROUND'); bg.inputs[0].default_value = (*m.rgb("9db4d0"), 1); bg.inputs[1].default_value = 1.6
cam = bpy.data.cameras.new("c"); cam.type = 'ORTHO'; cam.sensor_fit = 'HORIZONTAL'; cam.ortho_scale = W / CELL; cam.clip_end = 400; co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
rot = Euler((math.radians(60), 0, math.radians(45))); co.rotation_euler = rot; co.location = ground_at(W / 2, H / 2) + rot.to_matrix() @ Vector((0, 0, 150))
sc.render.engine = 'CYCLES'; pr = bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
for d in pr.devices: d.use = d.type == 'OPTIX'
sc.cycles.device = 'CPU' if os.environ.get("CPU") else 'GPU'; sc.cycles.samples = spp; sc.cycles.use_denoising = True; sc.cycles.denoising_use_gpu = not os.environ.get("CPU"); sc.cycles.max_bounces = 4; sc.cycles.transparent_max_bounces = 4
sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = int(W * K), int(H * K), 100
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'; sc.view_settings.exposure = -.1
sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
os.makedirs(out, exist_ok=True); name = os.path.join(out, look + "_" + sheet); sc.render.filepath = name + ".png"
json.dump(info, open(name + ".json", "w")); t = time.time(); bpy.ops.render.render(write_still=True); print("DONE", name, int(W * K), int(H * K), round(time.time() - t, 1))
