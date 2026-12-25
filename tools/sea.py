"""The water: each realm's naval yard, its sea creature, and the Runeforged's submarine (a model from build/models).
Whatever is under the waterline is cut away, so they sit in the game's water. Everything faces -y."""
import math, random
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
import models as m
from models import *
import rune, machines
from hero import Posed

MAT.update(serpent=material("serpent", "2c6f78", .55, .1, 22, .6, .5, moss=False), belly=material("belly", "b9a97a", .7, 0, 18, .4, .4, moss=False), fin=material("fin", "1d4f6b", .6, 0, 12, .3, .3, moss=False),
    eel=material("eel", "241416", .6, .1, 20, .7, .6, moss=False), magma=glow("magma", "ff5a14", 3.2), shell=material("shell", "3d4a27", .8, 0, 9, 1.0, .8, moss=False), hide=material("hide", "6d7440", .85, 0, 24, .7, .5, moss=False),
    horn=material("horn", "cdbf9b", .6, 0, 16, .3, .3, moss=False), eye=glow("eye", "ffd23a", 4))
for k in ("magma", "eye"): MAT[k].cycles.emission_sampling = 'NONE'

def tube(M, pts, radii, mat, n=14, tone=1.):
    """A body along a line of points, as thick at each as its radius."""
    pts = [Vector(p) for p in pts]; vs = []
    for i, (p, r) in enumerate(zip(pts, radii)):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); side = d.orthogonal().normalized() if abs(d.z) > .98 else d.cross(Vector((0, 0, 1))).normalized(); up = side.cross(d).normalized()
        vs += [p + side * math.cos(a * 2 * math.pi / n) * r + up * math.sin(a * 2 * math.pi / n) * r for a in range(n)]
    faces = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(pts) - 1) for i in range(n)]
    M.add(vs, faces + [tuple(range(n))[::-1], tuple(range(len(vs) - n, len(vs)))], mat, tone)

def wet(M, name):
    """The mesh, cut off at the waterline."""
    me = M.mesh(name); bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, 1), clear_inner=True)
    bm.to_mesh(me); bm.free(); P = Posed(); P.me = me; P.marks = M.marks; P.lights = M.lights; return P

def move(f):
    """For each of the 11 frames: how far through its wave, how far the head is drawn back, how far it strikes, how wide the jaws."""
    if f == 0: return 0., 0., 0., .15
    if f < 7: return (f - 1) / 6 * 2 * math.pi, 0., 0., .15
    return [(0., .6, 0., .3), (0., 1., 0., .8), (0., 0., 1., 1.), (0., 0., .4, .4)][f - 7]

def swimmer(f, mat, spines, lava=False, name="serpent"):
    """Coils that rise out of the water and sink again, a tail, and a neck held high."""
    w, back, hit, jaw = move(f); R.seed(11); M = Model()
    for hump, (y, h, ln) in enumerate(((.12, .30, .34), (.50, .22, .28))):
        lift = h * (1 + .28 * math.sin(w - hump * 2.0)); pts = [(.1 * math.sin(w + y * 4 + t * 2.6), y + (t - .5) * ln, -.08 + math.sin(t * math.pi) * lift) for t in np.linspace(0, 1, 12)]
        tube(M, pts, [.115 - .025 * hump] * 12, mat)
        for i in range(2, 10, 2): p = Vector(pts[i]); cyl(M, p + Vector((0, 0, .07)), p + Vector((0, .06, .2 - .03 * hump)), .045, .002, spines, 6)
        if lava:
            for i in range(1, 11, 2): p = Vector(pts[i]); [ball(M, p + Vector((s * .1, 0, .02)), .028, "magma", n=7) for s in (-1, 1)]
    tail = [(.16 * math.sin(w + 4 + t * 3), .72 + t * .3, .02 + .16 * t ** 3) for t in np.linspace(0, 1, 8)]; tube(M, tail, np.linspace(.07, .012, 8), mat)
    end = Vector(tail[-1]); cyl(M, end, end + Vector((0, .12, .1)), .06, .003, spines, 5); cyl(M, end, end + Vector((0, .14, -.02)), .05, .003, spines, 5)
    sway = .05 * math.sin(w); head = Vector((sway, -.34 - .26 * hit + .16 * back, .72 + .12 * back - .3 * hit))
    neck = [Vector((0, -.05, -.12)), Vector((-sway, -.16, .18)), Vector((sway * .5, -.1 + .1 * back - .06 * hit, .46 + .06 * back - .08 * hit)), head + Vector((0, .1, .03))]
    path = []
    for a, b in zip(neck, neck[1:]): path += [a.lerp(b, t) for t in np.linspace(0, 1, 6)[:-1]]
    path.append(neck[-1]); tube(M, path, np.linspace(.15, .085, len(path)), mat)
    tube(M, [p + Vector((0, -.065, -.02)) for p in path], np.linspace(.095, .05, len(path)), "belly" if not lava else "magma", 8)
    for i in range(3, len(path) - 1, 2): cyl(M, path[i] + Vector((0, .08, .02)), path[i] + Vector((0, .2, .1)), .05, .002, spines, 6)
    ball(M, head, .12, mat, 1, 1.15, .9, n=14)
    tube(M, [head + Vector((0, -.04, .02)), head + Vector((0, -.17, .0)), head + Vector((0, -.29, -.02))], [.095, .07, .035], mat)
    tube(M, [head + Vector((0, -.02, -.06)), head + Vector((0, -.16, -.07 - .11 * jaw)), head + Vector((0, -.25, -.07 - .15 * jaw))], [.065, .045, .02], mat, 10, .8)
    for s in (-1, 1):
        ball(M, head + Vector((s * .09, -.08, .05)), .028, "eye", n=8)
        cyl(M, head + Vector((s * .07, .03, .08)), head + Vector((s * .15, .2, .2)), .032, .003, "horn" if not lava else "magma", 7)
        cyl(M, head + Vector((s * .09, .0, -.01)), head + Vector((s * .24, .12, .04)), .055, .002, spines, 4)
        for i in range(3): cyl(M, head + Vector((s * .04, -.14 - .05 * i, -.015)), head + Vector((s * .04, -.145 - .05 * i, -.075)), .012, .001, "horn", 5)
    M.marks = {"tip": head + Vector((0, -.3, -.05))}
    return wet(M, "%s%d" % (name, f))
def serpent(f): return swimmer(f, "serpent", "fin")
def eel(f): return swimmer(f, "eel", "eel", True, "eel")

def turtle(f):
    """A rock of a shell with a beak in front of it. It paddles, and bites by shooting its neck out."""
    w, back, hit, jaw = move(f); R.seed(12); M = Model()
    dip = .025 * math.sin(2 * w)
    lathe(M, [(.5, -.04 + dip), (.47, .08 + dip), (.38, .2 + dip), (.24, .29 + dip), (.02, .33 + dip)], "shell", n=28, c=(0, .08), squash=1.15)
    lathe(M, [(.54, -.06 + dip), (.55, .03 + dip), (.49, .09 + dip)], "horn", n=28, c=(0, .08), squash=1.15)
    for ring, z, k, s in ((0, .33, 1, .1), (.2, .28, 6, .085), (.37, .18, 9, .07)):
        for i in range(k):
            a = i * 2 * math.pi / k + ring * 3; p = Vector((math.cos(a) * ring, .08 + math.sin(a) * ring * 1.15, z + dip)); cyl(M, p - Vector((0, 0, .04)), p + Vector((math.cos(a) * ring * .12, math.sin(a) * ring * .12, .09)), s * .75, .006, "shell", 6, R.uniform(.8, 1.3))
    head = Vector((0, -.62 - .3 * hit + .14 * back, .2 + .08 * back + dip))
    tube(M, [(0, -.3, .02), (0, -.48 + .08 * back, .12 + dip), head + Vector((0, .1, 0))], [.15, .11, .1], "hide")
    ball(M, head, .14, "hide", 1, 1.15, .85, n=14)
    cyl(M, head + Vector((0, -.1, .02)), head + Vector((0, -.27, -.04)), .085, .004, "horn", 8); cyl(M, head + Vector((0, -.08, -.06)), head + Vector((0, -.22, -.08 - .12 * jaw)), .06, .004, "horn", 8)
    for s in (-1, 1):
        ball(M, head + Vector((s * .11, -.07, .06)), .028, "eye", n=8)
        for front, y0 in ((1, -.22), (0, .42)):
            sw = math.sin(w + (0 if (s > 0) == bool(front) else math.pi)) * .13
            tube(M, [(s * .36, y0, .05), (s * .55, y0 - .05 - sw, .06 + max(0, sw) * .5), (s * .68, y0 + .02 - sw * 1.6, -.03 + max(0, sw))], [.085, .08, .02], "hide", 10)
    for i in range(3): cyl(M, (0, .62 + i * .09, .03 - .015 * i), (0, .7 + i * .09, .09 - .02 * i), .05 - .012 * i, .002, "horn", 6)
    M.marks = {"tip": head + Vector((0, -.28, 0))}
    return wet(M, "turtle%d" % f)

# ---------- the submarine ----------
def subframes(mark):
    """The model as it came, riding with its deck and tower out of the water. It rocks as it goes, and rears a little to fire."""
    new, rig, body = machines.bring("sub.glb", 90000); me = machines.shot(body)
    for s in body.material_slots: machines.dress(s.material, mark, 1.3)
    co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3); lo, hi = co.min(0), co.max(0); long_x = (hi - lo)[0] > (hi - lo)[1]
    if long_x: me.transform(Matrix.Rotation(SUB_YAW, 4, 'Z'))
    co2 = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co2); co2 = co2.reshape(-1, 3); lo, hi = co2.min(0), co2.max(0)
    k = 2.3 / (hi[1] - lo[1]) * machines.GROWS[mark]; mid = (lo + hi) / 2
    out = []
    for f in range(11):
        w, back, hit, jaw = move(f); c = me.copy()
        c.transform(Matrix.Translation((0, .07 * back - .05 * hit, -.015 * math.sin(w))) @ Matrix.Rotation(.04 * math.sin(w) - .09 * back + .03 * hit, 4, 'X') @ Matrix.Scale(k, 4) @ Matrix.Translation((-mid[0], -mid[1], -(lo[2] + (hi[2] - lo[2]) * SUB_DRAFT))))
        bm = bmesh.new(); bm.from_mesh(c); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, 1), clear_inner=True); bm.to_mesh(c); bm.free()
        P = Posed(); P.me = c; P.marks = {"tip": Vector((0, -.8, .12))}; out.append(P)
    for o in new: bpy.data.objects.remove(o)
    return out
SUB_YAW, SUB_DRAFT = math.pi / 2, .42

# ---------- the yards: 2 by 2 cells on the shore ----------
def planks(M, x0, x1, y0, y1, z, mat="wood"):
    y = y0
    while y < y1 - .02: box(M, ((x0 + x1) / 2, y + .065, z), (x1 - x0 + R.uniform(-.06, .06), .12, .045), mat, None, .006); y += .135
    for x in (x0 + .07, x1 - .07):
        for y in (y0 + .1, (y0 + y1) / 2, y1 - .1): cyl(M, (x, y, 0), (x, y, z + .16), .05, .045, "wood", 8)
def hull(M, c, ln, wide, mat="wood", trim="iron"):
    """A boat on the slip, seen with its ribs."""
    c = Vector(c)
    for i in range(9):
        t = i / 8 * 2 - 1; r = wide * (1 - abs(t) ** 2.2) + .03; x = c.x + t * ln / 2
        for s in (-1, 1): tube(M, [(x, c.y, c.z), (x, c.y + s * r * .75, c.z + .06), (x, c.y + s * r, c.z + .2 + .08 * t * t)], [.025, .024, .02], mat, 6)
    tube(M, [(c.x - ln / 2 - .05, c.y, c.z + .3), (c.x - ln / 2 + .1, c.y, c.z), (c.x + ln / 2 - .1, c.y, c.z), (c.x + ln / 2 + .08, c.y, c.z + .34)], [.035] * 4, trim, 8)
def mooring(M, x, y): cyl(M, (x, y, 0), (x, y, .24), .07, .06, "wood", 9); cyl(M, (x, y, .2), (x, y, .25), .09, .09, "iron", 9)

def crownyard():
    M = Model(); R.seed(31); planks(M, -.95, .95, -.95, -.1, .12)
    box(M, (-.35, .5, .42), (1.0, .7, .84), "mortar", None, .01); wall(M, (-.85, .15), (.15, .15), 0, .84); wall(M, (.15, .15), (.15, .85), 0, .84); door(M, (-.35, .1, 0), 0, .4, .6); gable(M, -.85, .15, .15, .85, .84, .5, .12, "blue")
    rtower(M, (.55, .5), .27, 0, 1.35, .12); cone(M, (.55, .5), .36, 1.45, .5, "blue"); banner(M, (.55, .2, 1.2), 0, .22, .5)
    hull(M, (0, -.52, .2), 1.3, .27); cyl(M, (-.8, -.2, .12), (-.8, -.2, 1.15), .035, .025, "wood", 7); cyl(M, (-.8, -.2, 1.1), (-.35, -.5, .75), .022, .02, "wood", 6); mooring(M, .82, -.82); torch(M, (.88, -.12, .12)); return M
def emberyard():
    M = Model(); R.seed(32); planks(M, -.95, .95, -.95, -.05, .12, "stone")
    lathe(M, [(.55, 0), (.46, .5), (.3, .9), (.34, 1.05)], "stone", n=10, c=(-.25, .45), squash=1); [cyl(M, (-.25 + math.cos(a) * .36, .45 + math.sin(a) * .36, .9), (-.25 + math.cos(a) * .56, .45 + math.sin(a) * .56, 1.5), .06, .004, "stone", 6) for a in (0, 1.6, 3.2, 4.8)]
    ball(M, (-.25, .45, 1.12), .2, "magma", n=12); M.lights.append(((-.25, .45, 1.25), "fire", 14)); door(M, (-.25, -.1, 0), 0, .34, .52)
    for i in range(4):
        x = .2 + i * .22; tube(M, [(x, .5, 0), (x, .28, .55 - .06 * i), (x, -.05, .5 - .06 * i), (x, -.25, .12)], [.05, .04, .03, .006], "horn", 8)
    hull(M, (0, -.55, .2), 1.25, .26, "iron", "horn"); [torch(M, (x, -.9, .12)) for x in (-.88, .88)]; return M
def hordeyard():
    M = Model(); R.seed(33); planks(M, -.95, .95, -.95, .1, .09)
    for i in range(11): a = -.9 + i * .1; cyl(M, (a, .2 + R.uniform(-.03, .03), 0), (a, .24, R.uniform(.55, .78)), .05, .012, "wood", 7)
    box(M, (.45, .55, .3), (.7, .6, .6), "wood", None, .02); gable(M, .1, .8, .25, .85, .6, .42, .1, "roof"); door(M, (.45, .22, 0), 0, .26, .42)
    for i in range(5): cyl(M, (-.75, -.72 + i * .13, .18), (.0, -.72 + i * .13, .18), .065, .065, "wood", 9)
    for y in (-.66, -.3): box(M, (-.38, y, .25), (.85, .05, .03), "iron", None, .004)
    cyl(M, (-.4, -.48, .2), (-.4, -.48, .95), .035, .025, "wood", 7); banner(M, (-.4, -.5, .93), 0, .34, .5, "red" if "red" in MAT else "blue")
    for x, y in ((.55, -.4), (.72, -.2), (.6, -.68)): cyl(M, (x, y, .11), (x, y, .34), .1, .09, "wood", 10); cyl(M, (x, y, .18), (x, y, .22), .107, .107, "iron", 10)
    ball(M, (-.1, .2, .82), .09, "horn", n=10); [cyl(M, (-.1 + s * .05, .2, .86), (-.1 + s * .24, .14, 1.02), .03, .002, "horn", 6) for s in (-1, 1)]; torch(M, (.85, -.85, .09)); return M
def runeyard():
    M = Model(); R.seed(34)
    for x in (-.82, .82): box(M, (x, -.2, .16), (.3, 1.45, .32), "brick", None, .01); box(M, (x, -.2, .34), (.34, 1.5, .05), "brassy", None, .006)
    N = Model(); rune.frame(N, .7, .28, 0, .72); rune.roofed(N, .7, .28, .72, .34); rune.pane(N, (-.3, -.31, .45), 0, .18, .24); rune.pane(N, (.3, -.31, .45), 0, .18, .24); N.v = [(x, y + .62, z) for x, y, z in N.v]; rune.join_(M, N)
    for x in (-.62, .62): cyl(M, (x, -.35, .3), (x, -.35, 1.25), .045, .04, "gunmetal", 8)
    box(M, (0, -.35, 1.27), (1.45, .11, .1), "brassy", None, .006); rune.gear(M, (-.62, -.42, 1.27), .14, (0, -1, 0), .05); rune.gear(M, (.62, -.42, 1.27), .14, (0, -1, 0), .05)
    cyl(M, (.1, -.35, 1.22), (.1, -.35, .72), .012, .012, "iron", 6); ball(M, (.1, -.35, .68), .07, "rune", n=10); M.lights.append(((.1, -.45, .7), "mana", 8))
    rune.drum(M, (-.55, .5, .95), (-.05, .5, .95), .16); rune.stack(M, (.5, .7, .9), .55, .08); rune.lampost(M, .86, -.88, .7, 4); rune.lampost(M, -.86, -.88, .7, 4); return M

BUILDINGS = [(n, f, 1) for n, f in (("crownyard", crownyard), ("emberyard", emberyard), ("hordeyard", hordeyard), ("runeyard", runeyard))]
for f in (serpent, eel, turtle): setattr(m, f.__name__, f)
for mark in (1, 2, 3):
    def one(f, mark=mark, kept=[None, [], [], []]):
        if not kept[mark]: kept[mark].extend(subframes(mark))
        return kept[mark][f]
    setattr(m, "sub%d" % mark, one)
