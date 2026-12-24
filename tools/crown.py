"""The Crown's buildings and beasts, and the hoards on the map. Same rules as models.py."""
import models as m
from models import *

for n_, c_ in dict(royal="1b3670", limestone="9a9282", hound="6a4c30", bearfur="3f2a1a", oxhide="8a6a44", mammoth="4a2d1b", feather="8a6a3a", plume="cfc6b4", horn="4a4238").items():
    MAT[n_] = material(n_, c_, .9, 0, 22, .6, .45, moss=False)
MAT["blueroof"] = material("blueroof", "1c3154", .7, 0, 8, .6, .5, moss=LOOK == "snow")
MAT["leafgold"] = material("leafgold", "d9a032", .3, 1, 10, .35, .25, moss=False)
MAT["sun"] = glow("sun", "ffb43a", 4)

# ---------- buildings ----------
def rays(M, c, r, n=12, face=None):
    """A golden sun, flat against whatever faces this way."""
    c = Vector(c); rot = face or Matrix.Identity(3); ball(M, c, r * .5, "sun", n=14)
    for k in range(n): a = k * 2 * math.pi / n; d = rot @ Vector((math.cos(a), 0, math.sin(a))); cyl(M, c + d * r * .5, c + d * r * (1.25 if k % 2 else .95), r * .13, r * .01, "leafgold", 5)
def vault():
    """A round temple with a golden dome. Gold spills out between the pillars."""
    M = Model()
    for i, r in enumerate((1.36, 1.24, 1.12)):
        n = 26 - i * 2
        for k in range(n): a = k * 2 * math.pi / n; box(M, (math.cos(a) * (r - .12), math.sin(a) * (r - .12), .05 + i * .1), (.3, 2 * math.pi * r / n - .012, .11), "stone", rz(a), .008)
        cyl(M, (0, 0, 0), (0, 0, .09 + i * .1), r - .15, r - .15, "limestone", 30, .8)
    rtower(M, (0, 0), .66, .3, 1.25, 0, False)
    for a in (-1.35, -.25): d = Vector((math.cos(a), math.sin(a), 0)); box(M, d * .66 + Vector((0, 0, .68)), (.1, .36, .76), "sun", rz(a), tone=1); M.lights.append((tuple(d * 1.0 + Vector((0, 0, .6))), "holy", 7))
    for k in range(10):
        a = k * math.pi / 5 + .1; p = Vector((math.cos(a) * .98, math.sin(a) * .98, .3)); cyl(M, p, p + Vector((0, 0, .95)), .09, .075, "limestone", 12, 1.1); box(M, p + Vector((0, 0, .04)), (.24, .24, .09), "limestone", rz(a), .004, 1.05); box(M, p + Vector((0, 0, .97)), (.24, .24, .08), "leafgold", rz(a), tone=1)
    for z, r, mat in ((1.3, 1.1, "limestone"), (1.4, 1.16, "limestone")): cyl(M, (0, 0, z - .05), (0, 0, z + .05), r, r, mat, 36, 1.0)
    prof = [(1.04 * math.cos(t), 1.44 + .86 * math.sin(t)) for t in [i * math.pi / 24 for i in range(12)]] + [(.05, 2.31)]
    lathe(M, prof, "leafgold", n=48, squash=1)
    for k in range(12): a = k * math.pi / 6; [cyl(M, (math.cos(a) * p[0] * 1.01, math.sin(a) * p[0] * 1.01, p[1]), (math.cos(a) * q[0] * 1.01, math.sin(a) * q[0] * 1.01, q[1]), .025, .025, "gold", 5, .7) for p, q in zip(prof, prof[1:])]
    cyl(M, (0, 0, 2.28), (0, 0, 2.5), .07, .04, "leafgold", 8); rays(M, (0, 0, 2.68), .24, 12, rz(math.pi / 4))
    q = random.Random(5)
    for x, y, n in ((.72, -1.1, 60), (1.18, -.62, 40), (-.5, -1.22, 26)):
        for _ in range(n): d = q.random() * .3; t = q.random() * 6.3; p = Vector((x + math.cos(t) * d, y + math.sin(t) * d, .1 + (.3 - d) * .7)); up = Vector((q.uniform(-.6, .6), q.uniform(-.6, .6), 1)).normalized(); cyl(M, p, p + up * .02, .05, .05, "nugget", 9, q.uniform(.8, 1.4))
    M.lights.append(((0, 0, 2.68), "holy", 8)); return M
def chapel():
    M = Model(); a, b = .8, .46
    wall(M, (-a, -b), (a, -b), 0, .95, [(.3, .5, .35, .8), (.7, .9, .35, .8), (1.1, 1.3, .35, .8)], .13); wall(M, (a, -b), (a, b), 0, .95, [], .13); wall(M, (a, b), (-a, b), 0, .95, [], .13); wall(M, (-a, b), (-a, -b), 0, .95, [], .13)
    for x in (-.4, 0, .4): box(M, (x, -b + .01, .58), (.18, .12, .44), "sun", None, tone=1); box(M, (x, -b - .06, .58), (.02, .03, .44), "iron", None, tone=1); box(M, (x, -b - .06, .33), (.28, .1, .05), "stone", None, .004)
    gable(M, -a, a, -b, b, .95, .72, .14, "blueroof")
    for i in range(6):
        w = 2 * b * (1 - i / 6) - .06; box(M, (a + .01, 0, 1.0 + i * .115), (.13, w, .11), "stone", None, .006)
    door(M, (a + .05, 0, 0), math.pi / 2, .34, .62); rays(M, (a + .1, 0, 1.12), .15, 10, rz(math.pi / 2))
    for x in (-a, -.2, .2, a): box(M, (x, -b - .08, .3), (.13, .16, .6), "stone", None, .01)
    c = (-a + .12, b - .05); rtower(M, c, .3, 0, 1.9, .06, False, [(-1.1, 1.35, 1.7), (-.2, 1.35, 1.7)]); cone(M, c, .42, 1.88, .85, "blueroof"); rays(M, (*c, 2.86), .13, 8, rz(math.pi / 4))
    M.lights += [((0, -b - .3, .5), "holy", 6), ((a + .4, 0, .5), "holy", 4)]; return M
def forge():
    M = Model(); a, b = .8, .62
    wall(M, (-a, b), (a, b), 0, 1.0); wall(M, (-a, -b), (-a, b), 0, 1.0)
    for x, y in ((a, -b), (a, b), (-a, -b), (.05, -b)): timber(M, (x, y, 0), (x, y, 1.02), .12)
    for y in (-b, b): timber(M, (-a, y, 1.0), (a, y, 1.0), .1)
    gable(M, -a, a, -b, b, 1.02, .62, .16, "blueroof")
    c = (-.38, .12); rtower(M, c, .34, 0, 2.05, .3, False); cyl(M, (*c, 2.0), (*c, 2.12), .16, .16, "ember", 12)
    box(M, (c[0] + .12, c[1] - .33, .36), (.34, .1, .34), "ember", None, tone=1); box(M, (c[0] + .33, c[1] - .1, .36), (.08, .26, .34), "ember", None, tone=1)
    cyl(M, (.32, -.38, 0), (.32, -.38, .26), .13, .12, "log", 10); box(M, (.32, -.38, .33), (.34, .13, .1), "iron", None, tone=.7); cyl(M, (.48, -.38, .34), (.62, -.38, .35), .05, .008, "iron", 6, .7); box(M, (.28, -.38, .4), (.16, .04, .025), "ember", None, tone=1)
    cyl(M, (.62, .12, 0), (.62, .12, .3), .16, .16, "log", 12); cyl(M, (.62, .12, .28), (.62, .12, .31), .14, .14, "mana", 12, .4)
    for i in range(4): x = .3 + i * .15; cyl(M, (x, -b - .22, 0), (x, -b - .06, .62), .013, .013, "wood", 6); box(M, (x, -b - .05, .66), (.06, .015, .2), "silver", None, tone=1.2)
    for i in range(3): ball(M, (-.62 + i * .19, -b - .16, .16), .15, "blue", 1, 1, .3, 1.15, 12); ball(M, (-.62 + i * .19, -b - .21, .16), .05, "leafgold", 1, 1, .5, 1, 8)
    M.lights += [((c[0] + .3, c[1] - .55, .4), "fire", 12), ((*c, 2.3), "fire", 5)]; return M
def menagerie():
    """A yard behind a strong fence, with stalls at the back."""
    M = Model(); a = .92
    logs(M, [(-a, -a), (-.1, -a)], .5, .055, .1); logs(M, [(.42, -a), (a, -a), (a, a), (-a, a), (-a, -a)], .5, .055, .1)
    for x in (-.1, .42): cyl(M, (x, -a, 0), (x, -a, 1.1), .06, .05, "log", 8); skull(M, (x, -a - .05, .98), .08)
    timber(M, (-.2, -a, 1.08), (.52, -a, 1.08), .08); banner(M, (.16, -a - .03, 1.05), 0, .26, .4)
    wall(M, (-.8, .74), (.8, .74), 0, .8, th=.12); 
    for x in (-.8, -.27, .27, .8): timber(M, (x, .12, 0), (x, .12, .72), .08); wall(M, (x, .15), (x, .74), 0, .5, th=.1)
    gable(M, -.8, .8, .08, .78, .74, .42, .1, "straw"); box(M, (0, .45, .35), (1.5, .4, .6), "dark", None, tone=1)
    q = random.Random(3)
    for x, y in ((-.55, .02), (.05, .0), (.58, .05)): thatch(M, (x, y), .16, 0, .12, 260)
    for x, y in ((-.55, -.5), (.1, -.35), (.55, -.55)): cyl(M, (x - .1, y, .04), (x + .12, y + .05, .05), .018, .018, "bone", 6); [ball(M, (x + d, y + .02, .05), .03, "bone", n=7) for d in (-.1, .13)]
    cyl(M, (-.6, -.3, 0), (-.6, -.3, .16), .17, .19, "log", 12); cyl(M, (-.6, -.3, .14), (-.6, -.3, .165), .15, .15, "mana", 12, .35)
    torch(M, (.62, -a - .1, .42)); cyl(M, (.62, -a - .1, 0), (.62, -a - .1, .44), .025, .025, "log", 6); return M
def roost():
    """A tower with a nest on a wide platform, where griffins land."""
    M = Model(); rtower(M, (0, 0), .5, 0, 1.75, .16, False, [(-1.0, .5, .85), (-.3, 1.05, 1.4)]); door(M, (.36, -.4, 0), .75, .28, .52)
    for k in range(10): a = k * math.pi / 5; timber(M, (math.cos(a) * .36, math.sin(a) * .36, 1.25), (math.cos(a) * .82, math.sin(a) * .82, 1.72), .07)
    for i in range(11): y = -.8 + i * .16; w = math.sqrt(max(.02, .86 ** 2 - y * y)); box(M, (0, y, 1.78), (2 * w, .148, .06), "wood", None, .006)
    q = random.Random(8)
    for i in range(420): a = q.random() * 6.3; r = q.uniform(.36, .56); t = a + 1.3 + q.uniform(-.4, .4); p = Vector((math.cos(a) * r - .12, math.sin(a) * r + .12, 1.84 + q.random() * .2)); d = Vector((math.cos(t), math.sin(t), q.uniform(-.25, .25))) * .2; cyl(M, p - d, p + d, .012, .008, q.choice(("log", "straw", "straw")), 4, q.uniform(.6, 1.5))
    for x, y in ((-.2, .1), (-.02, .2), (-.1, .02)): ball(M, (x, y, 1.93), .09, "plume", q.uniform(.9, 1.2), 1, 1, 1.3, 12)
    for a in (-1.9, .35): p = Vector((math.cos(a) * .78, math.sin(a) * .78, 1.8)); cyl(M, p, p + Vector((0, 0, .75)), .035, .028, "log", 7); banner(M, (p.x, p.y, 2.52), .35, .28, .5)
    timber(M, (.5, -.75, 2.0), (.86, -.3, 2.0), .06); timber(M, (.55, -.7, 1.8), (.55, -.7, 2.0), .06); timber(M, (.8, -.36, 1.8), (.8, -.36, 2.0), .06)
    torch(M, (.62, -.5, .5)); cyl(M, (.62, -.5, 0), (.62, -.5, .52), .025, .025, "log", 6); return M
def citadel():
    M = Model(); a = .98
    wall(M, (-a, -a), (a, -a), 0, 1.15, [(.74, 1.22, 0, .75)]); wall(M, (a, -a), (a, a), 0, 1.15); wall(M, (a, a), (-a, a), 0, 1.15); wall(M, (-a, a), (-a, -a), 0, 1.15)
    box(M, (0, 0, .5), (2 * a - .1, 2 * a - .1, 1.1), "stone", None, tone=.6); door(M, (0, -a - .05, 0), 0, .46, .74)
    for k in range(6):
        t = -a + .2 + k * .32; box(M, (t, -a, 1.24), (.17, .2, .2), "stone", None, .008); box(M, (a, t, 1.24), (.2, .17, .2), "stone", None, .008)
    for x, y in ((-a, -a), (a, -a), (a, a), (-a, a)): rtower(M, (x, y), .36, 0, 1.75, .05, False, [(-1.1, 1.1, 1.42), (-.35, 1.1, 1.42)]); cone(M, (x, y), .48, 1.72, .8, "blueroof"); cyl(M, (x, y, 2.45), (x, y, 2.66), .03, .004, "leafgold", 6)
    rtower(M, (0, 0), .62, 1.0, 2.55, .05, True, [(-1.3, 1.55, 1.95), (-.25, 1.55, 1.95), (-.8, 2.05, 2.4)]); cone(M, (0, 0), .58, 2.6, 1.0, "blueroof"); rays(M, (0, 0, 3.72), .2, 12, rz(math.pi / 4))
    for x in (-.48, .48): banner(M, (x, -a - .1, 1.08), 0, .28, .66, "royal")
    for y in (-.4, .3): banner(M, (a + .1, y, 1.08), math.pi / 2, .28, .66, "royal")
    rays(M, (0, -a - .1, 1.0), .14, 10); 
    for x in (-.36, .36): torch(M, (x, -a - .22, .5))
    M.lights += [((.6, -.75, 1.9), "holy", 6), ((0, 0, 3.72), "holy", 8)]; return M
def manor():
    M = Model(); cottage(M, (-.12, .3), .72, .46, 1.12, .62, 0, "blueroof"); cottage(M, (.46, -.4), .42, .34, .85, .5, -math.pi / 2, "blueroof")
    for x in (-.55, -.2, .2): window(M, (x, -.18, .82), 0, .14, .2)
    c = (-.62, -.12); rtower(M, c, .27, 0, 1.55, .04, False, [(-1.2, .9, 1.2)]); cone(M, c, .38, 1.52, .7, "blueroof"); cyl(M, (*c, 2.18), (*c, 2.36), .025, .004, "leafgold", 6)
    for i in range(9): ball(M, (-.85 + i * .12, -.78, .07), .085, "needle", R.uniform(1.0, 1.7), 1, 1, 1, 8)
    M.lights.append(((-.1, -.4, .7), "fire", 5)); return M
def rampart():
    """One cell of wall. Neighbours touch, so any row of them reads as one wall."""
    M = Model(); a = .46
    for p, q in (((-a, -a), (a, -a)), ((a, -a), (a, a)), ((a, a), (-a, a)), ((-a, a), (-a, -a))): wall(M, p, q, 0, .78, th=.1)
    box(M, (0, 0, .39), (.9, .9, .77), "stone", None, tone=.75)
    for x in (-1, 1):
        for y in (-1, 1): box(M, (x * .29, y * .37, .88), (.28, .2, .22), "stone", None, .012); box(M, (x * .4, y * .27, .86), (.16, .22, .18), "stone", None, .012)
    return M
def suntower():
    M = Model(); rtower(M, (0, 0), .46, 0, 1.75, .2, True, [(-.8, .7, 1.05)])
    for i in range(18): a = i * 2 * math.pi / 18; box(M, (math.cos(a) * .54, math.sin(a) * .54, .1), (.22, .18, .2 + R.uniform(0, .1)), "limestone", rz(a), .015)
    for k in range(4): a = k * math.pi / 2 + math.pi / 4; p = Vector((math.cos(a) * .3, math.sin(a) * .3, 1.75)); q_ = Vector((math.cos(a) * .2, math.sin(a) * .2, 2.35)); cyl(M, p, q_, .05, .03, "leafgold", 7)
    rays(M, (0, 0, 2.55), .36, 16, rz(math.pi / 4)); ball(M, (0, 0, 2.55), .2, "sun", n=16); banner(M, (.36, -.36, 1.5), math.pi / 4, .24, .6, "royal")
    M.lights.append(((0, 0, 2.55), "holy", 18)); return M
def hoard(n, seed):
    """What is left of a dragon's treasure: gold grown out of the ground, coins, and now and then its bones."""
    M = gold(max(3, int(n * .55)), seed); q = random.Random(seed + 40)
    for i in range(n * 3):
        d = .44 * math.sqrt(q.random()); t = q.random() * 6.3; up = Vector((q.uniform(-.5, .5), q.uniform(-.5, .5), 1)).normalized(); p = Vector((math.cos(t) * d, math.sin(t) * d, .02 + (.44 - d) * .3 * (n > 14)))
        cyl(M, p, p + up * .018, .045, .045, "leafgold" if q.random() < .5 else "nugget", 10, q.uniform(.7, 1.4))
    if seed == 1: cyl(M, (.2, -.12, .06), (.2, -.12, .16), .012, .02, "leafgold", 8); lathe(M, [(.02, .16), (.06, .2), (.065, .27), (.055, .27)], "leafgold", n=14, c=(.2, -.12), squash=1)
    if seed == 2:
        skull(M, (-.2, -.24, .17), .12)
        for k in range(4): a = Vector((.05 + k * .1, .16 - k * .03, .05)); b = a + Vector((.0, -.05, .3 - k * .03)); c = b + Vector((.02, -.17, -.06)); cyl(M, a, b, .022, .017, "bone", 6); cyl(M, b, c, .017, .003, "bone", 6)
    return M

# ---------- beasts ----------
def trunk(M, pts, mat, n=20, steps=6):
    """One smooth skin through round sections, closed with a dome at either end."""
    P = [Vector(p) for p, _ in pts]; Q = [q for _, q in pts]; rings = []; at = lambda L, i: L[max(0, min(len(L) - 1, i))]
    f, b = P[0] - P[1], P[-1] - P[-2]; f.normalize(); b.normalize()
    for k in range(1, 6): a = k * math.pi / 12; rings.append((P[0] + f * Q[0] * math.cos(a), Q[0] * math.sin(a)))
    for i in range(len(P) - 1):
        for k in range(steps):
            t = k / steps; h = lambda L: .5 * (2 * at(L, i) + (at(L, i + 1) - at(L, i - 1)) * t + (2 * at(L, i - 1) - 5 * at(L, i) + 4 * at(L, i + 1) - at(L, i + 2)) * t * t + (3 * at(L, i) - at(L, i - 1) - 3 * at(L, i + 1) + at(L, i + 2)) * t ** 3); rings.append((h(P), h(Q)))
    for k in range(6, 0, -1): a = k * math.pi / 12; rings.append((P[-1] + b * Q[-1] * math.cos(a), Q[-1] * math.sin(a)))
    vs = [(c.x + math.cos(j * 2 * math.pi / n) * r * .95, c.y, c.z + math.sin(j * 2 * math.pi / n) * r) for c, r in rings for j in range(n)]; m_ = len(rings)
    M.add(vs, [(k*n+j, k*n+(j+1)%n, (k+1)*n+(j+1)%n, (k+1)*n+j) for k in range(m_ - 1) for j in range(n)] + [tuple(range(n)), tuple((m_-1)*n+j for j in range(n))[::-1]], mat, 1)
def quad(M, S, w, at, load=False):
    """A beast on four legs, facing -y. w: phase of the walk or None, at: 0-3 through an attack or None. Returns its head and the middle of its back."""
    H, L, r, lg = S["h"], S["l"], S["r"], S["leg"]; bob = -.02 * H * abs(math.sin(w)) if w is not None else 0
    dy = 0 if at is None else [.05, .08, -.2, -.08][at] * S.get("lunge", 1); up = 0 if at is None else [.03, .12, .0, .0][at] * S.get("rear", 1)
    z = H - r * .55 + bob; coat = S["coat"]; pts = [((0, -L * .5 + dy, z + up + r * S.get("hump", .1)), r * 1.0), ((0, -L * .2 + dy * .6, z + up * .6 + r * S.get("hump", .1) * .6), r * .98), ((0, L * .15 + dy * .3, z), r * .9), ((0, L * .46, z + r * S.get("rump", 0)), r * S.get("hips", .85))]
    trunk(M, pts, coat)
    # legs: diagonal pairs move together
    for i, (s, y) in enumerate(((-1, -L * .44), (1, -L * .44), (1, L * .44), (-1, L * .44))):
        front = y < 0; ph = (w or 0) + (0 if i % 2 else math.pi); st = S["step"] if w is not None else 0; fy = y + st * math.sin(ph) + (dy * 1.0 if front else 0); fz = (max(0, math.cos(ph)) * st * .5 if w is not None else 0) + (up * 1.7 if front and at in (0, 1) else 0)
        h = Vector((s * r * .62, y + (dy if front else 0), z + (up if front else 0) - r * .1)); foot = Vector((s * r * .66, fy, .05 * lg / .05 + fz)); k = bend(h, foot, (h - foot).length * 1.06 + .01, (0, -1 if front else 1, 0)); tn = .9 if front else .82
        ball(M, h, lg * 2.0, coat, tn, .85, 1.15, 1.25, 12); cyl(M, h, k, lg * 1.75, lg * 1.05, coat, 10, tn); ball(M, k, lg * 1.05, coat, tn, n=10); cyl(M, k, foot, lg * 1.02, lg * .8, S.get("shin", coat), 10, tn)
        ball(M, foot + Vector((0, -lg * .45, -lg * .3)), lg * 1.1, S["foot"], 1, 1, 1.35, .75, 10)
        if S.get("claw"): [cyl(M, foot + Vector((e * lg * .5, -lg * 1.5, -lg * .4)), foot + Vector((e * lg * .55, -lg * 2.2, -lg * .8)), lg * .2, .002, "bone", 5) for e in (-1, 0, 1)]
    nod = 0 if w is None else .03 * H * math.sin(w * 2); t = [0, 0, 0, 0] if at is None else S.get("strike", [(.04, .06), (.06, .12), (-.16, -.06), (-.06, -.02)])[at] + (0, 0); c = Vector(pts[0][0]); n = Vector(S["neck"]); hd = c + n + Vector((0, t[0] * S.get("reach", 1), t[1] * S.get("reach", 1) + nod)); hr = S["head"]
    cyl(M, c + Vector((0, 0, r * .15)), hd, r * .74, hr * 1.0, coat, 14); ball(M, hd, hr, coat, 1, .95, 1.1, 1, 16)
    e = Vector(pts[-1][0]) + Vector((0, r * .7, r * .3)); sway = .06 * math.sin(w or 0)
    for (a, ra), (b, rb) in zip(S["tail"], S["tail"][1:]): cyl(M, e + Vector((sway * a[1] * 4, a[1], a[2])), e + Vector((sway * b[1] * 4, b[1], b[2])), ra, rb, S.get("tailcoat", coat), 7, .85)
    q = random.Random(9)   # tufts along the body, all lying backwards
    for k in range(S.get("tufts", 0)):
        u = q.random() * .999 * 3; i = int(u); f = u - i; (a, ra), (b, rb) = pts[i], pts[i + 1]; p = Vector(a).lerp(Vector(b), f); rr = ra + (rb - ra) * f; an = q.uniform(-.5, math.pi + .5) if not S.get("shag") else q.uniform(-1.1, math.pi + 1.1); d = Vector((math.cos(an), 0, math.sin(an))); g = rr * S.get("long", .2)
        cyl(M, p + d * rr * .93, p + d * (rr + g * .25) + Vector((0, g, -g * (1.1 if S.get("shag") else .3))), g * .3, .002, coat, 4, q.uniform(.7, 1.45))
    return hd, Vector(pts[1][0]) + Vector((0, 0, pts[1][1])), hr
def frames(f): return ((f - 1) * math.pi / 3 if 1 <= f <= 6 else None), (f - 7 if f >= 7 else None)
def eyes(M, hd, hr, mat="window", y=-.75, x=.55, z=.32, r=.13): [ball(M, hd + Vector((s * hr * x, hr * y, hr * z)), hr * r, mat, n=6) for s in (-1, 1)]
def collar(M, hd, hr, body, mat="royal"): d = (body - hd).normalized(); c = hd + d * hr * 1.15; cyl(M, c - d * hr * .22, c + d * hr * .22, hr * 1.12, hr * 1.2, mat, 16, 1.1); ball(M, c + Vector((0, -hr * .95, -hr * .75)), hr * .22, "leafgold", n=8)
def hound(f):
    M = Model(); w, at = frames(f)
    hd, bk, hr = quad(M, dict(h=.42, l=.46, r=.115, leg=.026, step=.13, coat="hound", foot="hound", neck=(0, -.17, .15), head=.075, hips=.78, tail=[((0, 0, 0), .026), ((0, .1, .06), .022), ((0, .2, .15), .006)], tufts=130, long=.22), w, at)
    gape = .035 if at in (1, 2) else .008; cyl(M, hd + Vector((0, -.05, -.005)), hd + Vector((0, -.17, -.025)), .052, .034, "hound", 9, 1.1); cyl(M, hd + Vector((0, -.04, -.035)), hd + Vector((0, -.15, -.05 - gape)), .034, .02, "hound", 8, .7); ball(M, hd + Vector((0, -.175, -.015)), .018, "dark", n=7); eyes(M, hd, hr)
    for s in (-1, 1): cyl(M, hd + Vector((s * .042, .02, .045)), hd + Vector((s * .058, .035, .14)), .026, .003, "hound", 6, .7)
    collar(M, hd, hr, bk); return M
def bear(f):
    """Plates of iron over a big brown bear."""
    M = Model(); w, at = frames(f)
    hd, bk, hr = quad(M, dict(h=.56, l=.6, r=.215, leg=.056, step=.12, coat="bearfur", foot="bearfur", claw=True, neck=(0, -.25, .03), head=.115, hips=1.0, hump=.22, lunge=.8, rear=1.3, tail=[((0, 0, 0), .04), ((0, .05, -.02), .01)], tufts=420, long=.2), w, at)
    gape = .05 if at in (1, 2) else .008; cyl(M, hd + Vector((0, -.07, -.02)), hd + Vector((0, -.19, -.045)), .072, .048, "hound", 10, 1); cyl(M, hd + Vector((0, -.06, -.06)), hd + Vector((0, -.17, -.075 - gape)), .05, .032, "bearfur", 8, .7); ball(M, hd + Vector((0, -.2, -.03)), .024, "dark", n=8); eyes(M, hd, hr, "dark", r=.1)
    for s in (-1, 1): ball(M, hd + Vector((s * .08, .02, .095)), .035, "bearfur", .9, 1, .5, 1, 10)
    # armour: overlapping bands over back and shoulders, a plate on the brow
    for k in range(5):
        y = bk.y - .16 + k * .13; rr = .228 - .006 * abs(k - 1); n = 12; z0 = bk.z - .215 + (.02 if k < 2 else -.0)
        for i in range(n): a = .12 + i * (math.pi - .24) / (n - 1); box(M, (math.cos(a) * rr * .97, y, z0 + math.sin(a) * rr), (.02, .15, rr * .27), "iron", Matrix.Rotation(-a, 3, 'Y') , .002, 1.0 + .25 * (k % 2))
        cyl(M, (0, y - .06, z0 + rr + .005), (0, y - .06, z0 + rr + .055), .02, .002, "leafgold", 6)
    box(M, hd + Vector((0, -.06, .1)), (.1, .13, .025), "iron", Matrix.Rotation(.35, 3, 'X'), .002, 1.2); collar(M, hd, hr * 1.12, bk); return M
def mammothbeast(f):
    M = Model(); w, at = frames(f)
    hd, bk, hr = quad(M, dict(h=.8, l=.66, r=.3, leg=.082, step=.1, coat="mammoth", foot="horn", neck=(0, -.3, .16), head=.19, hips=.82, hump=.12, rump=-.12, lunge=.7, rear=.8, tail=[((0, 0, 0), .025), ((0, .06, -.22), .012)], tufts=900, long=.32, shag=True), w, at)
    ball(M, hd + Vector((0, .03, .15)), .13, "mammoth", 1.2, 1, 1, .9, 12); eyes(M, hd, hr, "dark", x=.72, z=.1, r=.07); sw = .05 * math.sin(w or 0); lift = 0 if at is None else [.12, .34, -.02, 0][at]
    tr = [hd + Vector(v) for v in ((0, -.14, -.03), (sw, -.25, -.16 + lift * .3), (sw * 1.5, -.28 - lift * .3, -.32 + lift * .8), (sw, -.33 - lift * .4, -.44 + lift * 1.3))]
    for (a, b, ra) in zip(tr, tr[1:], (.075, .056, .042)): cyl(M, a, b, ra, ra * .76, "mammoth", 10, .85); ball(M, b, ra * .76, "mammoth", .85, n=8)
    for s in (-1, 1):
        M.add([hd + Vector(v) for v in ((s * .14, 0, .1), (s * .32, .08, .08), (s * .31, .1, -.12), (s * .15, .03, -.1))], [(0, 1, 2, 3)], "mammoth", .9)
        p = hd + Vector((s * .1, -.13, -.1)); d = Vector((s * .35, -.75, -.55)).normalized()
        for i in range(9): q = p + d * .085; cyl(M, p, q, .036 * (1 - i / 10), .036 * (1 - (i + 1) / 10) + .002, "bone", 9, 1.1); p = q; d = (d + Vector((-s * .1, -.02, .2))).normalized()
    # a war saddle with blue cloth and golden trim
    z = bk.z - .3
    for i in range(13): a = -.25 + i * (math.pi + .5) / 12; box(M, (math.cos(a) * .325, bk.y + .16, z + math.sin(a) * .32), (.018, .34, .1), "royal", Matrix.Rotation(-a, 3, 'Y'), 0, 1); [box(M, (math.cos(a) * .332, bk.y + .16 + e * .17, z + math.sin(a) * .327), (.02, .03, .1), "leafgold", Matrix.Rotation(-a, 3, 'Y'), 0, 1) for e in (-1, 1)]
    box(M, (0, bk.y + .16, bk.z + .06), (.3, .32, .05), "wood", None, 0, 1)
    for x in (-1, 1): box(M, (x * .15, bk.y + .16, bk.z + .14), (.025, .32, .14), "wood", None, 0, 1.1); box(M, (0, bk.y + .16 + x * .15, bk.z + .14), (.3, .025, .14), "wood", None, 0, 1.1)
    return M
def aurochs(f, full):
    """f 0-3: one step of the walk. On its back a shrine that fills with gold and light."""
    M = Model(); hd, bk, hr = quad(M, dict(h=.62, l=.68, r=.215, leg=.045, step=.1, coat="oxhide", foot="dark", neck=(0, -.27, .05), head=.105, hips=.9, hump=.4, tail=[((0, 0, 0), .02), ((0, .04, -.2), .012), ((0, .05, -.27), .03)], tufts=260, long=.16), f * math.pi / 2, None)
    cyl(M, hd + Vector((0, -.06, -.02)), hd + Vector((0, -.2, -.1)), .082, .056, "oxhide", 10, .9); ball(M, hd + Vector((0, -.2, -.1)), .056, "dark", 3, n=10); eyes(M, hd, hr, "dark", x=.75, z=.15, r=.1); ball(M, hd + Vector((0, -.03, .09)), .06, "hair", 1.5, 1.1, .8, .7, 10)
    for s in (-1, 1):
        ps = [hd + Vector(v) for v in ((s * .06, .0, .08), (s * .2, -.01, .11), (s * .3, -.07, .2), (s * .29, -.13, .32))]
        for k, (a, b) in enumerate(zip(ps, ps[1:])): cyl(M, a, b, (.038, .031, .021)[k], (.031, .021, .002)[k], "leafgold" if k == 2 else "bone", 9, 1.1); ball(M, b, (.031, .021, .002)[k], "bone", n=8)
        cyl(M, hd + Vector((s * .08, .03, .03)), hd + Vector((s * .18, .06, .0)), .025, .008, "oxhide", 6, .8)
    collar(M, hd, hr * 1.25, bk); z = bk.z - .215
    for i in range(13): a = -.1 + i * (math.pi + .2) / 12; box(M, (math.cos(a) * .24, bk.y + .2, z + math.sin(a) * .228), (.016, .36, .068), "royal", Matrix.Rotation(-a, 3, 'Y'), 0, 1); [box(M, (math.cos(a) * .247, bk.y + .2 + e * .18, z + math.sin(a) * .234), (.018, .03, .068), "leafgold", Matrix.Rotation(-a, 3, 'Y'), 0, 1) for e in (-1, 1)]
    b = Vector((0, bk.y + .2, bk.z - .015)); box(M, b + Vector((0, 0, .04)), (.28, .34, .05), "wood", None, 0, 1.1)
    for x in (-1, 1):
        for y in (-1, 1): cyl(M, b + Vector((x * .11, y * .14, .06)), b + Vector((x * .11, y * .14, .3)), .016, .014, "leafgold", 7)
    M.add([b + Vector(v) for v in ((-.17, -.2, .3), (.17, -.2, .3), (.17, .2, .3), (-.17, .2, .3), (0, 0, .45))], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], "blueroof", 1.2); ball(M, b + Vector((0, 0, .46)), .03, "leafgold", n=8)
    if full:
        q = random.Random(2)
        for _ in range(50): x, y = q.uniform(-.1, .1), q.uniform(-.14, .14); ball(M, b + Vector((x, y, .08 + q.random() * .06)), q.uniform(.02, .04), "nugget", q.uniform(.8, 1.4), 1, 1, .8, 6)
        ball(M, b + Vector((0, 0, .2)), .075, "sun", n=12)
    return M
def griffin(f):
    """Always in the air: beats its wings in frames 0-6 and strikes with its claws in 7-10."""
    M = Model(); w = (f - 1) * math.pi / 3 if 1 <= f <= 6 else (0 if f == 0 else [.6, 1.6, 3.4, 4.6][f - 7]); at = f - 7 if f >= 7 else None; beat = math.sin(w); z = .5 - .04 * beat
    pts = [((0, -.24, z + .05), .13), ((0, 0, z + .02), .135), ((0, .26, z), .11)]
    trunk(M, pts, "feather")
    pit = 0 if at is None else [.05, .08, -.1, -.03][at]; hd = Vector((0, -.42 + pit, z + .22)); cyl(M, (0, -.26, z + .08), hd, .115, .075, "plume", 14); ball(M, hd, .085, "plume", 1, .95, 1.1, 1, 14)
    q = random.Random(4)
    for k in range(90): t = q.random(); a = q.random() * 6.3; p = Vector((0, -.26, z + .08)).lerp(hd, t); r = .115 - .035 * t; d = Vector((math.cos(a), 0, math.sin(a))); cyl(M, p + d * r * .9, p + d * r * 1.15 + Vector((0, .07, -.04)), .022, .002, "plume", 4, q.uniform(.75, 1.3))
    cyl(M, hd + Vector((0, -.06, 0)), hd + Vector((0, -.16, -.015)), .045, .026, "leafgold", 8); cyl(M, hd + Vector((0, -.15, -.012)), hd + Vector((0, -.17, -.07)), .026, .003, "leafgold", 7); eyes(M, hd, .085, "dark", x=.62, z=.3)
    for s in (-1, 1):
        cyl(M, hd + Vector((s * .04, .02, .06)), hd + Vector((s * .06, .06, .15)), .02, .002, "feather", 5)
        fl = 0 if at is None else [.0, .05, -.18, -.08][at]; p = Vector((s * .08, -.24, z - .03)); k = p + Vector((s * .03, -.05 + fl * .5, -.14)); c = k + Vector((0, -.05 + fl, -.1 - fl * .4)); cyl(M, p, k, .04, .026, "plume", 8); cyl(M, k, c, .022, .018, "leafgold", 7); [cyl(M, c, c + Vector(((e - 1) * .03, -.06, -.04)), .012, .002, "dark", 5) for e in range(3)]
        p = Vector((s * .08, .27, z - .03)); k = p + Vector((s * .03, .02, -.13)); c = k + Vector((0, .12, -.08)); cyl(M, p, k, .058, .034, "feather", 8, .9); cyl(M, k, c, .03, .02, "feather", 7, .9); ball(M, c, .03, "feather", .8, n=8)
        # wings: an arm, then long feathers fanned out from it
        sh = Vector((s * .09, -.12, z + .1)); wr = sh + Vector((s * .34, -.06, .1 + .24 * beat)); tp = wr + Vector((s * .3, .06, .02 + .26 * beat)); cyl(M, sh, wr, .045, .034, "feather", 8, 1.2); cyl(M, wr, tp, .034, .012, "feather", 8, 1.2); n = 15
        for i in range(n):
            t = i / (n - 1); o = sh.lerp(wr, t * 2) if t < .5 else wr.lerp(tp, t * 2 - 1); ln = .26 + .26 * math.sin(t * math.pi * .8); d = Vector((s * (.05 + .95 * t ** 2), 1 - .75 * t ** 2, .28 * beat * t - .06)).normalized(); e = o + d * ln; sd = d.cross(Vector((0, 0, 1))).normalized() * .056
            for u, ma, tn in ((Vector((0, 0, 0)), "feather" if i % 2 else "plume", 1.15 - .3 * (i % 2)),): M.add([o - sd * .6 + u, o + sd * .6 + u, e + sd + u, e + d * .05 + u, e - sd + u], [(0, 1, 2, 3, 4)], ma, tn * 1.2)
            e2 = o + d * ln * .5 + Vector((0, 0, .012)); M.add([o - sd * .7, o + sd * .7, e2 + sd, e2 - sd], [(0, 1, 2, 3)], "feather", 1.1 + .25 * (i % 2))
    t0 = Vector((0, .35, z)); t1 = Vector((.04 * math.cos(w), .55, z - .02)); t2 = Vector((.08 * math.cos(w), .7, z + .08)); cyl(M, t0, t1, .025, .018, "feather", 7); cyl(M, t1, t2, .018, .014, "feather", 7); ball(M, t2, .045, "bearfur", 1, 1, 1.4, 1, 9)
    lathe(M, [(.1, 0), (.1, .001)], "feather", n=3, c=(0, 0)) if False else None
    return M

for k_ in ("hound", "bear", "griffin", "aurochs"): setattr(m, k_, globals()[k_])
m.mammoth = mammothbeast
BUILDINGS = {"three": [("vault", vault, .98), ("citadel", citadel, .98)], "two": [("chapel", chapel, .97), ("forge", forge, .97), ("menagerie", menagerie, .95), ("roost", roost, .92), ("manor", manor, .95)], "one": [("wall", rampart, 1.0), ("suntower", suntower, .8)]}
