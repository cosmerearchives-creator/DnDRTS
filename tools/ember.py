"""The Ember Court's buildings, people and beasts. Same rules as models.py."""
import models as m
from models import *
from crown import trunk, quad, frames, eyes

MAT.update(basalt=material("basalt", "2b2629", .75, .1, 7, .9, .7, moss=LOOK == "snow"), obsidian=material("obsidian", "17131a", .25, .2, 5, .5, .6, moss=False), slag=material("slag", "3a1712", .8, 0, 8, .8, .6, moss=LOOK == "snow"),
    bloodcloth=material("bloodcloth", "5e100d", .9, 0, 24, .5, .35, moss=False), blackcloth=material("blackcloth", "19141a", .95, 0, 28, .5, .35, moss=False), blackiron=material("blackiron", "2e2b30", .5, .75, 16, .5, .7, moss=False),
    brass=material("brass", "9a6224", .38, 1, 12, .4, .35, moss=False), demonskin=material("demonskin", "7e2a1c", .6, 0, 18, .3, .3, moss=False), hellhide=material("hellhide", "271a1b", .85, 0, 16, .7, .6, moss=False),
    fiend=material("fiend", "5b2a22", .7, 0, 10, .8, .5, moss=False), membrane=material("membrane", "7a2412", .7, 0, 9, .4, .5, moss=False), horn_=material("horn_", "8d7c66", .6, 0, 14, .5, .5, moss=False),
    lava=glow("lava", "ff3c08", 2.6), rune=glow("rune", "ff2410", 4))

DARK = {"stone": "basalt", "window": "lava", "wood": "obsidian", "roof": "slag", "log": "obsidian"}
def swap(M, d): M.mats = [d.get(x, x) for x in M.mats]; return M
def horn(M, p, d, ln, r, curl=(0, 0, .25), mat="horn_", n=9):
    """A horn that bends a little more with every ring."""
    p = Vector(p); d = Vector(d).normalized(); s = ln / n
    for i in range(n): q = p + d * s; cyl(M, p, q, r * (1 - i / n), r * (1 - (i + 1) / n) + .001, mat, 9, 1.15 - .4 * i / n); p = q; d = (d + Vector(curl)).normalized()
    return p
def cracks(M, c, r, z0, z1, n, seed=1, w=.03, taper=0.):
    """Lava that shows through the seams of a round thing."""
    q = random.Random(seed)
    for _ in range(n):
        a = q.uniform(-2.2, .7); z = q.uniform(z0, z1 - .2)
        for _ in range(q.randint(2, 4)):
            a2 = a + q.uniform(-.18, .18); z2 = min(z1, z + q.uniform(.07, .16)); f = lambda a, z: Vector((c[0] + math.cos(a) * r * (1 - taper * z), c[1] + math.sin(a) * r * (1 - taper * z), z)); cyl(M, f(a, z), f(a2, z2), w * .5, w * .32, "lava", 5); a, z = a2, z2
def spikes(M, c, r, z, n, h=.3, w=.05, out=.35, mat="blackiron"):
    for k in range(n): a = k * 2 * math.pi / n + .2; d = Vector((math.cos(a), math.sin(a), 0)); p = Vector((*c, z)) + d * r; cyl(M, p, p + d * h * out + Vector((0, 0, h)), w, .003, mat, 6)
def flames(M, c, r, h, n=14, seed=2, mat="fire"):
    q = random.Random(seed)
    for _ in range(n): a = q.random() * 6.3; d = r * math.sqrt(q.random()); p = Vector(c) + Vector((math.cos(a) * d, math.sin(a) * d, 0)); k = 1 - d / r * .7; cyl(M, p, p + Vector((q.uniform(-.05, .05), q.uniform(-.05, .05), h * k * q.uniform(.6, 1.1))), r * .28, .003, mat, 6)
def brazier(M, p, h=.4, power=7): x, y = p; cyl(M, (x, y, 0), (x, y, h), .04, .03, "blackiron", 7); cyl(M, (x, y, h), (x, y, h + .1), .05, .12, "blackiron", 10); flames(M, (x, y, h + .08), .09, .24, 8); M.lights.append(((x, y, h + .25), "fire", power))

# ---------- buildings ----------
def quarters():
    """Two squat round houses under crooked horned caps."""
    M = Model()
    for c, r, h, k in (((-.32, .3), .46, .72, .75), ((.42, -.3), .36, .52, .62)):
        rtower(M, c, r, 0, h, .1, False, [(-1.25, h * .35, h * .8), (-.2, h * .35, h * .8)]); cone(M, c, r + .16, h - .03, k, "roof")
        for a in (-2.2, -.75, .7, 2.3): d = Vector((math.cos(a), math.sin(a), 0)); horn(M, Vector((*c, h + .08)) + d * (r + .04), d + Vector((0, 0, .5)), .34, .05, (-d.x * .05, -d.y * .05, .2))
    door(M, (.42 + .24, -.3 - .24, 0), .78, .24, .42); door(M, (-.32, .3 - .46, 0), 0, .26, .5); swap(M, DARK)
    brazier(M, (-.2, -.62), .28, 6)
    for i in range(7): p = Vector((-.72 + i * .1, -.72 + i * .012, .2 - .1 * math.sin(i * .5))); cyl(M, p, p + Vector((.08, .01, .0)), .022, .022, "blackiron", 6)
    for x in (-.78, -.02): cyl(M, (x, -.72, 0), (x, -.72, .34), .035, .02, "blackiron", 6)
    M.lights.append(((.5, -.8, .4), "fire", 4)); return M
def furnace():
    """A living oven: a horned head as big as a house, with a mouth full of molten gold."""
    M = Model(); f = Vector((.707, -.707, 0)); s_ = Vector((.707, .707, 0)); rot = rz(math.pi / 4)
    for i in range(30): a = i * 2 * math.pi / 30; box(M, (math.cos(a) * 1.18, math.sin(a) * 1.18, .1), (.34, .23, .2 + R.uniform(0, .14)), "basalt", rz(a), .03)
    lathe(M, [(1.12, 0), (1.14, .3), (1.08, .7), (.94, 1.08), (.7, 1.38), (.4, 1.56), (.02, 1.62)], "slag", 9, .05, n=60, squash=1, tone=1.3)
    lathe(M, [(1.0, 1.0), (.8, 1.4), (.42, 1.66), (.02, 1.72)], "basalt", 7, .06, n=50, squash=1, tone=1.1)
    # the mouth: a wide glowing arch with teeth above and below
    w, h, z0 = .62, .62, .16; n = 16; arc = [(-w * math.cos(k * math.pi / n), h * math.sin(k * math.pi / n)) for k in range(n + 1)]; at = lambda x, z, o: s_ * x + f * (math.sqrt(max(.1, 1.2 - x * x * .8)) + o - max(0, z - .4) * .16) + Vector((0, 0, z0 + z))
    M.add([at(x, z, .02) for x, z in arc] + [at(0, .1, .04)], [(k, k + 1, n + 1) for k in range(n)] + [(n, 0, n + 1)], "lava", 1)
    for k in range(n): cyl(M, at(*arc[k], .06), at(*arc[k + 1], .06), .1, .1, "slag", 9, 1.4)
    for k in range(9): x = (k - 4) * .125; z = h * math.sqrt(max(0, 1 - (x / w) ** 2)); cyl(M, at(x, z - .02, .1), at(x * .95, z - .2 - .06 * (k % 2), .13), .055, .004, "bone", 7)
    for k in range(8): x = (k - 3.5) * .14; cyl(M, at(x, -.04, .1), at(x * .97, .13 + .05 * (k % 2), .12), .05, .004, "bone", 7)
    q = random.Random(6)
    for k in range(170): x = q.uniform(-.5, .5); o = q.random(); p = at(x * (1 - .2 * o), -.12 - .0 * o, .08 + o * .42); up = Vector((q.uniform(-.5, .5), q.uniform(-.5, .5), 1)).normalized(); cyl(M, p + Vector((0, 0, (1 - o) * .1)), p + Vector((0, 0, (1 - o) * .1)) + up * .02, .05, .05, "nugget" if k % 5 else "lava", 8, q.uniform(.8, 1.4))
    for s in (-1, 1):   # eyes, brows, horns
        e = s_ * s * .34 + f * .84 + Vector((0, 0, 1.0)); ball(M, e, .12, "lava", 1, 1, 1, .7, 12); cyl(M, e + s_ * s * .2 + Vector((0, 0, .2)), e - s_ * s * .16 + f * .06 + Vector((0, 0, .06)), .09, .06, "slag", 8, 1.5)
        horn(M, s_ * s * .72 + Vector((0, 0, 1.12)) + f * .1, s_ * s + Vector((0, 0, .35)), 1.15, .17, (-s_.x * s * .14 + f.x * .03, -s_.y * s * .14 + f.y * .03, .2), n=14)
    for x, y in ((-.3, .45), (-.62, .1), (.05, .7)): cyl(M, (x, y, 1.0), (x * 1.1, y * 1.1, 2.0), .15, .11, "basalt", 12); cyl(M, (x * 1.1, y * 1.1, 1.93), (x * 1.1, y * 1.1, 2.03), .15, .15, "blackiron", 12); flames(M, (x * 1.1, y * 1.1, 2.0), .1, .28, 8, 3); M.lights.append(((x * 1.1, y * 1.1, 2.2), "fire", 5))
    cracks(M, (0, 0), 1.1, .05, .95, 12, 4, .035, .1); M.lights += [((.95, -.95, .5), "fire", 26)]; return M
def brandyard():
    """Where soldiers are branded: a spiked wall, an armory and a post over a bed of coals."""
    M = Model(); a = .9
    wall(M, (-a, a), (a, a), 0, .62); wall(M, (-a, -a), (-a, a), 0, .5); wall(M, (a, .25), (a, a), 0, .62); wall(M, (-a, -a), (-.42, -a), 0, .42)
    wall(M, (-.78, .06), (.5, .06), 0, .85, [(.2, .5, 0, .6)]); wall(M, (.5, .06), (.5, .8), 0, .85); wall(M, (.5, .8), (-.78, .8), 0, .85); wall(M, (-.78, .8), (-.78, .06), 0, .85); gable(M, -.78, .5, .06, .8, .85, .62, .12, "slag")
    door(M, (-.43, .0, 0), 0, .28, .56); window(M, (.12, -.02, .55), 0, .2, .2); window(M, (.58, .42, .55), math.pi / 2, .2, .2); swap(M, DARK)
    for x in (-.86, .6): horn(M, (x, .43, 1.38), (-1 if x < 0 else 1, 0, .6), .5, .07, (0, 0, .22))
    for i in range(7): x = -.75 + i * .27; cyl(M, (x, a, .6), (x, a - .05, .95), .045, .003, "blackiron", 6)
    for i in range(5): cyl(M, (-a, -.75 + i * .3, .48), (-a - .03, -.75 + i * .3, .8), .045, .003, "blackiron", 6)
    c = (.34, -.45); cyl(M, (*c, 0), (*c, .12), .34, .3, "basalt", 18); q = random.Random(2); [ball(M, (c[0] + q.uniform(-.2, .2), c[1] + q.uniform(-.2, .2), .13), .05, "lava" if k % 2 else "slag", n=7) for k in range(26)]
    for s in (-1, 1): horn(M, (c[0] + s * .3, c[1] + s * .1, .05), (s * .3, 0, 1), .62, .06, (-s * .09, 0, .06), "blackiron")
    for i in range(4): x = -.7 + i * .17; cyl(M, (x, -.62, 0), (x + .02, -.5, .74), .015, .015, "obsidian", 6); box(M, (x + .02, -.5, .8), (.07, .02, .2), "blackiron", None, tone=1.6)
    banner(M, (.28, -.03, .82), 0, .24, .5, "bloodcloth"); M.lights += [((c[0], c[1] - .05, .4), "fire", 12), ((-.4, -.3, .4), "fire", 4)]; return M
def pit():
    """A round pit with fire at the bottom and a ring of hooked spikes around it."""
    M = Model(); n = 26
    for i in range(n): a = i * 2 * math.pi / n; r = .84; box(M, (math.cos(a) * r, math.sin(a) * r, .14), (.26, 2 * math.pi * r / n - .012, .28 + R.uniform(-.03, .08)), "basalt", rz(a), .02)
    cyl(M, (0, 0, 0), (0, 0, .05), .76, .76, "dark", 30); q = random.Random(4)
    for _ in range(80): a = q.random() * 6.3; d = .66 * math.sqrt(q.random()); ball(M, (math.cos(a) * d, math.sin(a) * d, .05), q.uniform(.03, .08), "lava" if q.random() < .45 else "slag", q.uniform(.7, 1.3), 1, 1, .5, 7)
    for k in range(11): a = k * 2 * math.pi / 11 + .25; d = Vector((math.cos(a), math.sin(a), 0)); horn(M, d * .92 + Vector((0, 0, .12)), d * .25 + Vector((0, 0, 1)), .74, .075, (-d.x * .1, -d.y * .1, .03), "blackiron" if k % 2 else "horn_")
    # a kennel gate at the back, with a skull over it
    c = Vector((-.45, .45, 0)); s_ = Vector((.707, .707, 0)); f = Vector((.707, -.707, 0))
    for s in (-1, 1): p = c + s_ * s * .36; cyl(M, p, p + Vector((0, 0, 1.0)), .12, .1, "basalt", 9); flames(M, p + Vector((0, 0, 1.0)), .08, .22, 7); M.lights.append((tuple(p + Vector((0, 0, 1.2))), "fire", 5))
    box(M, c + Vector((0, 0, 1.0)), (.8, .18, .16), "basalt", rz(math.pi / 4), .01); box(M, c + Vector((0, 0, .48)), (.6, .06, .9), "dark", rz(math.pi / 4), 0, 1); [cyl(M, c + s_ * x + f * .06, c + s_ * x + f * .06 + Vector((0, 0, .92)), .018, .018, "blackiron", 6) for x in (-.22, -.11, 0, .11, .22)]
    skull(M, c + Vector((0, 0, 1.22)), .17)
    for s in (-1, 1): horn(M, c + s_ * s * .12 + Vector((0, 0, 1.28)), s_ * s + Vector((0, 0, .3)), .42, .05, (0, 0, .25))
    M.lights.append(((0, 0, .4), "fire", 16)); return M
def pact():
    """Seven black stones around a burning star on the ground."""
    M = Model(); cyl(M, (0, 0, 0), (0, 0, .1), .92, .88, "basalt", 40, .9); cyl(M, (0, 0, .1), (0, 0, .14), .66, .64, "obsidian", 36, 1.6)
    P = [Vector((math.cos(k * 2 * math.pi / 5 - math.pi / 4) * .56, math.sin(k * 2 * math.pi / 5 - math.pi / 4) * .56, .15)) for k in range(5)]
    for k in range(5): cyl(M, P[k], P[(k + 2) % 5], .018, .018, "rune", 5)
    for k in range(36): a, b = k * math.pi / 18, (k + 1) * math.pi / 18; cyl(M, (math.cos(a) * .6, math.sin(a) * .6, .145), (math.cos(b) * .6, math.sin(b) * .6, .145), .018, .018, "rune", 5)
    for k in range(7):
        a = k * 2 * math.pi / 7 + .3; d = Vector((math.cos(a), math.sin(a), 0)); h = 1.25 if d.y - d.x > .2 else .72; p = d * .8; lean = -d * .1; q = rz(a)
        vs = [p + q @ Vector((x, y, 0)) for x, y in ((-.1, -.15), (.1, -.15), (.1, .15), (-.1, .15))] + [p + lean + q @ Vector((x * .7, y * .7, h)) for x, y in ((-.1, -.15), (.1, -.15), (.1, .15), (-.1, .15))] + [p + lean * 1.3 + Vector((0, 0, h + .24))]
        M.add(vs, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 8), (5, 6, 8), (6, 7, 8), (7, 4, 8)], "obsidian", 2.2)
        for z in (.28, .5, .72, .94):
            if z < h - .1:
                for s in (-1, 1): o = p + lean * z / h + d * s * (.105 - .03 * z / h); box(M, o + Vector((0, 0, z)), (.012, .11, .035), "rune", q @ Matrix.Rotation(.6 * (1 if z * 10 % 2 < 1 else -1), 3, 'X'), tone=1)
    flames(M, (0, 0, .14), .2, .75, 22, 5); ball(M, (0, 0, 1.0), .1, "lava", n=12); M.lights += [((0, 0, .7), "fire", 22)]; return M
def brandforge():
    """An anvil under a hood of black iron, fed by a stream of lava."""
    M = Model(); a, b = .82, .66
    wall(M, (-a, b), (a, b), 0, .95); wall(M, (-a, -.1), (-a, b), 0, .95); swap(M, DARK)
    for x, y in ((a, -b), (a, b), (-a, -b)): cyl(M, (x, y, 0), (x, y, 1.12), .09, .06, "blackiron", 8); horn(M, (x, y, 1.05), (x, y, .8), .4, .06, (0, 0, .2))
    lathe(M, [(1.06, .98), (.8, 1.18), (.46, 1.5), (.26, 1.85), (.25, 2.15)], "blackiron", 8, .07, n=48, squash=.86, tone=1.3); cyl(M, (0, 0, 2.12), (0, 0, 2.18), .2, .2, "lava", 14); flames(M, (0, 0, 2.14), .2, .42, 14, 8)
    c = (-.35, .2); cyl(M, (*c, 0), (*c, .5), .4, .34, "basalt", 16); cyl(M, (*c, .48), (*c, .52), .28, .28, "lava", 18)
    for t0, t1 in (((-.1, .0, .48), (.14, -.2, .3)), ((.14, -.2, .3), (.3, -.36, .06)), ((.3, -.36, .06), (.62, -.66, .04))): cyl(M, t0, t1, .07, .075, "basalt", 8); cyl(M, Vector(t0) + Vector((0, 0, .035)), Vector(t1) + Vector((0, 0, .035)), .055, .06, "lava", 7)
    cyl(M, (-.2, -.52, 0), (-.2, -.52, .24), .16, .13, "basalt", 10); box(M, (-.2, -.52, .32), (.42, .17, .13), "blackiron", None, tone=1.3); cyl(M, (0, -.52, .33), (.17, -.52, .35), .06, .006, "blackiron", 7, 1.3); box(M, (-.24, -.52, .4), (.3, .05, .025), "lava", None, tone=1)
    for i in range(4): x = .34 + i * .13; cyl(M, (x, .5, .3), (x, .5, 1.0), .014, .014, "obsidian", 6)
    M.lights += [((.2, -.6, .4), "fire", 14), ((-.3, .0, .9), "fire", 8), ((0, 0, 2.4), "fire", 6)]; return M
def spire():
    """A twisted tower of ribs with an open crown where wyverns land."""
    M = Model(); rtower(M, (0, 0), .52, 0, .75, .15, False, [(-1.2, .25, .55), (-.35, .25, .55)]); swap(M, DARK)
    lathe(M, [(.44, .6), (.36, 1.0), (.27, 1.5), (.24, 1.9), (.34, 2.15)], "slag", 6, .1, n=40, squash=1, tone=1.2)
    for k in range(5):
        a0 = k * 2 * math.pi / 5; f = lambda t: Vector((math.cos(a0 + t * 2.4) * (.62 - .36 * math.sin(t * 1.5) + .0 * t), math.sin(a0 + t * 2.4) * (.62 - .36 * math.sin(t * 1.5)), t * 2.05))
        for i in range(12): cyl(M, f(i / 12), f((i + 1) / 12), .075 - .022 * i / 12, .073 - .022 * i / 12, "basalt", 8, 1.2)
        d = Vector((math.cos(a0 + 2.4), math.sin(a0 + 2.4), 0)); horn(M, f(1.0), d + Vector((0, 0, .25)), .72, .062, (-d.x * .05, -d.y * .05, .24), n=11)
    cyl(M, (0, 0, 2.08), (0, 0, 2.2), .42, .46, "basalt", 14); q = random.Random(7)
    for i in range(150): a = q.random() * 6.3; r = q.uniform(.22, .42); p = Vector((math.cos(a) * r, math.sin(a) * r, 2.22 + q.random() * .1)); t = a + 1.4; d = Vector((math.cos(t), math.sin(t), q.uniform(-.2, .3))) * .13; cyl(M, p - d, p + d, .014, .009, q.choice(("bone", "obsidian")), 5, q.uniform(.7, 1.3))
    for x, y in ((-.08, .04), (.08, .1)): ball(M, (x, y, 2.27), .1, "lava", 1, 1, 1, 1.25, 12)
    cracks(M, (0, 0), .4, .7, 1.8, 9, 3, .03, .22); door(M, (.36, -.36, 0), .78, .26, .5); swap(M, DARK); M.lights += [((.1, -.1, 2.45), "fire", 9), ((.5, -.5, .5), "fire", 5)]; return M
def sanctum():
    """A temple between four great horns, with a burning sun of iron over the altar."""
    M = Model(); a = 1.12
    for i in range(4):
        s = a + .12 - i * .13; z = i * .13
        for p, q in (((-s, -s), (s, -s)), ((s, -s), (s, s)), ((s, s), (-s, s)), ((-s, s), (-s, -s))): wall(M, p, q, z, z + .13, th=.24, course=.13)
        box(M, (0, 0, z + .06), (2 * s - .1, 2 * s - .1, .13), "stone", None, tone=.8)
    for x, y in ((-.62, -.62), (.62, -.62), (.62, .62), (-.62, .62)): rtower(M, (x, y), .22, .5, 1.5, .25, False)
    rtower(M, (0, 0), .5, .5, 1.75, .12, True, [(-1.35, .75, 1.35), (-.22, .75, 1.35), (-.78, 1.3, 1.6)]); swap(M, DARK)
    for x in (-1, 1):
        for y in (-1, 1): p = Vector((x * .98, y * .98, .1)); d = Vector((x, y, 0)).normalized(); horn(M, p, d * .55 + Vector((0, 0, 1)), 2.5, .2, (-d.x * .11, -d.y * .11, .03), "slag", 18); cyl(M, p, p + d * .1 + Vector((0, 0, .22)), .27, .22, "brass", 12); flames(M, (x * .62, y * .62, 1.5), .13, .34, 9, 4)
    for i in range(6): t = i / 6; w = .5; box(M, (.42 + t * .62, -.42 - t * .62, .52 - t * .46), (w, .16, .1), "obsidian", rz(math.pi / 4), .004, 1.6)
    ball(M, (0, 0, 2.35), .27, "lava", n=20)
    for r, tilt in ((.4, .5), (.47, -.7)):
        rot = Matrix.Rotation(tilt, 3, 'X') @ Matrix.Rotation(tilt * .6, 3, 'Y'); [cyl(M, Vector((0, 0, 2.35)) + rot @ Vector((math.cos(k * .2618) * r, math.sin(k * .2618) * r, 0)), Vector((0, 0, 2.35)) + rot @ Vector((math.cos((k + 1) * .2618) * r, math.sin((k + 1) * .2618) * r, 0)), .032, .032, "brass", 7) for k in range(24)]
    spikes(M, (0, 0), .5, 1.85, 9, .34, .05, .3, "brass"); cracks(M, (0, 0), .49, .6, 1.6, 7, 9, .03, .06)
    for s in (-1, 1): p = Vector((.72, -.72, .5)) + Vector((.707, .707, 0)) * s * .42; brazier(M, (p.x + .28, p.y - .28), .5, 6)
    M.lights += [((0, 0, 2.35), "fire", 30), ((.6, -.6, 1.0), "fire", 10)]; return M
def palace():
    """The Obsidian House: tall black gables, more room and more pride than the quarters."""
    M = Model()
    for x0, x1, y0, y1, h, r in ((-.78, .3, .0, .78, 1.05, .85), (.1, .8, -.62, .12, .78, .66)):
        wall(M, (x0, y0), (x1, y0), 0, h, [(.12, .32, .4, .75), (.45, .62, .4, .75)]); wall(M, (x1, y0), (x1, y1), 0, h, [(.2, .4, .35, .7)]); wall(M, (x1, y1), (x0, y1), 0, h); wall(M, (x0, y1), (x0, y0), 0, h); gable(M, x0, x1, y0, y1, h, r, .12, "roof")
        window(M, (x0 + .22, y0 - .02, .58), 0, .16, .3); window(M, (x0 + .54, y0 - .02, .58), 0, .16, .3); window(M, (x1 + .02, y0 + .3, .52), math.pi / 2, .16, .3)
        for x in (x0, x1):
            for i in range(5): y = y0 + (y1 - y0) * (i + .5) / 5; t = 1 - abs(i - 2) / 2.5; cyl(M, (x, y, h - .05), (x, y, h + r * t), .1, .05, "stone", 8)
    c = (-.6, -.34); rtower(M, c, .3, 0, 1.5, .08, False, [(-1.1, .5, .85), (-.3, 1.0, 1.3)]); cone(M, c, .42, 1.46, .95, "roof"); door(M, (.45, -.66, 0), 0, .26, .52); swap(M, DARK)
    for a in (-2.0, -.6, .8, 2.3): d = Vector((math.cos(a), math.sin(a), 0)); horn(M, Vector((*c, 1.5)) + d * .34, d + Vector((0, 0, .4)), .4, .05, (-d.x * .04, -d.y * .04, .24))
    for x, y, z in ((-.24, .39, 1.95), (.45, -.25, 1.48)): horn(M, (x, y, z), (0, 0, 1), .42, .05, (.02, -.02, 0), "brass"); ball(M, (x, y, z + .06), .06, "brass", n=8)
    brazier(M, (.12, -.82), .3, 5); M.lights += [((-.3, -.3, .6), "fire", 6), ((.95, -.2, .5), "fire", 4)]; return M
def bonewall():
    M = Model(); a = .46
    for p, q in (((-a, -a), (a, -a)), ((a, -a), (a, a)), ((a, a), (-a, a)), ((-a, a), (-a, -a))): wall(M, p, q, 0, .6, th=.1)
    box(M, (0, 0, .3), (.9, .9, .59), "stone", None, tone=.75); swap(M, DARK)
    for x in (-.3, .0, .3):
        for y in (-.3, .3): d = Vector((x * .4, y * .7, 1)).normalized(); horn(M, (x, y, .55), d, .5 + .1 * ((x == 0) == (y > 0)), .07, (0, y * .12, 0), "horn_" if (x == 0) == (y > 0) else "blackiron", 6)
    skull(M, (.12, -.49, .34), .1); cyl(M, (-.3, -.485, .14), (-.05, -.485, .3), .012, .012, "lava", 5); cyl(M, (-.05, -.485, .3), (-.12, -.485, .46), .012, .008, "lava", 5); cyl(M, (.485, -.2, .1), (.485, .05, .28), .012, .012, "lava", 5); cyl(M, (.485, .05, .28), (.485, .2, .48), .012, .008, "lava", 5); return M
def spitter():
    """A stone demon's head on a pillar. Fire waits behind its teeth."""
    M = Model(); rtower(M, (0, 0), .42, 0, 1.15, .25, False); swap(M, DARK); cracks(M, (0, 0), .42, .1, 1.0, 5, 5, .03, .2); f = Vector((.707, -.707, 0)); s_ = Vector((.707, .707, 0))
    for i in range(16): a = i * 2 * math.pi / 16; box(M, (math.cos(a) * .5, math.sin(a) * .5, .1), (.24, .19, .2 + R.uniform(0, .1)), "basalt", rz(a), .02)
    c = Vector((0, 0, 1.5)); ball(M, c, .4, "slag", 1.6, 1, 1, .95, 20); ball(M, c + f * .22 - Vector((0, 0, .08)), .3, "slag", 1.4, 1, 1, .75, 16); ball(M, c + f * .4 - Vector((0, 0, .1)), .17, "lava", 1, 1, 1, .8, 14); flames(M, c + f * .5 - Vector((0, 0, .16)), .08, .16, 6)
    for k in range(6): x = (k - 2.5) * .075; cyl(M, c + f * .52 + s_ * x + Vector((0, 0, .05)), c + f * .56 + s_ * x + Vector((0, 0, -.08)), .032, .003, "bone", 6); cyl(M, c + f * .5 + s_ * x - Vector((0, 0, .27)), c + f * .55 + s_ * x - Vector((0, 0, .15)), .03, .003, "bone", 6)
    for s in (-1, 1): ball(M, c + f * .33 + s_ * s * .17 + Vector((0, 0, .16)), .06, "lava", n=9); horn(M, c + s_ * s * .28 + Vector((0, 0, .2)), s_ * s + Vector((0, 0, .5)), .75, .1, (-s_.x * s * .08, -s_.y * s * .08, .22))
    M.lights.append((tuple(c + f * .75), "fire", 14)); return M
def pyre():
    """A tall claw of iron around a fire that never goes out."""
    M = Model(); rtower(M, (0, 0), .44, 0, 1.5, .3, False, [(-.8, .5, .85)]); swap(M, DARK); cracks(M, (0, 0), .43, .1, 1.4, 6, 8, .03, .2)
    for i in range(16): a = i * 2 * math.pi / 16; box(M, (math.cos(a) * .52, math.sin(a) * .52, .1), (.24, .19, .2 + R.uniform(0, .1)), "basalt", rz(a), .02)
    cyl(M, (0, 0, 1.45), (0, 0, 1.6), .3, .4, "blackiron", 14, 1.2); flames(M, (0, 0, 1.6), .28, .95, 34, 6); ball(M, (0, 0, 1.78), .22, "lava", n=14)
    for k in range(6): a = k * math.pi / 3 + .2; d = Vector((math.cos(a), math.sin(a), 0)); horn(M, d * .38 + Vector((0, 0, 1.45)), d * .7 + Vector((0, 0, 1)), 1.05, .07, (-d.x * .17, -d.y * .17, .05), "blackiron", 11)
    banner(M, (.34, -.34, 1.35), math.pi / 4, .24, .55, "bloodcloth"); M.lights.append(((0, 0, 2.0), "fire", 26)); return M
def obsidianhall():
    """The Ember Court's own main hall: a black keep with a horned gate."""
    M = Model(); a, b = 1.1, .8
    wall(M, (-a, -b), (a, -b), 0, 1.15, [(.85, 1.35, 0, .85)]); wall(M, (a, -b), (a, b), 0, 1.15); wall(M, (a, b), (-a, b), 0, 1.15); wall(M, (-a, b), (-a, -b), 0, 1.15); gable(M, -a, a, -b, b, 1.15, 1.2, .18, "roof")
    for x in (-a, a):
        for i in range(9): y = -b + 2 * b * (i + .5) / 9; t = 1 - abs(i - 4) / 4.5; cyl(M, (x, y, 1.1), (x, y, 1.15 + 1.15 * t), .12, .06, "stone", 8)
    door(M, (0, -b - .05, 0), 0, .5, .82)
    for x in (-.72, .72): window(M, (x, -b - .02, .66), 0, .22, .4)
    for y in (-.38, .38): window(M, (a + .02, y, .66), math.pi / 2, .22, .4)
    for x in (-a, a): c = (x, -b); rtower(M, c, .3, 0, 1.7, .1, False, [(-1.1, 1.0, 1.35)]); cone(M, c, .42, 1.66, .8, "roof")
    swap(M, DARK)
    for s in (-1, 1): horn(M, (s * .36, -b - .16, .82), (s * .8, -.1, .4), .95, .11, (-s * .07, 0, .24), n=12); brazier(M, (s * .52, -b - .42), .42, 7)
    for x in (-a - .1, a + .1): horn(M, (x, 0, 2.3), (1 if x > 0 else -1, 0, .7), .75, .1, (0, 0, .2))
    skull(M, (0, -b - .2, 1.12), .17); banner(M, (-.36, -b - .1, 1.5), 0, .01, .01, "bloodcloth")
    for x in (-.72, .72): banner(M, (x, -b - .12, 1.42), 0, .26, .5, "bloodcloth")
    for y in (-.02, ): banner(M, (a + .12, y, 1.3), math.pi / 2, .3, .8, "bloodcloth")
    M.lights += [((0, -b - .5, .5), "fire", 8), ((a + .4, 0, .6), "fire", 6)]; return M

# ---------- people: known shapes in the court's own cloth, with horns ----------
def horned(M, f, ln=.17, r=.02, out=.045, z=.8, mat="horn_", lean=0, curl=.3):
    P = pose(f); N = Model(); [horn(N, (s * out, .0, z), (s * .9, .12, .45), ln, r, (0, -.03, curl), mat, 7) for s in (-1, 1)]; finish(N, P); marks = M.marks; join(M, N); M.marks = marks; return M
def brandguard(f): return horned(swap(m.fighter(f), {"blue": "bloodcloth", "iron": "blackiron", "gold": "brass"}), f, .16, .02)
def soulblade(f): return horned(swap(m.paladin(f), {"cream": "blackcloth", "silver": "blackiron", "gold": "brass", "holy": "eld"}), f, .24, .024, z=.79)
def cultist(f): return swap(m.warlock(f), {"cloth": "bloodcloth", "eld": "fire"})
def demonlock(f): return horned(swap(m.sorcerer(f), {"crimson": "cloth", "skin": "demonskin", "gold": "brass", "fire": "eld"}), f, .19, .022, z=.785)
def prophet(f): return horned(swap(m.druid(f), {"ranger": "bloodcloth", "hide": "blackcloth", "bone": "brass", "leaf": "fire", "skin": "demonskin", "hair": "dark", "bark": "blackiron", "leather": "brass"}), f, .2, .022, z=.8, mat="brass", curl=.1)

# ---------- beasts ----------
def hellhound(f):
    M = Model(); w, at = frames(f)
    hd, bk, hr = quad(M, dict(h=.46, l=.5, r=.13, leg=.03, step=.14, coat="hellhide", foot="lava", claw=True, neck=(0, -.19, .13), head=.085, hips=.76, hump=.2, tail=[((0, 0, 0), .028), ((0, .12, .04), .02), ((0, .24, .13), .012), ((0, .32, .2), .002)], tufts=90, long=.22), w, at)
    gape = .05 if at in (1, 2) else .016; cyl(M, hd + Vector((0, -.05, 0)), hd + Vector((0, -.2, -.02)), .062, .04, "hellhide", 9, 1.2); cyl(M, hd + Vector((0, -.04, -.045)), hd + Vector((0, -.17, -.06 - gape)), .042, .024, "hellhide", 8, .8); cyl(M, hd + Vector((0, -.05, -.03)), hd + Vector((0, -.16, -.04 - gape * .5)), .032, .02, "lava", 7); eyes(M, hd, hr, "lava", r=.17)
    for s in (-1, 1): horn(M, hd + Vector((s * .045, .02, .055)), (s * .5, .7, .6), .19, .024, (0, 0, .12), n=6)
    e = Vector((0, .3, .4)); q = random.Random(5)
    for k in range(9): y = -.24 + k * .06; h = .15 - abs(k - 3) * .012; z = bk.z + .02 - max(0, k - 4) * .012; horn(M, (q.uniform(-.015, .015), y + (bk.y + .1), z - .04), (0, .45, 1), h + .03, .028, (0, .1, 0), "lava" if k % 2 == 0 else "horn_", 5)
    for s in (-1, 1):
        for k in range(3): y = bk.y - .05 + k * .1; cyl(M, (s * .115, y, bk.z - .1), (s * .125, y + .03, bk.z - .17), .011, .006, "lava", 5)
    return M
def wing(M, sh, s, beat, size, mat="membrane", arm="hellhide", fingers=4, th=.03):
    """A bat wing from the shoulder: arm, wrist, and skin between long fingers."""
    wr = sh + Vector((s * .4, -.1, .18 + .28 * beat)) * size; tips = [sh + Vector(v) * size for v in ((s * 1.08, .0, .14 + .52 * beat), (s * .96, .34, .06 + .38 * beat), (s * .66, .52, .0 + .2 * beat), (s * .34, .5, -.03 + .08 * beat))][:fingers]
    cyl(M, sh, wr, th * size * 1.5, th * size, arm, 8, 1.3); [cyl(M, wr, t, th * size * .65, .003, arm, 6, 1.4) for t in tips]; horn(M, wr, (s * .2, -.8, .6), .13 * size, .02 * size, (0, 0, .1), n=4); edge = tips + [sh + Vector((0, .34 * size, -.03))]
    for a, b in zip(edge, edge[1:]):
        n = 6; last = b is edge[-1]; vs = []
        for j in range(n + 1):
            t = j / n
            for i in range(n + 1): u = i / n; p = (wr.lerp(sh, u) if last else wr).lerp(a.lerp(b, u), t); vs.append(p + (wr - p) * (.24 * t * 4 * u * (1 - u)) - Vector((0, 0, .04 * size * t * 4 * u * (1 - u))))
        M.add(vs, [(j*(n+1)+i, j*(n+1)+i+1, (j+1)*(n+1)+i+1, (j+1)*(n+1)+i) for j in range(n) for i in range(n)], mat, 1.3)
def beats(f): w = (f - 1) * math.pi / 3 if 1 <= f <= 6 else (0 if f == 0 else [.6, 1.6, 3.4, 4.6][f - 7]); return w, math.sin(w), f - 7 if f >= 7 else None
def imp(f):
    """A little devil that never sits still. Throws fire."""
    M = Model(); w, beat, at = beats(f); z = .52 - .03 * beat; ball(M, (0, .0, z), .1, "demonskin", 1, 1, .85, 1.25, 14); ball(M, (0, .02, z - .11), .075, "demonskin", .9, 1, .9, 1, 12); hd = Vector((0, -.04, z + .19)); ball(M, hd, .088, "demonskin", 1.1, 1.05, 1, .95, 14)
    ball(M, hd + Vector((0, -.07, -.02)), .035, "demonskin", 1.2, .8, 1.2, .7, 8); eyes(M, hd, .088, "window", x=.45, z=.18, r=.2); box(M, hd + Vector((0, -.08, -.045)), (.07, .02, .012), "lava", None, tone=1)
    for s in (-1, 1):
        horn(M, hd + Vector((s * .045, 0, .06)), (s * .7, .1, .7), .16, .022, (-s * .05, -.03, .15), n=6); cyl(M, hd + Vector((s * .07, .01, .01)), hd + Vector((s * .17, .05, .05)), .026, .002, "demonskin", 6)
        hip = Vector((s * .05, .03, z - .15)); k = hip + Vector((s * .04, -.06, -.08)); t = k + Vector((0, .08, -.08)); cyl(M, hip, k, .036, .024, "demonskin", 8, .9); cyl(M, k, t, .022, .014, "demonskin", 7, .8); ball(M, t, .02, "dark", 2, 1, 1.4, .7, 7)
        sh = Vector((s * .09, -.01, z + .07)); h = Vector((s * .17, -.13, z - .02)) if at is None else Vector([(s * .16, -.05, z + .12), (s * .13, .02, z + .28), (s * .07, -.26, z + .1), (s * .13, -.18, z + .02)][at]); arm(M, s, sh, h, .021, "demonskin", "demonskin", "demonskin", .24)
        wing(M, Vector((s * .05, .07, z + .06)), s, beat, .5, "membrane", "demonskin", th=.036)
        if s == 1: c = h + Vector((0, -.01, .03)); big = 1.7 if at in (1, 2) else 1; ball(M, c, .03 * big, "lava", n=8); [cyl(M, c, c + Vector((R.uniform(-.02, .02), R.uniform(-.02, .02), .1 * big)), .024 * big, .002, "fire", 6) for _ in range(3)]; M.marks["tip"] = c
    p = Vector((0, .09, z - .13))
    for k in range(6): q = p + Vector((.02 * math.sin(w + k), .045, .02 * k - .02)); cyl(M, p, q, .018 - .002 * k, .016 - .002 * k, "demonskin", 6, .9); p = q
    cyl(M, p, p + Vector((0, .05, .05)), .032, .002, "dark", 4, 2); return M
def wyvern(f):
    """Two legs, a long neck, and a tail with a sting. Spits fire from above."""
    M = Model(); w, beat, at = beats(f); z = .58 - .05 * beat; pull = 0 if at is None else [.08, .13, -.12, -.05][at]; up = 0 if at is None else [.05, .1, -.05, 0][at]
    trunk(M, [((0, -.22, z + .06), .115), ((0, 0, z + .02), .135), ((0, .22, z), .095), ((0, .4, z + .0), .055)], "hellhide")
    neck = [(Vector((0, -.24, z + .08)), .09), (Vector((0, -.38 + pull * .3, z + .19 + up * .5)), .066), (Vector((0, -.46 + pull * .7, z + .31 + up)), .054), (Vector((0, -.56 + pull, z + .36 + up)), .05)]
    for (a, ra), (b, rb) in zip(neck, neck[1:]): cyl(M, a, b, ra, rb, "hellhide", 12, 1.2); ball(M, b, rb, "hellhide", 1.2, n=10); cyl(M, a - Vector((0, .02, ra * .35)), b - Vector((0, .02, rb * .35)), ra * .78, rb * .78, "membrane", 10)
    tail = [Vector((.05 * math.sin(w - k * .7) * k, .4 + k * .15, z + .0 + .035 * k * k * .5)) for k in range(6)]
    for k, (a, b) in enumerate(zip(tail, tail[1:])): cyl(M, a, b, .055 - .009 * k, .047 - .009 * k, "hellhide", 9, 1.1); ball(M, b, .047 - .009 * k, "hellhide", 1.1, n=8)
    e = tail[-1]; ball(M, e, .036, "fiend", 1, 1, 1.3, 1, 9); horn(M, e + Vector((0, .02, .02)), (0, .5, .8), .16, .026, (0, -.12, .02), "lava", 5)
    for k in range(9): t = k / 8; y = -.2 + t * .62; horn(M, (0, y, z + .16 - .11 * t * t), (0, .5, 1), .11 - .05 * t, .022, (0, .1, 0), "horn_", 4)
    h = neck[-1][0]; gape = .07 if at in (1, 2) else .012; ball(M, h + Vector((0, -.03, .01)), .062, "hellhide", 1.3, 1, 1.2, .9, 12); cyl(M, h + Vector((0, -.06, .012)), h + Vector((0, -.22, -.005)), .046, .024, "hellhide", 9, 1.3); cyl(M, h + Vector((0, -.05, -.03)), h + Vector((0, -.19, -.028 - gape)), .034, .016, "fiend", 8); eyes(M, h, .06, "lava", x=.72, z=.5, y=-.8, r=.2)
    for s in (-1, 1):
        horn(M, h + Vector((s * .035, .02, .04)), (s * .35, .9, .4), .22, .02, (0, 0, .1), n=6); wing(M, Vector((s * .09, -.12, z + .1)), s, beat, .86)
        p = Vector((s * .08, .18, z - .04)); k = p + Vector((s * .05, -.05 + pull * .6, -.14)); t = k + Vector((0, .05 + pull, -.12)); cyl(M, p, k, .055, .032, "hellhide", 9); cyl(M, k, t, .03, .019, "hellhide", 8); [cyl(M, t, t + Vector(((c - 1) * .035, -.06, -.03)), .014, .002, "horn_", 5) for c in range(3)]
    M.marks["tip"] = h + Vector((0, -.24, -.03))
    if at in (1, 2): ball(M, h + Vector((0, -.16, -.03)), .035, "fire", n=9)
    return M
def colossus(f):
    """A walking mountain of slag with the horns of a bull and fire under its skin."""
    M, P = Model(), pose(f); P["lean"] += .1; q = random.Random(3)
    for s in (-1, 1): leg(M, s, P, .4, .066, "slag", "basalt", "obsidian", .1); fy, fz = P["feet"][s]; ball(M, (s * .1, fy, .1 + fz), .07, "basalt", 1.5, 1, 1.1, .9, 9)
    lathe(M, [(.12, .34), (.14, .42), (.185, .53), (.2, .62), (.12, .72), (.04, .75)], "slag", 5, .08, squash=.78, tone=1.5); lathe(M, [(.17, .24), (.15, .34), (.135, .43)], "blackcloth", 7, .22, squash=.85); lathe(M, [(.142, .41), (.145, .455)], "brass", squash=.82); skull(M, (0, -.125, .43), .034)
    for k in range(34): a = q.uniform(0, 6.3); z = q.uniform(.5, .72); r = .19 - abs(z - .6) * .5; p = Vector((math.cos(a) * r, math.sin(a) * r * .8, z)); ball(M, p, q.uniform(.03, .055), "basalt", q.uniform(1.0, 1.8), 1, 1, .8, 6)
    for a0 in (-1.95, -1.45, -1.05, -2.3): a = a0; z = .47; [(cyl(M, (math.cos(a) * .19, math.sin(a) * .155, z), (math.cos(a + d) * .195, math.sin(a + d) * .16, z + .065), .013, .01, "lava", 5)) for d in (.1,)]; cyl(M, (math.cos(a + .1) * .195, math.sin(a + .1) * .16, z + .065), (math.cos(a - .05) * .2, math.sin(a - .05) * .162, z + .15), .012, .006, "lava", 5)
    ball(M, (0, -.12, .6), .05, "lava", 1, 1.1, .7, 1.2, 10); ball(M, (0, -.05, .77), .078, "slag", 1.5, 1, 1.1, .95, 14); cyl(M, (0, -.1, .765), (0, -.19, .735), .055, .042, "slag", 9, 1.7); box(M, (0, -.19, .715), (.06, .03, .014), "lava", None, tone=1)
    for s in (-1, 1): ball(M, (s * .035, -.115, .8), .014, "lava", n=7); horn(M, (s * .06, -.02, .815), (s, -.05, .12), .36, .038, (-s * .06, -.07, .24), n=10); ball(M, (s * .2, 0, .67), .085, "basalt", 1.5, 1, 1, .9, 10); horn(M, (s * .22, 0, .73), (s * .5, 0, 1), .13, .03, (0, 0, .05), "obsidian", 4)
    at, sw = P["at"], P["sw"]; hs = {1: (.27, -.12 + .12 * sw, .25), -1: (-.27, -.12 - .12 * sw, .25)} if at is None else [{1: (.26, .02, .72), -1: (-.26, .02, .72)}, {1: (.14, .02, 1.0), -1: (-.14, .02, 1.0)}, {1: (.1, -.36, .3), -1: (-.1, -.36, .3)}, {1: (.2, -.26, .24), -1: (-.2, -.26, .24)}][at]
    for s in (-1, 1): h = Vector(hs[s]); arm(M, s, (s * .2, 0, .65), h, .058, "slag", "basalt", "basalt", .5); ball(M, h, .078, "basalt", 1.4, 1, 1, 1, 9); ball(M, h + Vector((0, -.03, .02)), .056, "lava", 1, 1, 1, .8, 8)
    return finish(M, P)
def fiend(f, full):
    """f 0-3: one step of its crawl. A greedy demon with a barrel belly; what it eats glows through its skin."""
    M = Model(); w = f * math.pi / 2; belly = 1.12 if full else .92
    hd, bk, hr = quad(M, dict(h=.5, l=.52, r=.225 * belly, leg=.05, step=.12, coat="fiend", foot="dark", claw=True, neck=(0, -.2, .04), head=.13, hips=.95, hump=.35, tail=[((0, 0, 0), .05), ((0, .14, -.06), .032), ((.0, .28, .0), .016), ((0, .36, .08), .002)], tufts=0), w, None)
    # the mouth goes almost around its head
    ball(M, hd + Vector((0, -.05, -.05)), .125, "fiend", .8, 1.1, 1.05, .6, 14); ball(M, hd + Vector((0, -.09, -.02)), .1, "lava" if full else "dark", 1, 1.15, .8, .42, 12)
    for k in range(9): a = (k - 4) * .3; p = hd + Vector((math.sin(a) * .125, -.06 - math.cos(a) * .1, -.055)); cyl(M, p, p + Vector((0, -.004, .06)), .015, .002, "bone", 5); cyl(M, p + Vector((0, 0, .085)), p + Vector((0, 0, .035)), .013, .002, "bone", 5)
    eyes(M, hd, .13, "lava", x=.45, z=.62, y=-.6, r=.14)
    for s in (-1, 1): horn(M, hd + Vector((s * .075, .02, .09)), (s * .8, .1, .5), .3, .036, (-s * .02, -.08, .16), n=8); cyl(M, hd + Vector((s * .11, .03, .02)), hd + Vector((s * .22, .09, .04)), .035, .003, "fiend", 6)
    q = random.Random(7)
    for k in range(8): horn(M, (0, bk.y - .14 + k * .075, bk.z - .03 - max(0, k - 4) * .02), (0, .4, 1), .12, .03, (0, .08, 0), "obsidian", 4)
    for k in range(26 if full else 7):
        a = q.uniform(-.3, 3.4); y = bk.y + q.uniform(-.12, .34); r = .222 * belly; p = Vector((math.cos(a) * r * .95, y, bk.z - r + math.sin(a) * r)); ball(M, p, q.uniform(.022, .05) if full else .016, "lava", 1, 1, 1, .8, 7)
    if full:
        for k in range(16): a = q.uniform(.4, 2.7); y = bk.y + q.uniform(-.1, .3); r = .225 * belly; ball(M, (math.cos(a) * r * .95, y, bk.z - r + math.sin(a) * r), .035, "nugget", 1.2, 1, 1, .8, 6)
    else: [ball(M, hd + Vector((x, -.17, -.06)), .025, "nugget", 1.1, n=6) for x in (-.05, .04)]
    return M

PEOPLE = ("brandguard", "soulblade", "cultist", "demonlock", "prophet")
for k_ in PEOPLE + ("hellhound", "imp", "wyvern", "colossus", "fiend"): setattr(m, k_, globals()[k_])
m.TIP_LIGHT.update(soulblade="eld", cultist="fire", demonlock="eld", prophet="fire", imp="fire")
BUILDINGS = {"three": [("furnace", furnace, .98), ("sanctum", sanctum, .92), ("obsidian", obsidianhall, .95)],
    "two": [("quarters", quarters, .95), ("brandyard", brandyard, .97), ("pit", pit, .93), ("pact", pact, .95), ("brandforge", brandforge, .92), ("spire", spire, .95), ("palace", palace, .95)],
    "one": [("bonewall", bonewall, 1.0), ("spitter", spitter, .82), ("pyre", pyre, .78)]}
