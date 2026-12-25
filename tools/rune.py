"""The Runeforged: buildings of dark brick, brass and blue light, their people, and the machines without a model of their own. Same rules as models.py."""
import models as m
from models import *
from crown import trunk, frames as steps
from ember import swap, flames

SNOW = LOOK == "snow"
MAT.update(brick=material("brick", "4a332c", .92, 0, 9, .8, .6, moss=SNOW), slate=material("slate", "2a3440", .7, 0, 8, .6, .5, moss=SNOW), copper=material("copper", "9a5630", .4, .85, 12, .4, .5, moss=False), brassy=material("brassy", "a87a34", .36, .9, 12, .35, .45, moss=False),
    gunmetal=material("gunmetal", "3a3f47", .42, .85, 12, .5, .5, moss=False), plating=material("plating", "59616b", .45, .8, 9, .5, .6, moss=False), darksteel=material("darksteel", "1b2029", .38, .85, 11, .5, .5, moss=False), coat=material("coat", "1f3a4d", .9, 0, 26, .5, .35, moss=False), coat2=material("coat2", "3c2a4c", .9, 0, 26, .5, .35, moss=False), canvas=material("canvas", "8c7f66", .95, 0, 14, .5, .4, moss=False),
    rune=glow("rune", "1f9cff", 2.8), runedim=glow("runedim", "1f9cff", .9), beam=glow("beam", "d8f0ff", 9), hot=glow("hot", "ff8a2a", 4))
for k_ in ("rune", "runedim", "beam", "hot"): MAT[k_].cycles.emission_sampling = 'NONE'
F, S_, U = Vector((.707, -.707, 0)), Vector((.707, .707, 0)), Vector((0, 0, 1))   # toward the camera, to its right, up
FACE = rz(math.pi / 4)   # turns something that faces -y toward the camera

def gear(M, c, r, d, th=.07, mat="brassy", teeth=12, hub=True, turn=0.):
    """A cog around the direction d."""
    c = Vector(c); d = Vector(d).normalized(); q = d.to_track_quat('Z', 'Y'); at = lambda a, k, o: c + q @ Vector((math.cos(a) * r * k, math.sin(a) * r * k, o))
    n = teeth * 2; ring = lambda k, o: [at(turn + i * 2 * math.pi / n, k, o) for i in range(n)]
    for k0, k1 in ((.72, .9),): vs = ring(k0, -th / 2) + ring(k1, -th / 2) + ring(k1, th / 2) + ring(k0, th / 2); M.add(vs, [(j * n + i, j * n + (i + 1) % n, ((j + 1) % 4) * n + (i + 1) % n, ((j + 1) % 4) * n + i) for j in range(4) for i in range(n)], mat, 1.1)
    for i in range(teeth): a = turn + i * 2 * math.pi / teeth; box(M, at(a, .97, 0), (r * .22, r * 3.1 / teeth, th * .92), mat, q.to_matrix() @ rz(a), .002, 1.15)
    for i in range(5): a = turn + i * 2 * math.pi / 5; cyl(M, at(a, .12, 0), at(a, .76, 0), r * .07, r * .055, mat, 6, .95)
    if hub: cyl(M, c - d * th * .8, c + d * th * .8, r * .2, r * .18, "copper", 10, 1.2)
def drum(M, a, b, r, mat="copper", bands=3, band="brassy", n=22, cap=True):
    """A riveted boiler from a to b."""
    a, b = Vector(a), Vector(b); d = (b - a).normalized(); q = d.to_track_quat('Z', 'Y'); cyl(M, a, b, r, r, mat, n, 1.)
    for i in range(bands):
        p = a.lerp(b, (i + .5) / bands); cyl(M, p - d * .025, p + d * .025, r * 1.05, r * 1.05, band, n, 1.2)
        for k in range(10): ball(M, p + q @ Vector((math.cos(k * .628) * r * 1.06, math.sin(k * .628) * r * 1.06, 0)), .016, "gold", n=6)
    if cap: ball(M, b, r, mat, 1.1, 1, 1, .5, n) if abs(d.z) > .9 else [ball(M, p, r * .99, mat, 1.1, .35 if abs(d.x) > .7 else 1, .35 if abs(d.y) > .7 else 1, 1, 18) for p in (a, b)]
def pipe(M, pts, r=.04, mat="copper"):
    pts = [Vector(p) for p in pts]; [cyl(M, p, q, r, r, mat, 9, 1.1) for p, q in zip(pts, pts[1:])]; [ball(M, p, r * 1.35, "brassy", 1.1, n=9) for p in pts[1:-1]]
def stack(M, p, h, r=.1, smoke=True): p = Vector(p); cyl(M, p, p + U * h, r, r * .8, "gunmetal", 14, 1.1); [cyl(M, p + U * h * k, p + U * (h * k + .04), r * 1.12, r * 1.1, "brassy", 14) for k in (.3, .7)]; cyl(M, p + U * h, p + U * (h + .09), r * 1.25, r * 1.05, "brassy", 14); cyl(M, p + U * (h + .085), p + U * (h + .1), r * .8, r * .8, "dark", 12)
def lampost(M, x, y, h=.8, power=5): cyl(M, (x, y, 0), (x, y, h), .025, .02, "gunmetal", 7); cyl(M, (x, y, 0), (x, y, .07), .06, .04, "brassy", 9); ball(M, (x, y, h + .06), .06, "rune", n=10); cyl(M, (x, y, h + .1), (x, y, h + .16), .07, .01, "brassy", 9); M.lights.append(((x, y, h + .06), "mana", power))
GLYPHS = (((0, -1, 0, 1), (0, 1, .6, .4), (0, .1, .6, -.5)), ((-.5, -1, -.5, 1), (.5, -1, .5, 1), (-.5, .3, .5, -.3)), ((-.55, -.35, .55, -.35), (.55, -.35, 0, .8), (-.55, -.35, 0, .8), (0, -1, 0, -.35)), ((-.5, -1, .5, 0), (.5, 0, -.5, 1)), ((0, -1, 0, 1), (-.5, 0, .5, .5)))
def glyph(M, p, rot, s, k, w=.022, mat="rune"):
    """A glowing letter on a wall that faces -y before it is turned."""
    p = Vector(p)
    for x0, z0, x1, z1 in GLYPHS[k % len(GLYPHS)]: a, b = Vector((x0 * s, 0, z0 * s)), Vector((x1 * s, 0, z1 * s)); d = b - a; box(M, p + rot @ ((a + b) / 2), (w, .02, d.length + w), mat, rot @ Matrix.Rotation(math.atan2(d.x, d.z), 3, 'Y'), tone=1)
def frame(M, a, b, z0, z1, mat="brick", trim="brassy"):
    """A block of rough brick with brass corners and a brass belt."""
    x = lambda k, o: k * (a + o); y = lambda k, o: k * (b + o)
    wall_ = [((-a, -b), (a, -b)), ((a, -b), (a, b)), ((a, b), (-a, b)), ((-a, b), (-a, -b))]; box(M, (0, 0, (z0 + z1) / 2), (2 * a - .06, 2 * b - .06, z1 - z0), "mortar", None, tone=1)
    for (x0, y0), (x1, y1) in wall_:
        d = Vector((x1 - x0, y1 - y0, 0)); n = d.length; r = rz(math.atan2(d.y, d.x)); z = z0; row = 0
        while z < z1 - .02:
            u = -.11 * (row % 2)
            while u < n: k0, k1 = max(u, 0), min(u + .215, n); (box(M, Vector((x0, y0, z + .045)) + d.normalized() * (k0 + k1) / 2, (k1 - k0 - .012, .07, .078), mat, r, .004, R.uniform(.6, 1.4)) if k1 - k0 > .03 else None); u += .22
            z += .09; row += 1
    for sx in (-1, 1):
        for sy in (-1, 1): box(M, (sx * a, sy * b, (z0 + z1) / 2), (.11, .11, z1 - z0), trim, None, .003)
    for z in (z0 + .03, z1): box(M, (0, -b - .01, z), (2 * a + .1, .09, .07), trim, None, .003); box(M, (a + .01, 0, z), (.09, 2 * b + .1, .07), trim, None, .003); box(M, (0, b, z), (2 * a + .1, .09, .07), trim, None, .003); box(M, (-a, 0, z), (.09, 2 * b + .1, .07), trim, None, .003)
def pane(M, p, ang, w=.2, h=.3): window(M, p, ang, w, h); rot = rz(ang); box(M, Vector(p) + rot @ Vector((0, -.08, h / 2 + .05)), (w + .12, .09, .05), "brassy", rot, .003); box(M, Vector(p) + rot @ Vector((0, -.08, -h / 2 - .04)), (w + .12, .1, .05), "brassy", rot, .003)
def gate(M, p, ang, w=.46, h=.66):
    rot = rz(ang); p = Vector(p); f = lambda x, y, z: p + rot @ Vector((x, y, z)); box(M, f(0, 0, h / 2), (w, .08, h), "gunmetal", rot, .004); [box(M, f(x * w * .25, -.05, h / 2), (w * .4, .03, h * .84), "plating", rot, .003) for x in (-1, 1)]; [box(M, f(s * (w / 2 + .05), -.02, h / 2), (.1, .15, h + .06), "brassy", rot, .004) for s in (-1, 1)]; box(M, f(0, -.02, h + .06), (w + .24, .15, .12), "brassy", rot, .004); glyph(M, f(0, -.075, h * .55), rot, .1, 2, .02)
def roofed(M, a, b, z, rise, over=.12): gable(M, -a, a, -b, b, z, rise, over, "slate")
def dome(M, c, r, z, mat="copper", h=.62, ribs=10):
    lathe(M, [(r, z), (r * .98, z + r * h * .3), (r * .8, z + r * h * .68), (r * .45, z + r * h * .93), (.03, z + r * h)], mat, n=36, c=c, squash=1); cyl(M, (*c, z - .04), (*c, z + .04), r * 1.05, r * 1.05, "brassy", 30, 1.2)
    for k in range(ribs): a = k * 2 * math.pi / ribs; P = [Vector((c[0] + math.cos(a) * r * u, c[1] + math.sin(a) * r * u, z + r * h * v)) for u, v in ((1.02, 0), (1.0, .3), (.82, .7), (.46, .95), (.03, 1.02))]; [cyl(M, p, q, .022, .02, "brassy", 5) for p, q in zip(P, P[1:])]

# ---------- buildings ----------
def boilerhouse():
    """Homes around a boiler: warm all winter, and never quiet."""
    M = Model(); N = Model(); frame(N, .5, .38, 0, .62); roofed(N, .5, .38, .62, .4); gate(N, (-.18, -.42, 0), 0, .26, .44); pane(N, (.24, -.41, .36), 0, .17, .22); pane(N, (.53, 0, .36), math.pi / 2, .17, .22); N.v = [(x - .28, y + .36, z) for x, y, z in N.v]; join_(M, N)
    N = Model(); frame(N, .34, .3, 0, .5); roofed(N, .34, .3, .5, .32); pane(N, (0, -.33, .28), 0, .16, .2); gate(N, (.37, 0, 0), math.pi / 2, .22, .38); N.v = [(x - .42, y - .5, z) for x, y, z in N.v]; join_(M, N)
    drum(M, (.46, -.34, .1), (.46, -.34, .86), .28); [box(M, (.46 + math.cos(k * 1.57 + .78) * .24, -.34 + math.sin(k * 1.57 + .78) * .24, .06), (.09, .09, .12), "gunmetal", rz(k), .003) for k in range(4)]; stack(M, (.46, -.34, .95), .62, .075); box(M, Vector((.46, -.34, .32)) + F * .27, (.2, .06, .18), "hot", FACE, tone=1); box(M, Vector((.46, -.34, .32)) + F * .29, (.25, .04, .03), "gunmetal", FACE, .002)
    pipe(M, [(.46, -.1, .6), (.46, .3, .6), (.2, .3, .6)]); pipe(M, [(.24, -.4, .4), (-.05, -.45, .4)], .03); gear(M, Vector((.46, -.34, .7)) + F * .3, .11, F, .04); lampost(M, .82, .3, .6, 4); M.lights.append(((.75, -.62, .3), "fire", 5)); return M
def join_(A, B):
    o = len(A.v); mp = []
    for x in B.mats:
        if x not in A.mats: A.mats.append(x)
        mp.append(A.mats.index(x))
    A.v += B.v; A.t += B.t; A.f += [[o + k for k in f] for f in B.f]; A.m += [mp[i] for i in B.m]; A.lights += B.lights
def gearhouse():
    """The big tenement: three floors, a clock, and lifts that nearly always arrive."""
    M = Model(); frame(M, .66, .6, 0, .72); frame(M, .58, .52, .74, 1.4); roofed(M, .58, .52, 1.42, .48)
    for x in (-.36, .36): pane(M, (x, -.63, .42), 0); pane(M, (x * .85, -.55, 1.08), 0)
    for y in (-.3, .3): pane(M, (.69, y, .42), math.pi / 2); pane(M, (.61, y, 1.08), math.pi / 2)
    gate(M, (0, -.64, 0), 0, .3, .5); c = Vector((.62, 0, 1.62)); cyl(M, c - Vector((.06, 0, 0)), c + Vector((.05, 0, 0)), .19, .19, "brassy", 20); cyl(M, c + Vector((.05, 0, 0)), c + Vector((.06, 0, 0)), .155, .155, "runedim", 20); [box(M, c + Vector((.07, y, z)), (.015, .02, h), "dark", Matrix.Rotation(a, 3, 'X'), tone=1) for y, z, h, a in ((0, .05, .12, 0), (.04, 0, .1, 1.2))]
    gear(M, (0, -.6, 1.62), .2, (0, -1, 0), .05); stack(M, (-.4, .3, 1.5), .55, .08); drum(M, (-.1, .78, .25), (-.1, .78, .9), .17, bands=2); pipe(M, [(.1, .78, .7), (.76, .78, .7), (.76, .4, .7), (.66, .4, .7)], .035); lampost(M, .86, -.72, .7, 5); M.lights.append(((0, -.95, .6), "fire", 5)); return M
def drillhall():
    """Where riflemen learn to hold their breath. A long hall and a target that has seen better days."""
    M = Model(); N = Model(); frame(N, .72, .42, 0, .66); roofed(N, .72, .42, .66, .46); gate(N, (-.2, -.46, 0), 0, .38, .56); pane(N, (.4, -.45, .38), 0); pane(N, (-.56, -.45, .38), 0, .14); pane(N, (.75, 0, .38), math.pi / 2); gear(N, (.78, 0, .86), .15, (1, 0, 0), .05); N.v = [(x - .06, y + .4, z) for x, y, z in N.v]; join_(M, N)
    p = Vector((.62, -.62, 0)); [cyl(M, p + S_ * s * .12, p + U * .75, .022, .018, "wood", 6) for s in (-1, 1)]; cyl(M, p - F * .14, p + U * .75, .022, .018, "wood", 6); [cyl(M, p + U * .5 + F * (.02 + k * .012), p + U * .5 + F * (.032 + k * .012), .25 - k * .075, .25 - k * .075, ("cream", "coat", "red")[k], 22) for k in range(3)]
    for i in range(5): x = -.72 + i * .13; cyl(M, (x, -.5, .02), (x + .02, -.36, .56), .016, .013, "gunmetal", 7); box(M, (x, -.51, .1), (.035, .07, .2), "wood", None, .003)
    box(M, (-.46, -.4, .3), (.72, .04, .05), "brassy", None, .003); box(M, (-.45, -.78, .1), (.34, .22, .2), "wood", None, .006); [box(M, (-.45 + s * .12, -.78, .1), (.04, .24, .22), "brassy", None, .002) for s in (-1, 1)]; banner(M, (.3, -.08, .62), 0, .2, .46, "coat"); lampost(M, .1, -.8, .7, 5); stack(M, (-.5, .5, .9), .5, .07); return M
def foundry():
    """The Rune Foundry melts old gold and pours it into runes. The big wheel turns day and night."""
    M = Model(); N = Model(); frame(N, .85, .6, 0, 1.0); roofed(N, .85, .6, 1.0, .55); gate(N, (.1, -.64, 0), 0, .56, .74); pane(N, (-.55, -.63, .6), 0, .22, .34); pane(N, (.88, -.25, .6), math.pi / 2, .2, .32); pane(N, (.88, .25, .6), math.pi / 2, .2, .32); N.v = [(x - .35, y + .55, z) for x, y, z in N.v]; join_(M, N)
    c = Vector((.92, -.1, 0)); drum(M, c + U * .1, c + U * 1.5, .4, "brick", 4); stack(M, c + U * 1.6, .95, .15); box(M, c + F * .38 + U * .36, (.34, .08, .32), "hot", FACE, tone=1); [box(M, c + F * .42 + S_ * (k * .09) + U * .36, (.025, .04, .36), "gunmetal", FACE, .002) for k in (-1, 0, 1)]
    gear(M, (-1.02, -.18, .72), .52, (0, -1, 0), .11, teeth=16); gear(M, (-.42, -.2, 1.0), .24, (0, -1, 0), .09, "copper", 9, turn=.2); box(M, (-1.02, -.1, .36), (.16, .1, .72), "gunmetal", None, .004)
    q = random.Random(4); b = Vector((.1, -.98, 0)); lathe(M, [(.24, 0), (.36, .12), (.4, .26), (.36, .27)], "gunmetal", n=22, c=(b.x, b.y), squash=1); cyl(M, b + U * .22, b + U * .24, .34, .34, "nugget", 20, 1.4)
    for k in range(46): a = q.random() * 6.3; d = .3 * math.sqrt(q.random()); p = b + Vector((math.cos(a) * d, math.sin(a) * d, .26 + .1 * (1 - d / .3))); v = Vector((q.uniform(-.6, .6), q.uniform(-.6, .6), 1)).normalized(); cyl(M, p, p + v * .02, .045, .045, "nugget" if k % 3 else "leafgold", 8, q.uniform(.7, 1.3))
    for i in range(6): p = Vector((-.75 + (i % 3) * .2, -1.05 + (i // 3) * .02, .05 + (i // 3) * .1)); box(M, p, (.17, .09, .08), "leafgold", rz(.1 * i), .004, 1.1)
    pipe(M, [c + U * 1.2 + S_ * .3, (.95, .6, 1.2), (.5, .9, 1.2)], .06); glyph(M, (.93 + .2, -.1 - .36, 1.0), FACE, .16, 0, .035); lampost(M, -1.3, -.95, .9, 6); lampost(M, 1.28, .85, .9, 6); M.lights += [(tuple(c + F * .7 + U * .4), "fire", 14), ((.1, -1.1, .7), "holy", 7)]; return M
def scriptorium():
    """A round library of runes under a copper dome. The ring above it writes by itself."""
    M = Model(); n = 22
    for i, r in enumerate((.92, .8)): [box(M, (math.cos(k * 2 * math.pi / n) * (r - .1), math.sin(k * 2 * math.pi / n) * (r - .1), .05 + i * .1), (.24, 2 * math.pi * r / n - .012, .1), "stone", rz(k * 2 * math.pi / n), .008) for k in range(n)]; cyl(M, (0, 0, 0), (0, 0, .09 + i * .1), r - .16, r - .16, "slate", 24)
    z = .2
    while z < 1.0: off = R.random(); [box(M, (math.cos((k + off) * .37) * .58, math.sin((k + off) * .37) * .58, z + .045), (.08, .2, .08), "brick", rz((k + off) * .37), .004, R.uniform(.6, 1.4)) for k in range(17)]; z += .09
    cyl(M, (0, 0, .2), (0, 0, 1.0), .56, .56, "mortar", 24); cyl(M, (0, 0, .98), (0, 0, 1.06), .68, .68, "brassy", 30); dome(M, (0, 0), .62, 1.08)
    for k in range(8): a = k * math.pi / 4 + .39; d = Vector((math.cos(a), math.sin(a), 0)); cyl(M, d * .72 + U * .2, d * .72 + U * .98, .045, .04, "copper", 10); r = rz(a + math.pi / 2); glyph(M, d * .635 + rz(.39) @ d * 0 + U * .62, r, .15, k, .03)
    gate(M, F * .62 + U * .2, math.pi / 4, .3, .52); c = U * 1.86
    for r, tilt in ((.42, .5), (.3, -.7)):
        q = Matrix.Rotation(tilt, 3, 'X') @ Matrix.Rotation(.4, 3, 'Y'); P = [c + q @ Vector((math.cos(k * math.pi / 16) * r, math.sin(k * math.pi / 16) * r, 0)) for k in range(32)]; [cyl(M, P[k], P[(k + 1) % 32], .02, .02, "brassy" if r > .4 else "copper", 6) for k in range(32)]
    ball(M, c, .12, "rune", n=14); cyl(M, U * 1.45, c - U * .1, .035, .015, "brassy", 8); lampost(M, .86, -.42, .6, 5); M.lights += [(tuple(c), "mana", 18), (tuple(F * .95 + U * .5), "mana", 6)]; return M
def works():
    """The Machine Works: a crane, a half finished walker and a floor full of parts."""
    M = Model(); N = Model(); frame(N, .56, .46, 0, .82); gate(N, (0, -.5, 0), 0, .62, .66); pane(N, (.59, 0, .5), math.pi / 2); N.v = [(x - .32, y + .42, z) for x, y, z in N.v]; join_(M, N)
    for k in range(9): a, b = k * math.pi / 9, (k + 1) * math.pi / 9; y = lambda t: .42 - math.cos(t) * .5; h = lambda t: .82 + math.sin(t) * .34; M.add([(-.94, y(a), h(a)), (.3, y(a), h(a)), (.3, y(b), h(b)), (-.94, y(b), h(b))], [(0, 1, 2, 3), (3, 2, 1, 0)], "plating" if k % 2 else "slate", R.uniform(.9, 1.2)); [cyl(M, (x, y(a), h(a)), (x, y(b), h(b)), .035, .035, "brassy", 6) for x in (-.94, -.32, .3)]
    p = Vector((.62, .52, 0)); [cyl(M, p + Vector((x, y, 0)), p + Vector((x * .5, y * .5, 1.55)), .03, .025, "gunmetal", 6) for x in (-.13, .13) for y in (-.13, .13)]; [timber_(M, p + Vector((-.12, -.12, z)), p + Vector((.12, -.12, z + .22))) for z in (.1, .45, .8, 1.12)]; e = p + Vector((-.05, -1.15, 1.72)); cyl(M, p + Vector((.0, .35, 1.5)), e, .04, .03, "gunmetal", 7); cyl(M, p + U * 1.55, p + U * 1.95, .03, .02, "gunmetal", 6); [cyl(M, p + U * 1.95, w, .008, .008, "leather", 4) for w in (e, p + Vector((0, .35, 1.5)))]; box(M, p + Vector((0, .36, 1.42)), (.2, .16, .2), "brick", None, .004)
    w = Vector((e.x, e.y, 0)); cyl(M, e, w + U * .92, .01, .01, "dark", 4); ball(M, w + U * .72, .2, "brassy", 1, 1, 1, .9, 16); cyl(M, w + U * .7, w + U * .78, .205, .205, "copper", 18); ball(M, w + U * .72 + F * .17, .055, "rune", n=9)
    for s in (-1, 1): a = w + S_ * s * .16 + U * .6; k = a + S_ * s * .1 + F * .06 - U * .24; f = w + S_ * s * .22 + U * .05; cyl(M, a, k, .04, .03, "gunmetal", 7); ball(M, k, .045, "brassy", n=8); cyl(M, k, f, .035, .05, "gunmetal", 7)
    gear(M, (-.52, -.5, .17), .17, (.1, -.6, .8), .05); gear(M, (-.2, -.72, .05), .14, U, .05, "copper", 9); gear(M, (-.82, -.7, .05), .18, U, .06); [cyl(M, (-.1 + i * .06, -.6, .04), (.1 + i * .06, -.35, .04), .03, .03, "copper", 8) for i in range(3)]; stack(M, (-.72, .7, .9), .8, .09); lampost(M, .92, -.1, .7, 6); M.lights.append(((-.3, -.45, .5), "fire", 7)); return M
def timber_(M, a, b): cyl(M, a, b, .014, .014, "gunmetal", 5)
def workshop():
    """Lenses, sights and finer springs: here every weapon gets a little better."""
    M = Model(); N = Model(); frame(N, .5, .44, 0, .72); roofed(N, .5, .44, .72, .42); gate(N, (-.12, -.48, 0), 0, .28, .48); pane(N, (.28, -.47, .42), 0, .2, .26); pane(N, (.53, .0, .42), math.pi / 2, .3, .26); N.v = [(x - .3, y + .34, z) for x, y, z in N.v]; join_(M, N)
    c = Vector((.5, -.42, 0)); cyl(M, c, c + U * .1, .32, .3, "gunmetal", 20); [cyl(M, c + Vector((math.cos(k * 2.09) * .24, math.sin(k * 2.09) * .24, .08)), c + U * .62, .03, .025, "brassy", 7) for k in range(3)]; ln = c + U * .86; d = (F * .75 + U * .55).normalized(); cyl(M, ln - d * .05, ln + d * .05, .3, .3, "brassy", 26, 1.1); cyl(M, ln - d * .055, ln + d * .06, .25, .25, "runedim", 26, 1); gear(M, ln - d * .1, .22, d, .05, "copper")
    for k in range(4): cyl(M, c + F * .42 + S_ * (.18 - k * .12) + U * .02, c + F * .42 + S_ * (.18 - k * .12) + U * (.12 + .05 * k), .04, .04, "copper" if k % 2 else "brassy", 9)
    stack(M, (-.6, .5, .95), .6, .08); pipe(M, [(.24, .5, .5), (.62, .5, .5), (.62, .1, .5), (.55, -.2, .3)], .035); box(M, (-.55, -.5, .16), (.5, .26, .05), "wood", None, .005); [cyl(M, (x, y, 0), (x, y, .15), .022, .022, "wood", 5) for x in (-.75, -.35) for y in (-.6, -.4)]; gear(M, (-.62, -.5, .22), .09, U, .03); box(M, (-.42, -.5, .22), (.14, .04, .07), "gunmetal", rz(.4), .003); lampost(M, .86, .3, .65, 4); M.lights += [(tuple(ln + d * .25), "mana", 10)]; return M
def skydock():
    """A mast with landing rings. The first thing the Runeforged build wherever they go is a way up."""
    M = Model(); cyl(M, (0, 0, 0), (0, 0, .14), .72, .68, "brick", 28); cyl(M, (0, 0, .14), (0, 0, .2), .7, .7, "brassy", 28); [cyl(M, (math.cos(a) * .52, math.sin(a) * .52, .15), (math.cos(a) * .17, math.sin(a) * .17, 1.95), .045, .032, "gunmetal", 8) for a in [k * math.pi / 2 + .785 for k in range(4)]]
    for z in (.45, .85, 1.25, 1.62): r = .52 - .35 * (z - .15) / 1.8; P = [Vector((math.cos(k * math.pi / 2 + .785) * r, math.sin(k * math.pi / 2 + .785) * r, z)) for k in range(4)]; Q = [p * 1 + U * .34 - Vector((p.x, p.y, 0)) * .13 for p in P]; [cyl(M, P[k], P[(k + 1) % 4], .02, .02, "gunmetal", 5) for k in range(4)]; [cyl(M, P[k], Q[(k + 1) % 4], .013, .013, "copper", 4) for k in range(4)]
    for z, r, a in ((1.18, .5, -.6), (1.98, .62, -.785)):
        c = Vector((math.cos(a) * .42, math.sin(a) * .42, z)); cyl(M, c, c + U * .06, r, r, "plating", 28, 1.1); cyl(M, c + U * .05, c + U * .075, r * .8, r * .8, "gunmetal", 28); [box(M, c + Vector((math.cos(k * math.pi / 6) * r * .9, math.sin(k * math.pi / 6) * r * .9, .075)), (.05, .09, .015), "rune" if k % 2 else "brassy", rz(k * math.pi / 6), tone=1) for k in range(12)]; [cyl(M, c * .3 + U * (z * .7 - .35 + .0) + Vector((math.cos(a + s) * .1, math.sin(a + s) * .1, 0)), c + Vector((math.cos(a + s) * r * .6, math.sin(a + s) * r * .6, 0)), .025, .02, "gunmetal", 6) for s in (-.7, .7)]
        gear(M, c + U * .085, .18, U, .02, "brassy", 10)
    cyl(M, (0, 0, 1.95), (0, 0, 2.5), .05, .03, "brassy", 8); ball(M, (0, 0, 2.55), .08, "rune", n=12); w = Vector((-.03, .05, 2.38)); M.add([w, w + Vector((-.42, .26, .06)), w + Vector((-.4, .25, -.1)), w - U * .16], [(0, 1, 2, 3), (3, 2, 1, 0)], "coat", 1.3)
    N = Model(); frame(N, .26, .22, 0, .42); gate(N, (0, -.25, 0), 0, .2, .34); N.v = [(x - .5, y - .45, z) for x, y, z in N.v]; join_(M, N); dome(M, (-.5, -.45), .28, .46, "copper", .55, 8); drum(M, (.6, .55, .1), (.6, .55, .6), .15, bands=2); pipe(M, [(.6, .4, .5), (.4, .1, .7)], .03); lampost(M, .66, -.62, .55, 5); M.lights += [((0, 0, 2.55), "mana", 9), ((.45, -.5, 2.3), "mana", 9)]; return M
def grandworks():
    """The Grand Works: a rune engine as tall as a house, behind glass and brass. Everything they are proud of comes from here."""
    M = Model(); n = 30
    for i, r in enumerate((1.4, 1.26)): [box(M, (math.cos(k * 2 * math.pi / n) * (r - .1), math.sin(k * 2 * math.pi / n) * (r - .1), .06 + i * .12), (.24, 2 * math.pi * r / n - .012, .12), "stone", rz(k * 2 * math.pi / n), .008) for k in range(n)]; cyl(M, (0, 0, 0), (0, 0, .11 + i * .12), r - .16, r - .16, "slate", 32)
    N = Model(); frame(N, .78, .72, .24, 1.2); [pane(N, (x, -.75, .8), 0, .22, .4) for x in (-.52, .52)]; [pane(N, (.81, y, .8), math.pi / 2, .22, .4) for y in (-.46, .46)]; gate(N, (0, -.77, .24), 0, .5, .7); gate(N, (.83, 0, .24), math.pi / 2, .38, .6); N.v = [(x - .1, y + .1, z) for x, y, z in N.v]; join_(M, N); c = (-.1, .1)
    cyl(M, (*c, 1.2), (*c, 1.3), .74, .74, "brassy", 32); cyl(M, (*c, 1.3), (*c, 2.05), .42, .42, "runedim", 24, 1); [cyl(M, (c[0] + math.cos(k * math.pi / 5) * .47, c[1] + math.sin(k * math.pi / 5) * .47, 1.28), (c[0] + math.cos(k * math.pi / 5) * .47, c[1] + math.sin(k * math.pi / 5) * .47, 2.08), .04, .04, "brassy", 8) for k in range(10)]; [cyl(M, (*c, z), (*c, z + .06), .53, .53, "copper", 28) for z in (1.62, 2.05)]; dome(M, c, .52, 2.12, h=.7); cyl(M, (*c, 2.48), (*c, 2.95), .045, .015, "brassy", 8); ball(M, (*c, 2.78), .1, "rune", n=12)
    gear(M, Vector((c[0], c[1], 1.72)) + F * .62, .36, F, .09, teeth=14); gear(M, Vector((c[0], c[1], 1.42)) + F * .6 + S_ * .42, .19, F, .08, "copper", 9, turn=.15)
    for x, y, h in ((-1.05, .72, 1.5), (-.72, 1.08, 1.75), (.85, .98, 1.4)): stack(M, (x, y, .2), h, .13)
    for x, y in ((1.02, -.72), (-.95, -.86)): drum(M, (x, y, .24), (x, y, .92), .2, bands=2); ball(M, (x, y, 1.08), .05, "rune", n=8)
    pipe(M, [(1.02, -.55, .75), (.98, .1, .75), (.75, .1, .95)], .05); pipe(M, [(-.95, -.68, .7), (-.95, -.2, .7), (-.86, -.1, .9)], .05); [glyph(M, (-.1 + x, -.68, 1.08), rz(0), .07, k, .018) for k, x in enumerate((-.28, -.14, .14, .28))]; lampost(M, .52, -1.2, .95, 7); lampost(M, 1.22, -.2, .95, 7); M.lights += [((c[0] + .4, c[1] - .6, 1.75), "mana", 26), ((*c, 2.85), "mana", 8), ((0, -1.05, .7), "fire", 6)]; return M
def coghall():
    """Their main hall: brick and brass, with a clock tower that tells everyone to hurry."""
    M = Model(); a, b = 1.12, .8; frame(M, a, b, 0, 1.1); roofed(M, a, b, 1.1, .8, .14); gate(M, (-.1, -b - .05, 0), 0, .56, .8); [pane(M, (x, -b - .04, .66), 0, .22, .36) for x in (-.76, .5, .86)]; [pane(M, (a + .04, y, .66), math.pi / 2, .22, .36) for y in (-.42, .42)]; gear(M, (a + .1, 0, 1.42), .26, (1, 0, 0), .07)
    N = Model(); frame(N, .36, .36, 0, 2.1); [pane(N, (0, -.39, z), 0, .15, .28) for z in (.6, 1.2)]; [pane(N, (.39, 0, z), math.pi / 2, .15, .28) for z in (1.2,)]; N.v = [(x - 1.0, y + .72, z) for x, y, z in N.v]; join_(M, N); c = Vector((-1.0, .72, 0)); box(M, c + U * 2.42, (.82, .82, .6), "plating", None, .005); [box(M, c + U * z, (.92, .92, .07), "brassy", None, .004) for z in (2.12, 2.72)]
    for d in (Vector((0, -1, 0)), Vector((1, 0, 0))): p = c + d * .42 + U * 2.42; cyl(M, p, p + d * .04, .25, .25, "brassy", 24); cyl(M, p + d * .04, p + d * .05, .205, .205, "runedim", 24); q = d.to_track_quat('Z', 'Y').to_matrix(); [cyl(M, p + d * .06, p + d * .06 + v, .014, .008, "dark", 5) for v in (U * .16, Vector((-d.y, d.x, 0)) * .1 + U * .04)]
    dome(M, (c.x, c.y), .42, 2.78, "copper", .8, 8); cyl(M, c + U * 3.08, c + U * 3.4, .03, .008, "brassy", 7); ball(M, c + U * 3.2, .05, "rune", n=8)
    [banner(M, (x, -b - .1, 1.02), 0, .24, .6, "coat") for x in (-.48, .28)]; stack(M, (.5, .45, 1.5), .75, .11); drum(M, (.75, 1.06, .3), (-.1, 1.06, .3), .2, bands=4); lampost(M, -.52, -1.2, .85, 6); lampost(M, .34, -1.2, .85, 6); M.lights += [((-.1, -1.15, .6), "fire", 7), ((1.45, 0, .6), "fire", 5), ((-.7, .2, 2.4), "mana", 6)]; return M
def ironwall():
    """Plates, rivets and one rune to keep it standing."""
    M = Model(); box(M, (0, 0, .3), (.98, .98, .6), "gunmetal", None, .006); [box(M, (0, 0, z), (1.04, 1.04, .07), "brassy", None, .004) for z in (.05, .6)]; [box(M, (x, y, .36), (.17, .17, .76), "plating", None, .006, 1.1) for x in (-.43, .43) for y in (-.43, .43)]; [ball(M, (x, y, .77), .075, "brassy", n=9) for x in (-.43, .43) for y in (-.43, .43)]
    for i in range(3): [ball(M, p, .02, "gold", n=6) for p in ((-.24 + i * .24, -.5, .16), (-.24 + i * .24, -.5, .48), (.5, -.24 + i * .24, .16), (.5, -.24 + i * .24, .48))]
    glyph(M, (0, -.505, .32), rz(0), .1, 1, .022, "runedim"); glyph(M, (.505, 0, .32), rz(math.pi / 2), .1, 3, .022, "runedim"); box(M, (0, 0, .66), (.7, .7, .06), "plating", None, .004); return M
def boltcaster():
    """A long gun on a brick drum. Nothing that is already at its foot has to fear it."""
    M = Model(); z = 0
    while z < 1.15: off = R.random(); r = .47 - .08 * z; [box(M, (math.cos((k + off) * .48) * r, math.sin((k + off) * .48) * r, z + .045), (.09, .21, .08), "brick", rz((k + off) * .48), .004, R.uniform(.6, 1.4)) for k in range(13)]; z += .09
    cyl(M, (0, 0, 0), (0, 0, 1.15), .46, .38, "mortar", 20); [cyl(M, (0, 0, z), (0, 0, z + .07), r, r, "brassy", 24) for z, r in ((0, .54), (.56, .48), (1.14, .52))]; gear(M, (0, 0, 1.24), .42, U, .06, "copper", 16, False); p = Vector((0, 0, 1.5)); d = (F + U * .18).normalized(); [box(M, p + S_ * s * .17 - U * .08, (.06, .3, .36), "gunmetal", FACE, .004) for s in (-1, 1)]
    cyl(M, p - d * .42, p + d * .2, .13, .11, "gunmetal", 14, 1.2); cyl(M, p + d * .2, p + d * 1.0, .06, .05, "plating", 12, 1.2); [cyl(M, p + d * k, p + d * (k + .05), r, r, "brassy", 14) for k, r in ((-.42, .14), (-.05, .14), (.2, .12), (.55, .075), (.96, .08))]; cyl(M, p + d * .1 + U * .13, p + d * .48 + U * .13, .035, .035, "brassy", 9); ball(M, p + d * .49 + U * .13, .032, "rune", n=8); ball(M, p - d * .46, .06, "rune", n=8); glyph(M, F * .44 + U * .82, FACE, .11, 0, .025)
    M.lights += [(tuple(p + d * .5 + U * .2), "mana", 5), (tuple(F * .75 + U * .7), "mana", 3)]; return M
def thunder():
    """Two coils and a cannon full of storm. It reaches farther than any other tower."""
    M = Model(); cyl(M, (0, 0, 0), (0, 0, .16), .6, .56, "brick", 24); drum(M, (0, 0, .16), (0, 0, 1.0), .44, "gunmetal", 3, cap=False); cyl(M, (0, 0, 1.0), (0, 0, 1.12), .56, .56, "brassy", 26); p = Vector((0, 0, 1.52)); d = (F + U * .3).normalized(); ball(M, p, .3, "darksteel", 1.4, n=18); cyl(M, p, p + d * .78, .19, .15, "darksteel", 16, 1.5)
    [cyl(M, p + d * k, p + d * (k + .06), .215 - k * .05, .215 - k * .05, "copper", 18, 1.2) for k in (.28, .42, .56, .72)]; cyl(M, p + d * .78, p + d * .8, .12, .12, "rune", 14)
    for s in (-1, 1):
        c = S_ * s * .4 + U * 1.1 - F * .06; cyl(M, c, c + U * .85, .05, .035, "gunmetal", 9); [cyl(M, c + U * (.12 + k * .095), c + U * (.155 + k * .095), .12 - k * .008, .12 - k * .008, "copper", 16, 1.2) for k in range(7)]; ball(M, c + U * .93, .1, "rune", n=12)
    [glyph(M, Vector((math.cos(a), math.sin(a), 0)) * .47 + U * .58, rz(a + math.pi / 2), .13, k, .028) for k, a in enumerate((-1.6, -.785, .0))]; M.lights += [(tuple(p + d * .95), "mana", 10), (tuple(S_ * .4 + U * 2.1), "mana", 7), (tuple(-S_ * .4 + U * 2.1), "mana", 7)]; return M
def searchlight():
    """A lamp behind a lens as big as a cart wheel."""
    M = Model(); cyl(M, (0, 0, 0), (0, 0, .12), .46, .42, "brick", 22); [cyl(M, (math.cos(a) * .36, math.sin(a) * .36, .1), (math.cos(a) * .12, math.sin(a) * .12, 1.5), .035, .028, "gunmetal", 7) for a in [k * 2.094 + .5 for k in range(3)]]; [cyl(M, (0, 0, z), (0, 0, z + .04), r, r, "brassy", 18) for z, r in ((.6, .3), (1.05, .22), (1.48, .24))]; p = Vector((0, 0, 1.86)); d = (F + U * .1).normalized(); [cyl(M, S_ * s * .33 + U * 1.5, S_ * s * .33 + U * 1.9, .035, .03, "brassy", 8) for s in (-1, 1)]; cyl(M, S_ * -.33 + U * 1.5, S_ * .33 + U * 1.5, .035, .035, "brassy", 8)
    cyl(M, p - d * .3, p + d * .16, .19, .3, "copper", 24, 1.2); cyl(M, p + d * .15, p + d * .21, .33, .33, "brassy", 26); cyl(M, p + d * .2, p + d * .215, .28, .28, "beam", 26, 1); [box(M, p + d * .225, (.025, .02, .56) if k else (.56, .02, .025), "brassy", FACE, .001) for k in (0, 1)]; stack(M, p - d * .2 + U * .14, .24, .05); M.lights += [(tuple(p + d * .55), "mana", 24), (tuple(p + d * .7 - U * 1.2), "mana", 5)]; return M
def skymast():
    """The Sky Mast calls the fleet. The storm above it is part of the plan."""
    M = Model(); [cyl(M, (0, 0, i * .12), (0, 0, .12 + i * .12), .94 - i * .16, .92 - i * .16, "brick" if i % 2 else "stone", 28) for i in range(3)]; [cyl(M, (0, 0, .11 + i * .12), (0, 0, .14 + i * .12), .95 - i * .16, .95 - i * .16, "brassy", 28) for i in range(3)]
    for k in range(4): a = k * math.pi / 2 + .785; d = Vector((math.cos(a), math.sin(a), 0)); drum(M, d * .72 + U * .24, d * .72 + U * .7, .14, bands=2); ball(M, d * .72 + U * .86, .06, "rune", n=9); pipe(M, [d * .62 + U * .5, d * .3 + U * .62, d * .16 + U * .9], .03); cyl(M, d * .46 + U * .36, d * .1 + U * 1.6, .035, .025, "gunmetal", 7)
    cyl(M, (0, 0, .36), (0, 0, 2.35), .13, .05, "gunmetal", 12, 1.3); [cyl(M, (0, 0, .6 + k * .16), (0, 0, .66 + k * .16), .2 - k * .012, .2 - k * .012, "copper", 18, 1.2) for k in range(8)]
    for z, r in ((1.75, .52), (2.1, .36)): P = [Vector((math.cos(k * math.pi / 14) * r, math.sin(k * math.pi / 14) * r, z)) for k in range(28)]; [cyl(M, P[k], P[(k + 1) % 28], .028, .028, "brassy", 6) for k in range(28)]; [cyl(M, (0, 0, z - .12), P[k * 7 + 3], .016, .016, "brassy", 5) for k in range(4)]; [ball(M, P[k * 7 + 3], .045, "rune", n=8) for k in range(4)]
    ball(M, (0, 0, 2.48), .15, "rune", n=16); [glyph(M, Vector((math.cos(a), math.sin(a), 0)) * .97 + U * .06, rz(a + math.pi / 2), .045, k, .016) for k, a in enumerate([-2.2 + i * .45 for i in range(7)])]; M.lights += [((0, 0, 2.48), "mana", 24), ((.6, -.6, .8), "mana", 8)]; return M

# ---------- people ----------
def goggles(M, y=-.052, z=.757): [cyl(M, (s * .024, y, z), (s * .024, y - .022, z), .019, .019, "brassy", 10) for s in (-1, 1)]; [cyl(M, (s * .024, y - .018, z), (s * .024, y - .024, z), .013, .013, "rune", 9) for s in (-1, 1)]
def rifle(M, h, d, ln=.5, scope=False):
    q = d.to_track_quat('Z', 'Y').to_matrix(); up = (U - d * U.dot(d)).normalized(); box(M, h - d * .1 - up * .015, (.032, .055, .17), "wood", q, .002); cyl(M, h - d * .02, h + d * ln * .35, .021, .019, "brassy", 9); cyl(M, h + d * ln * .3, h + d * ln, .012, .011, "gunmetal", 8, 1.3); cyl(M, h + d * ln, h + d * (ln + .035), .017, .017, "brassy", 8); [cyl(M, h + d * (.06 + k * .045) , h + d * (.08 + k * .045), .025, .025, "rune", 9) for k in range(2)]
    if scope: cyl(M, h + up * .036, h + d * .15 + up * .036, .013, .016, "brassy", 9); ball(M, h + d * .155 + up * .036, .014, "rune", n=6)
    return h + d * (ln + .05)
def hands(P, d_rest=Vector((-.5, -.55, .55))):
    at = P["at"]; sw = P["sw"]
    if at is None: return Vector((.09, -.15 - .015 * sw, .45)), d_rest.normalized()
    return [(Vector((.08, -.15, .56)), Vector((-.05, -1, .1))), (Vector((.06, -.13, .64)), Vector((-.03, -1, 0))), (Vector((.06, -.08, .66)), Vector((-.03, -1, .12))), (Vector((.08, -.14, .56)), Vector((-.1, -1, .1)))][at]
def rifleman(f, coat="coat", ln=.5, scope=False, hat=True):
    M, P = Model(), pose(f)
    if P["at"] is not None: P["lean"] = .03
    for s in (-1, 1): leg(M, s, P, .4, .039, "leather", "leather", "leather")
    lathe(M, [(.165, .2), (.135, .33), (.1, .45), (.118, .56), (.11, .63), (.045, .67)], coat, 9, .13, squash=.78, tone=1.25); lathe(M, [(.104, .43), (.106, .465)], "leather", squash=.82); ball(M, (0, -.088, .448), .017, "brassy", n=8); cyl(M, (-.11, -.05, .62), (.1, -.075, .46), .014, .014, "leather", 6, 1.5)
    head(M, "hair"); goggles(M)
    if hat: lathe(M, [(.105, .785), (.1, .795), (.062, .8), (.06, .85), (.045, .868), (.004, .872)], coat, squash=1, tone=.9); lathe(M, [(.064, .803), (.063, .82)], "brassy", squash=1)
    for s in (-1, 1): ball(M, (s * .13, 0, .625), .05, "brassy", 1, 1, 1.05, .7, 12)
    box(M, (0, .115, .54), (.13, .07, .17), "leather", None, .004); cyl(M, (-.04, .13, .6), (-.04, .13, .72), .022, .022, "copper", 8); ball(M, (-.04, .13, .72), .022, "rune", n=7)
    h, d = hands(P); d = Vector(d).normalized(); arm(M, 1, (.125, 0, .61), h, .032, coat, coat, "leather", .35); arm(M, -1, (-.125, 0, .61), h + d * .19, .032, coat, coat, "leather", .4); M.marks["tip"] = rifle(M, h, d, ln, scope); return finish(M, P)
def longeye(f):
    """An old hand with a rifle taller than its owner."""
    M = rifleman(f, "coat2", .68, True, False); P = pose(f); P["lean"] = .03 if P["at"] is not None else P["lean"]; N = Model(); lathe(N, [(.085, .77), (.082, .8), (.07, .845), (.03, .875), (.004, .88)], "gunmetal", squash=1.1); lathe(N, [(.088, .765), (.088, .782)], "brassy", squash=1.1); cape(N, P, "coat2", .42, .2, .8); finish(N, P); marks = M.marks; join_(M, N); M.marks = marks; return M
def tinker(f):
    """Mends people and machines alike. Mostly by hitting them in the right place."""
    M, P = Model(), pose(f)
    for s in (-1, 1): leg(M, s, P, .4, .038, "leather", "leather", "leather")
    lathe(M, [(.14, .25), (.118, .34), (.1, .45), (.114, .56), (.106, .63), (.04, .67)], "canvas", 9, .13, squash=.76); lathe(M, [(.148, .22), (.122, .36), (.104, .5)], "leather", 5, .08, squash=.6, tone=1.5); lathe(M, [(.106, .43), (.108, .465)], "brassy", squash=.82); head(M, "redhair", "redhair"); goggles(M, -.045, .795); lathe(M, [(.063, .785), (.063, .805)], "leather", squash=1.05)
    drum(M, (-.055, .14, .42), (-.055, .14, .62), .055, "copper", 2, n=12); drum(M, (.055, .14, .42), (.055, .14, .62), .055, "brassy", 2, "copper", n=12); ball(M, (0, .16, .7), .028, "rune", n=8); h, d = swing(P); arm(M, 1, (.12, 0, .61), h, .032, "canvas", "leather", "leather"); q = d.to_track_quat('Z', 'Y').to_matrix(); cyl(M, h - d * .08, h + d * .3, .014, .017, "gunmetal", 8, 1.3); c = h + d * .34; [box(M, c + q @ Vector((s * .038, 0, .035)), (.03, .03, .1), "plating", q @ Matrix.Rotation(s * -.2, 3, 'Y'), .002, 1.3) for s in (-1, 1)]; box(M, c - d * .02, (.1, .034, .04), "plating", q, .002, 1.3); ball(M, c + d * .04, .026, "rune", n=8)
    o = Vector((-.17, -.1 - .07 * P["sw"], .43)); arm(M, -1, (-.12, 0, .61), o, .032, "canvas", "leather", "leather"); M.marks["tip"] = c + d * .05; return finish(M, P)
def scribe(f):
    """A long coat, goggles, a coil on a staff and a slate that writes by itself."""
    M, P = Model(), pose(f); m.robe(M, P, "coat", "brassy"); lathe(M, [(.15, .5), (.14, .6), (.1, .67), (.075, .72)], "coat2", 8, .06); lathe(M, [(.108, .43), (.11, .47)], "leather", squash=.82, tone=1.4)
    head(M, "hair", None); goggles(M, -.045, .795); lathe(M, [(.063, .785), (.063, .805)], "leather", squash=1.05)
    g, o, b, d = m.staff(M, P); m.sleeve(M, -1, g, "coat"); m.sleeve(M, 1, o, "coat"); q = d.to_track_quat('Z', 'Y').to_matrix()
    for k in range(4): drum(M, b + d * (-.03 + .035 * k), b + d * (-.015 + .035 * k), .036 - .004 * k, "copper", 0, n=12)
    ball(M, b + d * .13, .036, "rune", n=12); M.marks["tip"] = b + d * .13
    for s in (-1, 1): box(M, (s * .06, .13, .56), (.085, .05, .16), "leather", None, .004); cyl(M, (s * .06, .135, .63), (s * .06, .135, .7), .022, .022, "canvas", 8)
    c = o + Vector((.05, -.1, .12 + .015 * P["sw"])); box(M, c, (.15, .018, .19), "slate", None, .003); box(M, c + Vector((0, .012, 0)), (.17, .012, .21), "brassy", None, .003)   # the slate floats in front of the hand
    glyph(M, c + Vector((0, -.014, .03)), rz(0), .04, 0, .011, "runedim"); glyph(M, c + Vector((0, -.014, -.055)), rz(0), .03, 1, .01, "runedim"); return finish(M, P)
def artificer(f):
    """The Grand Artificer: plate, a hammer full of storm and two more arms than most."""
    M = swap(m.fighter(f), {"blue": "coat", "iron": "plating", "gold": "brassy"}); P = pose(f); N = Model(); box(N, (0, .14, .58), (.24, .12, .26), "gunmetal", None, .006); [drum(N, (s * .09, .2, .46), (s * .09, .2, .72), .05, "copper", 2, n=12) for s in (-1, 1)]; ball(N, (0, .21, .6), .06, "rune", n=10); at = P["at"]
    for s in (-1, 1):   # the arms of the engine on the back
        a = Vector((s * .11, .15, .7)); e = Vector((s * .3, .1, .98 + .02 * P["sw"] * s)); t = Vector((s * .3, -.22 - (.12 if at == 2 else 0), .86 + (.1 if at == 1 else 0))); cyl(N, a, e, .024, .02, "brassy", 8); ball(N, e, .034, "copper", n=9); cyl(N, e, t, .02, .017, "gunmetal", 8, 1.3); ball(N, t, .03, "brassy", n=8); [cyl(N, t, t + Vector((s * .02 + k * .028, -.09, -.02)), .012, .003, "plating", 5) for k in (-1, 0, 1)]; ball(N, t + Vector((0, -.05, 0)), .02, "rune", n=7)
    h, d = swing(P); q = d.to_track_quat('Z', 'Y').to_matrix(); c = h + d * .42; box(N, c, (.2, .11, .11), "plating", q, .006, 1.3); [box(N, c + q @ Vector((s * .1, 0, 0)), (.03, .125, .125), "brassy", q, .004) for s in (-1, 1)]; ball(N, c, .064, "rune", n=10); [ball(N, (s * .15, 0, .65), .075, "brassy", 1.1, 1, 1.05, .75, 12) for s in (-1, 1)]; finish(N, P); join_(M, N); M.marks["tip"] = Vector((-.3, -.3, .86)); return M

# ---------- small machines ----------
def scarab(i, full):
    """A beetle of brass that carries gold under its wings."""
    M = Model(); w = i * math.pi / 2; bob = .012 * math.cos(2 * w); z = .26 + bob
    for k in range(3):
        for s in (-1, 1):
            ph = w + (math.pi if (k + (s > 0)) % 2 else 0); y = -.2 + k * .2; a = Vector((s * .16, y, z - .03)); e = Vector((s * .34, y + .05 * math.sin(ph), z + .1 + .03 * max(0, math.cos(ph)))); t = Vector((s * .42, y + (k - 1) * .08 + .09 * math.sin(ph), .015 + .06 * max(0, math.cos(ph)))); cyl(M, a, e, .028, .022, "copper", 8); ball(M, e, .034, "brassy", n=8); cyl(M, e, t, .022, .007, "gunmetal", 7, 1.3)
    ball(M, (0, .02, z), .235, "gunmetal", 1.2, .9, 1.25, .55, 20); hd = Vector((0, -.34, z - .01)); ball(M, hd, .12, "brassy", 1.1, 1.1, .85, .75, 16); [ball(M, hd + Vector((s * .08, -.06, .03)), .032, "rune", n=8) for s in (-1, 1)]; [cyl(M, hd + Vector((s * .05, -.08, -.02)), hd + Vector((s * .03, -.2, -.03)), .022, .004, "plating", 6, 1.3) for s in (-1, 1)]
    for s in (-1, 1):   # the wing cases open around a load
        N = Model(); ball(N, (0, 0, 0), .25, "brassy", 1.15, .55, 1.25, .6, 18); [cyl(N, (s * .1, -.2 + k * .13, .13 - .02 * abs(k - 1)), (s * .135, -.2 + k * .13, .06), .012, .012, "copper", 5) for k in range(4)]; rot = Matrix.Rotation(s * (.62 if full else .05), 3, 'Y'); N.v = [tuple(rot @ Vector(v) + Vector((s * (.2 if full else .115), .06, z + (.13 if full else .08)))) for v in N.v]; join_(M, N)
    if full:
        q = random.Random(3)
        for _ in range(48): x, y = q.uniform(-.14, .14), q.uniform(-.18, .28); ball(M, (x, y, z + .17 + .12 * (1 - (x / .16) ** 2) * (1 - ((y - .05) / .26) ** 2)), q.uniform(.03, .055), "nugget", q.uniform(.7, 1.3), 1, 1, .8, 6)
    else: box(M, (0, .05, z + .195), (.02, .4, .02), "rune", tone=1)
    return M
def tone(mark, d): return swap_later(d, {1: {}, 2: {"brassy": "plating", "copper": "gunmetal", "canvas": "coat"}, 3: {"brassy": "darksteel", "copper": "runedim", "gunmetal": "darksteel", "canvas": "darksteel", "plating": "darksteel"}}[mark])
def swap_later(M, d): M.mats = [d.get(x, x) for x in M.mats]; return M
def skyeye(mark, f):
    """A lens with a rotor. It looks at everything and forgets nothing."""
    M = Model(); z = .82; ball(M, (0, 0, z), .125, "brassy", 1.1, n=18); cyl(M, (0, 0, z - .015), (0, 0, z + .015), .135, .135, "copper", 20); cyl(M, (0, -.09, z), (0, -.17, z - .015), .075, .085, "gunmetal", 16, 1.3); cyl(M, (0, -.168, z - .015), (0, -.178, z - .017), .066, .066, "beam", 16); cyl(M, (0, 0, z + .1), (0, 0, z + .24), .018, .014, "gunmetal", 7); ball(M, (0, 0, z + .25), .03, "copper", n=8); n = 2 + mark
    for k in range(n): a = f * math.pi / n + k * 2 * math.pi / n; d = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-d.y, d.x, 0)); c = Vector((0, 0, z + .24)); M.add([c + d * .04 - s * .018, c + d * .34 - s * .04 + U * .012, c + d * .34 + s * .04 - U * .012, c + d * .04 + s * .018], [(0, 1, 2, 3), (3, 2, 1, 0)], "canvas", 1.3)
    for s in (-1, 1): cyl(M, (s * .11, .02, z - .02), (s * .2, .05, z - .12), .016, .01, "gunmetal", 6); cyl(M, (s * .2, .05, z - .12), (s * .17, -.05, z - .2), .012, .003, "gunmetal", 6)
    cyl(M, (0, .1, z), (0, .27, z + .02), .025, .012, "gunmetal", 7); [M.add([Vector((0, .2, z + .02)), Vector((s * .1, .3, z + .06)), Vector((s * .08, .34, z + .05)), Vector((0, .28, z + .02))], [(0, 1, 2, 3), (3, 2, 1, 0)], "canvas", 1.2) for s in (-1, 1)]; M.marks["tip"] = Vector((0, -.2, z - .02)); return tone(mark, M)
def falcon(mark, f):
    """A bird of brass feathers with a gun under each wing. f: 0-3 one beat, 4 with folded wings, firing."""
    M = Model(); beat = (.55, .05, -.4, .05, -.12)[f]; z = .84 - .03 * beat; back = .3 if f == 4 else 0
    trunk(M, [((0, -.24, z + .03), .07), ((0, -.06, z), .115), ((0, .16, z), .075), ((0, .3, z + .01), .03)], "brassy"); hd = Vector((0, -.34, z + .07)); ball(M, hd, .078, "copper", 1.1, 1, 1.1, .95, 14); cyl(M, hd + Vector((0, -.06, -.005)), hd + Vector((0, -.17, -.045)), .036, .003, "gunmetal", 8, 1.3); [ball(M, hd + Vector((s * .05, -.045, .02)), .019, "rune", n=7) for s in (-1, 1)]
    for s in (-1, 1):
        sh = Vector((s * .08, -.09, z + .04)); wr = sh + Vector((s * .3, -.08 + back * .4, .1 + .26 * beat)); tp = wr + Vector((s * .42, .16 + back, .02 + .3 * beat)); cyl(M, sh, wr, .036, .026, "copper", 9); cyl(M, wr, tp, .025, .008, "copper", 8); ball(M, wr, .036, "brassy", n=9)
        for k in range(11): t = k / 10; r = sh.lerp(wr, t * 2) if t < .5 else wr.lerp(tp, t * 2 - 1); ln = .27 + .07 * math.sin(t * 3); d = Vector((s * (.1 + .5 * t), 1, -.04)).normalized(); e = Vector((d.y, -d.x, 0)) * .035; q = r + d * ln; M.add([r - e, r + e, q + e * .7, q + d * .035, q - e * .7], [(0, 1, 2, 3, 4), (4, 3, 2, 1, 0)], "canvas" if k % 2 else "plating", 1.15)
        g = sh + Vector((s * .16, -.02, -.02 + .1 * beat)); cyl(M, g + Vector((0, .1, 0)), g + Vector((0, -.2, 0)), .024, .018, "gunmetal", 9, 1.3); cyl(M, g + Vector((0, -.2, 0)), g + Vector((0, -.215, 0)), .017, .017, "rune", 8); cyl(M, Vector((s * .04, .04, z - .08)), Vector((s * .05, -.03, z - .17)), .014, .006, "gunmetal", 6)
    for k in range(5): d = Vector(((k - 2) * .2, 1, .02)).normalized(); a = Vector((0, .27, z + .01)); e = Vector((d.y, -d.x, 0)) * .032; q = a + d * .26; M.add([a - e * .5, a + e * .5, q + e, q - e], [(0, 1, 2, 3), (3, 2, 1, 0)], "canvas" if k % 2 else "plating", 1.1)
    M.marks["tip"] = Vector((0, -.42, z)); return tone(mark, M)

for k_ in ("rifleman", "longeye", "tinker", "scribe", "artificer", "scarab"): setattr(m, k_, globals()[k_])
for n_ in ("skyeye", "falcon"):
    for k_ in (1, 2, 3): setattr(m, "%s%d" % (n_, k_), lambda f, n_=n_, k_=k_: globals()[n_](k_, f))
m.TIP_LIGHT.update(scribe="mana", tinker="mana")
BUILDINGS = {"three": [("foundry", foundry, .95), ("grandworks", grandworks, .94), ("coghall", coghall, .93)],
    "two": [("boilerhouse", boilerhouse, .97), ("gearhouse", gearhouse, .97), ("drillhall", drillhall, .97), ("scriptorium", scriptorium, .95), ("works", works, .95), ("lensworks", workshop, .97), ("skydock", skydock, .97), ("skymast", skymast, .95)],
    "one": [("ironwall", ironwall, .95), ("boltcaster", boltcaster, .86), ("thunder", thunder, .84), ("searchlight", searchlight, .9)]}
