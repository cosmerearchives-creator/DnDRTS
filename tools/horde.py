"""The goblins' buildings and beasts: mud, crooked logs, stolen gold and far too many bombs. Same rules as models.py."""
import models as m
from models import *
from crown import trunk, quad, frames, eyes
from ember import horn, flames, wing, beats

SNOW = LOOK == "snow"
MAT.update(mud=material("mud", "5b4630", .95, 0, 6, .9, .55, moss=SNOW), mudpale=material("mudpale", "7a6243", .95, 0, 9, .8, .5, moss=SNOW), earth=material("earth", "33261a", 1, 0, 7, 1, .7, moss=False), gobcloth=material("gobcloth", "54701f", .92, 0, 22, .5, .45, moss=False), patch=material("patch", "8a4a1c", .92, 0, 20, .5, .4, moss=False),
    rust=material("rust", "7b4526", .65, .6, 12, .7, .7, moss=False), scrap=material("scrap", "4c4a48", .45, .8, 14, .5, .6, moss=False), bombskin=material("bombskin", "1a1b20", .35, .8, 12, .3, .4, moss=False), mangy=material("mangy", "4d4a35", .9, 0, 15, .7, .6, moss=False), batskin=material("batskin", "33262c", .85, 0, 16, .6, .5, moss=False), batwing=material("batwing", "5c3440", .7, 0, 9, .5, .5, moss=False),
    spark=glow("spark", "ffc040", 7), lamp=glow("lamp", "ff8a24", 1.1), gobeye=glow("gobeye", "d8ff30", 4))
for k_ in ("spark", "lamp", "gobeye"): MAT[k_].cycles.emission_sampling = 'NONE'
F, S_, U = Vector((.707, -.707, 0)), Vector((.707, .707, 0)), Vector((0, 0, 1))   # toward the camera, to its right, up

def mound(M, c, r, h, mat="mud", folds=7, amp=.06, tone=1.): lathe(M, [(r, 0), (r * 1.02, h * .22), (r * .93, h * .5), (r * .72, h * .76), (r * .4, h * .94), (.02, h)], mat, folds, amp, n=48, c=c, tone=tone, squash=1)
def hole(M, p, d, w, h, lit=True):
    """A round goblin door: a ring of crooked logs around the dark, with a little light far inside."""
    p = Vector(p); d = Vector(d).normalized(); s = Vector((-d.y, d.x, 0)); n = 12; at = lambda a, k, o: p + s * math.cos(a) * w * k + U * (h * .46 + math.sin(a) * h * .54 * k) + d * o; A = [k * 2 * math.pi / n for k in range(n)]
    M.add([at(a, 1, .03) for a in A], [tuple(range(n))], "dark", 1); M.add([at(a, 1, .03) for a in A], [tuple(range(n))[::-1]], "dark", 1)
    if lit: ball(M, p + d * .05 + U * h * .34, w * .3, "lamp", n=8)
    for k in range(n): cyl(M, at(A[k], 1.04, .05), at(A[(k + 1) % n], 1.08, .05), .05, .044, "log", 7, R.uniform(.7, 1.4))
    if lit: M.lights.append((tuple(p + d * .3 + U * h * .5), "fire", 4))
def pole(M, a, b, r=.045, mat="log"): cyl(M, a, b, r, r * .8, mat, 7, R.uniform(.7, 1.3))
def stakes(M, pts, h=.5, r=.045, out=None):
    for x, y in pts: d = (Vector((x, y, 0)).normalized() if out else Vector()) * .18 + Vector((R.uniform(-.05, .05), R.uniform(-.05, .05), 0)); k = h * R.uniform(.8, 1.2); a = Vector((x, y, 0)); b = a + d + U * k; cyl(M, a, b, r, r * .85, "log", 7, R.uniform(.6, 1.3)); cyl(M, b, b + d * .3 + U * r * 3, r * .85, .003, "log", 7, 1.7)
def bigbomb(M, c, r, lit=True):
    c = Vector(c); ball(M, c, r, "bombskin", 1.3, n=20); cyl(M, c + U * r * .85, c + U * r * 1.2, r * .32, r * .32, "scrap", 10, 1.3); p = c + U * r * 1.18
    for k in range(4): q = p + Vector((r * .16, -r * .05, r * (.2 - .04 * k))); cyl(M, p, q, r * .07, r * .07, "straw", 5, 1.4); p = q
    if lit: ball(M, p, r * .17, "spark", n=8)
def rag(M, p, ang, w, h, mat="gobcloth"): banner(M, p, ang, w, h, mat); q = Vector(p) + rz(ang) @ Vector((0, -.06, -h * .42)); ball(M, q + rz(ang) @ Vector((0, -.015, 0)), w * .24, "bone", 1, 1, .3, .9, 10); [ball(M, q + rz(ang) @ Vector((s * w * .1, -.05, .01)), w * .06, "dark", n=6) for s in (-1, 1)]
def torchpole(M, x, y, h=.75): pole(M, (x, y, 0), (x + .02, y, h), .03); lathe(M, [(.03, h - .03), (.08, h + .05), (.07, h + .06)], "rust", n=10, c=(x + .02, y), squash=1); flames(M, (x + .02, y, h + .04), .06, .2, 8, int(x * 50 + y * 9) + 99); M.lights.append(((x, y, h + .25), "fire", 6))
def patches(M, c, r, h, n, seed=1):
    q = random.Random(seed)
    for _ in range(n): a = q.uniform(-2.1, .6); z = q.uniform(.15, .6) * h; rr = r * math.sqrt(max(.1, 1 - (z / h) ** 2)) * 1.0; box(M, (c[0] + math.cos(a) * rr, c[1] + math.sin(a) * rr, z), (.03, q.uniform(.14, .24), q.uniform(.12, .2)), q.choice(("hide", "patch", "gobcloth", "log")), rz(a) @ Matrix.Rotation(-.5 * z / h, 3, 'Y') @ Matrix.Rotation(q.uniform(-.4, .4), 3, 'X'), .004)
def chimney(M, a, b, r=.09): a, b = Vector(a), Vector(b); k = a.lerp(b, .55) + Vector((.07, .02, 0)); cyl(M, a, k, r, r * .9, "rust", 10); cyl(M, k, b, r * .9, r * .8, "rust", 10, 1.3); cyl(M, b, b + U * .05, r * 1.15, r * 1.15, "scrap", 10); cyl(M, b + U * .04, b + U * .06, r * .8, r * .8, "lamp", 10)

# ---------- buildings ----------
def warren():
    """Three mounds with holes in them. Nobody knows how many goblins live inside."""
    M = Model()
    for c, r, h in (((-.3, .32), .58, .98), ((.44, .36), .4, .62), ((-.12, -.42), .46, .66)): mound(M, c, r, h); patches(M, c, r, h, 5, int(r * 100))
    hole(M, Vector((-.12, -.42, .02)) + F * .44, F, .2, .42); hole(M, Vector((.44, .36, .04)) + Vector((.3, -.24, 0)), (.8, -.6, 0), .15, .32); hole(M, Vector((-.3, .32, .34)) + F * .5, F + U * .2, .15, .3)
    thatch(M, (-.3, .32), .44, .78, .42, 2600); chimney(M, (.44, .42, .5), (.5, .44, .98), .07); tusk(M, (-.42, -.7, 0), (-.3, -.3, 1), .5, .05); tusk(M, (.32, -.56, 0), (.3, -.3, 1), .5, .05)
    stakes(M, [(.55 + i * .09, -.52 + i * .12) for i in range(4)], .34, .035); rag(M, (-.62, -.42, .82), .2, .2, .34); pole(M, (-.62, -.4, 0), (-.62, -.4, .92), .03); M.lights.append(((.3, -.8, .4), "fire", 4)); return M
def greatwarren():
    """The hill that grew: three storeys of holes, planks and stolen shutters."""
    M = Model(); mound(M, (0, .08), .88, 1.05, folds=9); mound(M, (-.1, .2), .62, 1.62, "mudpale", 6); mound(M, (.46, -.34), .4, .72); patches(M, (0, .08), .88, 1.05, 12, 3); patches(M, (-.1, .2), .62, 1.6, 7, 8)
    hole(M, Vector((-.12, -.12, .02)) + F * .72 - S_ * .2, F, .24, .5); hole(M, Vector((.46, -.34, .02)) + F * .38, F, .16, .34); hole(M, Vector((-.1, .2, .74)) + F * .5, F, .17, .34); hole(M, Vector((-.1, .2, .62)) + S_ * .56, S_ + F * .3, .14, .28); hole(M, Vector((-.55, -.2, .4)) + F * .2, F - S_ * .5, .13, .28)
    for k in range(9): a = -2.2 + k * .33; p = Vector((-.1 + math.cos(a) * .74, .2 + math.sin(a) * .74, .72)); box(M, p, (.3, .22, .03), "log", rz(a), .01); pole(M, p - U * .3, p, .025); pole(M, p + Vector((math.cos(a), math.sin(a), 0)) * .13, p + Vector((math.cos(a), math.sin(a), 0)) * .13 + U * .2, .018)
    thatch(M, (-.1, .2), .46, 1.4, .55, 3200); chimney(M, (.42, .42, .6), (.5, .46, 1.4), .09)
    for s in (-1, 1): tusk(M, F * .78 - S_ * .2 + S_ * s * .36, S_ * s * .5 + U, .85, .075)
    rag(M, (.3, -.5, 1.02), math.pi / 4, .22, .36); torchpole(M, .02, -.88, .5); torchpole(M, .88, .1, .5); return M
def warcamp():
    """A tent of stitched hides inside a ring of stakes, a fire, and weapons nobody cleaned."""
    M = Model(); c = Vector((-.22, .24, 0)); n = 10; top = c + U * 1.3
    for k in range(n):
        a, b = k * 2 * math.pi / n, (k + 1) * 2 * math.pi / n; p, q = c + Vector((math.cos(a), math.sin(a), 0)) * .62, c + Vector((math.cos(b), math.sin(b), 0)) * .62; mid = (p + q) / 2 * .5 + top * .5 - Vector((math.cos((a + b) / 2), math.sin((a + b) / 2), 0)) * .05
        M.add([p, q, top, mid], [(0, 1, 3), (1, 2, 3), (2, 0, 3)], ("hide", "tan", "patch", "hide", "gobcloth")[k % 5], R.uniform(.8, 1.2)); pole(M, p * 1.0, top + (top - p) * .16, .028)
    hole(M, c + F * .52, F + U * .5, .17, .46); skull(M, c + F * .46 + U * .62, .1); [tusk(M, c + F * .56 + S_ * s * .24, S_ * s * .4 + U, .55, .05) for s in (-1, 1)]
    stakes(M, [(math.cos(a) * .9, math.sin(a) * .9) for a in [.25 + k * .2 for k in range(20)]], .5, .05, True)
    f = Vector((.38, -.42, 0)); [ball(M, f + Vector((math.cos(k * .7) * .17, math.sin(k * .7) * .17, .02)), .05, "rock", R.uniform(.7, 1.1), n=7) for k in range(9)]; [pole(M, f + Vector((math.cos(k * 2.1) * .14, math.sin(k * 2.1) * .14, 0)), f + U * .16, .03) for k in range(3)]; flames(M, f, .1, .36, 14, 5)
    for i in range(4): x = -.72 + i * .15; pole(M, (x, -.6, 0), (x + .04, -.46, .66), .014); box(M, (x + .045, -.45, .7), (.1, .02, .14), "rust" if i % 2 else "scrap", rz(.3), .01)
    pole(M, (.74, .3, 0), (.74, .3, 1.15), .04); rag(M, (.74, .27, 1.05), .3, .34, .55); M.lights.append(((.38, -.45, .4), "fire", 14)); return M
def kennel():
    """A ring of logs and ribs. Something is chewing in there."""
    M = Model(); pts = lambda a0, a1, n: [(math.cos(a0 + (a1 - a0) * k / n) * .88, math.sin(a0 + (a1 - a0) * k / n) * .88) for k in range(n + 1)]
    logs(M, pts(-.35, 3.9, 14), .5, .06, .16); logs(M, pts(4.1, 5.05, 4), .32, .05, .12); cyl(M, (0, 0, 0), (0, 0, .03), .84, .84, "earth", 30)
    c = Vector((-.32, .3, 0)); mound(M, (c.x, c.y), .42, .62, "mudpale", 5); hole(M, c + F * .36, F, .17, .36, False); [ball(M, c + F * .42 + S_ * s * .06 + U * .17, .022, "gobeye", n=6) for s in (-1, 1)]
    for k in range(5): p = c + F * (.3 - k * .16); [horn(M, p + S_ * s * (.42 - .03 * k) , S_ * s * .5 + U, .85, .04, tuple(-S_ * s * .24 + U * .02), "bone", 9) for s in (-1, 1)]
    skull(M, c + F * .4 + U * .72, .13); [horn(M, c + F * .36 + S_ * s * .1 + U * .78, S_ * s + U * .4, .3, .035, (0, 0, .25), "bone", 7) for s in (-1, 1)]
    q = random.Random(3)
    for _ in range(9): a = q.random() * 6.3; d = q.uniform(.1, .5); p = Vector((.25 + math.cos(a) * d * .8, -.25 + math.sin(a) * d * .8, .05)); v = Vector((q.uniform(-.1, .1), q.uniform(-.1, .1), 0)); m.bones(M, p - v, p + v, .016)
    pole(M, (.3, .3, 0), (.3, .3, .55), .05); [ball(M, Vector((.3, .3, .4)).lerp(Vector((.44, -.1, .05)), k / 9) - U * .12 * math.sin(k / 9 * math.pi), .022, "rust", n=6) for k in range(10)]
    lathe(M, [(.05, .02), (.13, .06), (.15, .13), (.13, .13)], "rust", n=14, c=(-.1, -.5), squash=1); ball(M, (-.1, -.5, .11), .1, "red", 1, 1, 1, .4, 10); torchpole(M, .66, -.62, .62); return M
def loot():
    """A mountain of other people's gold under a patched sail, brought in by witches."""
    M = Model(); q = random.Random(8); mound(M, (0, .1), .88, .5, "earth", 6)
    for k in range(620): a = q.random() * 6.3; d = .94 * math.sqrt(q.random()); z = .62 * (1 - (d / .98) ** 1.6) + .05; p = Vector((math.cos(a) * d, .1 + math.sin(a) * d, z)); v = Vector((q.uniform(-.6, .6), q.uniform(-.6, .6), 1)).normalized(); r = q.uniform(.035, .065); cyl(M, p, p + v * .022, r, r, "nugget" if k % 4 else "leafgold", 9, q.uniform(.6, 1.35))
    for x, y, a in ((.62, -.5, .5), (-.5, -.62, -.3), (.86, .3, 1.3)):   # chests
        b = rz(a); p = Vector((x, y, 0)); box(M, p + U * .13, (.36, .24, .24), "wood", b, .008); [box(M, p + b @ Vector((e, 0, .13)), (.04, .26, .26), "rust", b, .003) for e in (-.13, .13)]; box(M, p + b @ Vector((0, .13, .34)), (.36, .05, .22), "wood", b @ Matrix.Rotation(-.35, 3, 'X'), .008); [ball(M, p + b @ Vector((q.uniform(-.14, .14), q.uniform(-.08, .08), .26)), .04, "nugget", q.uniform(.8, 1.3), n=7) for _ in range(12)]
    for k in range(5): p = Vector((q.uniform(-.4, .4), q.uniform(-.3, .3), .55)); cyl(M, p, p + Vector((q.uniform(-.25, .25), q.uniform(-.25, .1), .4)), .02, .016, "leafgold", 6); ball(M, p + U * .03, .07, "leafgold", n=9)
    P = [Vector((-1.02, -.3, 0)), Vector((-.6, 1.1, 0)), Vector((.95, .85, 0))]; T = [P[0] + U * 1.15, P[1] + U * 1.85, P[2] + U * 1.4]   # the sail
    for a, b in zip(P, T): pole(M, a, b + U * .14, .06)
    n = 9; g = lambda i, j: T[1].lerp(T[0], i / n).lerp(T[2].lerp(T[0] * .35 + T[2] * .35 + F * .1 + U * .42, i / n), j / n) - U * .22 * math.sin(i / n * math.pi) * math.sin(j / n * math.pi); vs = [g(i, j) for i in range(n + 1) for j in range(n + 1)]
    for i in range(n):
        for j in range(n): c = [i*(n+1)+j, i*(n+1)+j+1, (i+1)*(n+1)+j+1, (i+1)*(n+1)+j]; w = [vs[k] for k in c]; M.add(w + [v - U * .015 for v in w], [(0, 1, 2, 3), (7, 6, 5, 4)], ("gobcloth", "patch", "hide", "gobcloth")[(i // 3 * 2 + j // 3 * 3) % 4], R.uniform(.85, 1.15))
    for s in (-1, 1): tusk(M, F * 1.02 + S_ * s * .5, S_ * s * .5 + U + F * .2, 1.0, .09)
    skull(M, tuple(F * 1.0 + U * .16), .16); torchpole(M, .12, -1.12, .7); torchpole(M, 1.12, -.14, .7); M.lights += [((.3, -.5, 1.0), "holy", 16)]; return M
def bombshop():
    """A crooked shed with a very large bomb on its roof. The neighbours have moved away."""
    M = Model(); a, b = .56, .5; o = Vector((-.2, .24, 0))
    for x0, y0, x1, y1 in ((-a, -b, a, -b), (a, -b, a, b), (a, b, -a, b), (-a, b, -a, -b)):
        n = 7
        for k in range(n): t = (k + .5) / n; p = o + Vector((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 0)); h = .78 * R.uniform(.92, 1.08); box(M, p + U * h / 2, ((abs(x1 - x0) or .05 * n) / n - .008, (abs(y1 - y0) or .05 * n) / n - .008, h), "wood", rz(R.uniform(-.04, .04)), .008, R.uniform(.6, 1.4))
    gable(M, o.x - a, o.x + a, o.y - b, o.y + b, .76, .4, .13, "log"); door(M, o + Vector((-.18, -b - .03, 0)), 0, .3, .52); window(M, o + Vector((a + .03, 0, .45)), math.pi / 2, .22, .22); box(M, o + Vector((.28, -b - .05, .42)), (.26, .03, .2), "patch", Matrix.Rotation(.2, 3, 'Y'), .004)
    c = o + Vector((.02, -.02, 1.38)); bigbomb(M, c, .33); [cyl(M, c + Vector((math.cos(k * .7) * .335, math.sin(k * .7) * .335, 0)), c + Vector((math.cos(k * .7 + .7) * .335, math.sin(k * .7 + .7) * .335, 0)), .025, .025, "rust", 6) for k in range(9)]
    f = F; [ball(M, c + f * .27 + S_ * s * .1 + U * .1, .06, "bone", 1.2, 1, 1, .8, 8) for s in (-1, 1)]; box(M, c + f * .31 - U * .07, (.2, .04, .05), "bone", rz(math.pi / 4), .004)
    chimney(M, (-.72, .5, .5), (-.7, .52, 1.55), .1)
    for x, y, r in ((.52, -.5, .15), (.8, -.32, .14), (.72, -.62, .13), (.68, -.46, .13)): bigbomb(M, (x, y, r if (x, y) != (.68, -.46) else .33), r, x == .68)
    for x, y in ((.7, .18), (.76, .46), (.5, .72)): cyl(M, (x, y, 0), (x, y, .19), .12, .145, "wood", 12); cyl(M, (x, y, .19), (x, y, .38), .145, .12, "wood", 12); [cyl(M, (x, y, z), (x, y, z + .03), .148, .148, "rust", 12) for z in (.07, .28)]; ball(M, (x, y, .37), .1, "dark", 3, 1, 1, .4, 8)
    box(M, (-.3, -.66, .2), (.5, .24, .05), "wood", None, .006); [pole(M, (x, y, 0), (x, y, .2), .025) for x in (-.5, -.1) for y in (-.74, -.58)]; bigbomb(M, (-.4, -.66, .3), .08); [cyl(M, (-.24 + i * .1, -.66, .22), (-.24 + i * .1, -.66, .36), .03, .03, "patch", 8) for i in range(3)]
    M.lights += [((.75, -.6, .7), "fire", 8), ((-.1, .2, 1.95), "fire", 7), ((-.3, -.6, .5), "fire", 3)]; return M
def batroost():
    """A dead tree wrapped in planks and cages. They sleep upside down in it."""
    M = Model(); q = random.Random(4); T = [Vector(v) for v in ((0, .05, 0), (.06, .02, .5), (-.05, .08, 1.0), (.04, .02, 1.5), (-.02, .05, 1.95))]
    for i, (a, b) in enumerate(zip(T, T[1:])): cyl(M, a, b, .26 - .045 * i, .215 - .045 * i, "bark", 12, 1.5); ball(M, b, .215 - .045 * i, "bark", 1.5, n=10)
    for k in range(7): a = k * .9; cyl(M, (math.cos(a) * .2, .05 + math.sin(a) * .2, .16), (math.cos(a) * .62, .05 + math.sin(a) * .62, -.02), .09, .03, "bark", 8, 1.3)
    ends = []
    for a, z, l in ((-.2, 1.0, .72), (-1.5, 1.25, .7), (1.2, 1.3, .66), (2.6, 1.05, .74), (.5, 1.75, .62), (-2.3, 1.72, .6), (-.9, 1.85, .55)):
        p = Vector((0, .05, z)); d = Vector((math.cos(a), math.sin(a), .22))
        for k in range(5): e = p + d * l / 5; cyl(M, p, e, .075 * (1 - k * .16), .075 * (1 - (k + 1) * .16), "bark", 7, 1.4); p = e; d = (d + Vector((q.uniform(-.2, .2), q.uniform(-.2, .2), .1))).normalized(); ends.append(e.copy())
    for i, e in enumerate(ends):
        if i % 5 in (2, 4): w = q.uniform(.8, 1.1); ball(M, e - U * .15 * w, .062 * w, "batskin", 1.3, 1, .8, 1.5, 9); ball(M, e - U * .27 * w, .04 * w, "batskin", 1.6, n=8); [cyl(M, e - U * .28 * w + S_ * s * .02, e - U * .34 * w + S_ * s * .05, .018, .002, "batskin", 5) for s in (-1, 1)]; [M.add([e - U * .05, e - U * .26 * w + S_ * s * .02 + F * .05, e - U * .2 * w + S_ * s * .11], [(0, 1, 2), (2, 1, 0)], "batwing", 1.2) for s in (-1, 1)]; [ball(M, e - U * .285 * w + F * .035 + S_ * s * .016, .009, "gobeye", n=5) for s in (-1, 1)]
    for z, r in ((.62, .55), ): [box(M, (math.cos(k * .52) * r * .72, .05 + math.sin(k * .52) * r * .72, z), (r * .6, .27, .03), "log", rz(k * .52), .008) for k in range(12)]; [pole(M, (math.cos(k * 1.05) * .2, .05 + math.sin(k * 1.05) * .2, .3), (math.cos(k * 1.05) * r * .95, .05 + math.sin(k * 1.05) * r * .95, z), .028) for k in range(6)]
    hole(M, Vector((0, .05, .04)) + F * .24, F, .14, .34); c = Vector((.62, -.5, 0)); [pole(M, c + Vector((math.cos(k * .785) * .17, math.sin(k * .785) * .17, 0)), c + Vector((math.cos(k * .785) * .13, math.sin(k * .785) * .13, .42)), .013, "rust") for k in range(8)]; cyl(M, c + U * .42, c + U * .46, .16, .12, "rust", 10); ball(M, c + U * .13, .08, "batskin", 1.4, n=9)
    thatch(M, (-.02, .05), .34, 1.95, .34, 1500); torchpole(M, -.4, -.66, .55); rag(M, (.1, -.27, .98), .3, .22, .4); return M
def throne():
    """Galra's Throne: a seat of tusks and stolen swords on a hill of bones, with an awning fit for a queen."""
    M = Model(); q = random.Random(6)
    for i, r in enumerate((1.2, .98, .76)): lathe(M, [(r, 0), (r * 1.01, .2 + i * .22), (r * .95, .26 + i * .22), (.02, .27 + i * .22)], ("mud", "mudpale", "mud")[i], 9 - i, .05, n=54, squash=1)
    for i in range(3): r = 1.2 - i * .22; n = 26 - i * 4; [pole(M, (math.cos(a) * r * 1.02, math.sin(a) * r * 1.02, 0), (math.cos(a) * r * 1.03, math.sin(a) * r * 1.03, .3 + i * .22 + R.uniform(-.04, .06)), .05) for a in [k * 2 * math.pi / n for k in range(n)] if abs((a + math.pi / 4 + math.pi) % (2 * math.pi) - math.pi) > .34]
    for i in range(7): t = i / 6; box(M, F * (1.32 - t * .66) + U * (.07 + t * .62), (.52, .17, .1), "log", rz(math.pi / 4), .012)
    b = Vector((-.16, .16, .7)); rot = rz(math.pi / 4); at = lambda x, y, z: b + rot @ Vector((x, y, z))
    box(M, at(0, 0, .16), (.62, .5, .32), "wood", rot, .01); box(M, at(0, -.02, .35), (.54, .46, .08), "red", rot, .0, 1.4); [box(M, at(s * .34, -.02, .3), (.1, .5, .52), "wood", rot, .01) for s in (-1, 1)]; [skull(M, at(s * .34, -.27, .62), .095) for s in (-1, 1)]
    for k in range(13): x = (k - 6) * .062; h = 1.35 - abs(k - 6) * .1; box(M, at(x * 1.5, .27, h / 2 + .1), (.05, .025, h), "scrap" if k % 3 else "rust", rot @ Matrix.Rotation(x * .55, 3, 'Y'), .003, R.uniform(.8, 1.5)); cyl(M, at(x * 1.5 + x * .55 * h, .27, h + .08), at(x * 1.5 + x * .62 * h, .27, h + .22), .03, .002, "scrap", 5, 1.5)
    skull(M, at(0, .16, 1.22), .22); [horn(M, at(s * .16, .2, 1.34), rot @ Vector((s, 0, .3)), .62, .07, tuple(rot @ Vector((-s * .06, 0, .26))), "bone", 11) for s in (-1, 1)]; [ball(M, at(s * .09, -.02, 1.22), .035, "gobeye", n=7) for s in (-1, 1)]
    for s in (-1, 1): p = S_ * s * .72 - F * .1 + U * .45; tusk(M, p, S_ * s * .4 + U * 1.1 - F * .1, 1.75, .14); tusk(M, S_ * s * .5 + F * .82 + U * .1, S_ * s * .5 + U + F * .1, .9, .09)
    for s in (-1, 1): a = at(s * .62, .42, -.2); c = at(s * .66, .46, 2.2); pole(M, a, c, .055)
    n = 10; T = lambda i, j: at((i / n - .5) * 1.5, .5 - j / n * .95, 2.25 - .1 * j / n - .16 * math.sin(i / n * math.pi)); [M.add([T(i, j), T(i + 1, j), T(i + 1, j + 1), T(i, j + 1)] + [v - U * .015 for v in (T(i, j), T(i + 1, j), T(i + 1, j + 1), T(i, j + 1))], [(0, 1, 2, 3), (7, 6, 5, 4)], "gobcloth" if (i // 2) % 2 else "patch", R.uniform(.9, 1.1)) for i in range(n) for j in range(n)]; [pole(M, at(s * .72, -.44, 0), at(s * .74, -.44, 2.12), .035) for s in (-1, 1)]
    for _ in range(70): a = q.random() * 6.3; d = q.uniform(.86, 1.16); p = Vector((math.cos(a) * d, math.sin(a) * d, .3 if d > 1 else .5)); (skull(M, p, .07) if q.random() < .22 else m.bones(M, p, p + Vector((q.uniform(-.14, .14), q.uniform(-.14, .14), .03)), .015) if q.random() < .5 else ball(M, p, .04, "nugget", q.uniform(.8, 1.3), n=7))
    for s in (-1, 1): p = F * .98 + S_ * s * .62; torchpole(M, p.x, p.y, 1.0)
    rag(M, tuple(F * .62 + S_ * .86 + U * 1.05), math.pi / 4, .3, .6); pole(M, F * .6 + S_ * .86, F * .6 + S_ * .86 + U * 1.15, .035); rag(M, tuple(F * .62 - S_ * .86 + U * 1.05), math.pi / 4, .3, .6); pole(M, F * .6 - S_ * .86, F * .6 - S_ * .86 + U * 1.15, .035)
    M.lights += [(tuple(b + F * .7 + U * .7), "fire", 16)]; return M
def palisade():
    """Sharpened logs, some of them leaning out."""
    M = Model(); a = .42; mound(M, (0, 0), .56, .2, "earth", 5)
    for x in (-a, 0, a):
        for y in (-a, 0, a): t = Vector((x * .12 + R.uniform(-.04, .04), y * .12 + R.uniform(-.04, .04), 0)); h = R.uniform(.62, .85); p = Vector((x, y, 0)); cyl(M, p, p + t + U * h, .13, .115, "log", 9, R.uniform(.6, 1.2)); cyl(M, p + t + U * h, p + t * 1.3 + U * (h + .24), .115, .004, "log", 9, 1.8)
    for z in (.3, .5): [pole(M, u, v, .03, "rust") for u, v in (((-.5, -.55, z), (.5, -.55, z + .03)), ((.55, -.5, z), (.55, .5, z + .03)))]
    for x in (-.3, .12): cyl(M, (x, -.45, .1), (x + .02, -.86, .5), .045, .003, "log", 7, 1.5)
    for y in (-.12, .3): cyl(M, (.45, y, .1), (.86, y, .5), .045, .003, "log", 7, 1.5)
    skull(M, (-.08, -.6, .58), .085); return M
def bombtower():
    """A rickety tower with a goblin-made thrower on top. Aim is not its strong side, but the bombs are."""
    M = Model(); w, v, h = .44, .3, 1.35
    for x in (-1, 1):
        for y in (-1, 1): pole(M, (x * w, y * w, 0), (x * v, y * v, h + .02), .06)
    for z0, z1 in ((.1, .65), (.68, 1.2)):
        k0, k1 = w + (v - w) * z0 / h, w + (v - w) * z1 / h
        for p, q in (((-k0, -k0, z0), (k1, -k1, z1)), ((k0, -k0, z0), (-k1, -k1, z1)), ((k0, -k0, z0), (k1, k1, z1)), ((k0, k0, z0), (k1, -k1, z1)), ((-k0, k0, z0), (k1, k1, z1))): pole(M, p, q, .03)
    for i in range(6): box(M, (-.4 + i * .16, 0, h), (.15, .98, .05), "log", None, .012)
    for x in (-.44, .44): [pole(M, (x, y, h), (x, y, h + .3), .03) for y in (-.44, 0, .44)]; pole(M, (x, -.46, h + .26), (x, .46, h + .28), .026)
    for y in (.44,): pole(M, (-.46, y, h + .26), (.46, y, h + .28), .026)
    box(M, (.12, -.5, h + .12), (.5, .04, .26), "patch", None, .01); box(M, (.5, .12, h + .12), (.04, .5, .26), "gobcloth", None, .01)
    for s in (-1, 1): pole(M, S_ * s * .16 - F * .16 + U * h, S_ * s * .13 + F * .02 + U * (h + .52), .04); pole(M, S_ * s * .16 + F * .2 + U * h, S_ * s * .13 + F * .02 + U * (h + .52), .035)
    cyl(M, -S_ * .18 + F * .02 + U * (h + .5), S_ * .18 + F * .02 + U * (h + .5), .035, .035, "rust", 8); e = -F * .3 + U * (h + .98); pole(M, F * .24 + U * (h + .2), e, .042); bigbomb(M, e + U * .13 - F * .02, .16); bigbomb(M, F * .24 + U * (h + .16), .1, False)
    for x, y in ((.28, .3), (-.3, .34), (.33, -.3)): bigbomb(M, (x, y, h + .12), .095, False)
    [box(M, (-.12, -.47 + i * .012, .1 + i * .15), (.22, .03, .035), "log", None, .004) for i in range(9)]; rag(M, (-.34, -.5, h - .08), 0, .24, .46); M.lights += [(tuple(e + U * .3 + F * .3), "fire", 7), ((.1, -.7, .4), "fire", 3)]; return M
def tunnel():
    """The Great Tunnel: a hole with no bottom, a ladder, and drums to call them up."""
    M = Model(); n = 26; q = random.Random(2)
    for k in range(n): a = k * 2 * math.pi / n; r = .74 + q.uniform(-.03, .05); ball(M, (math.cos(a) * r, math.sin(a) * r, .04), q.uniform(.15, .24), q.choice(("earth", "mud", "mud", "mudpale")), q.uniform(.8, 1.2), 1.2, 1.2, .8, 9)
    cyl(M, (0, 0, .1), (0, 0, .11), .62, .62, "dark", 30); [cyl(M, (0, 0, .11 + k * .006), (0, 0, .113 + k * .006), .4 - k * .1, .4 - k * .1, "earth" if k < 1 else "dark", 24, .5) for k in range(3)]
    for k in range(9): a = .5 + k * .28; p = Vector((math.cos(a) * .82, math.sin(a) * .82, 0)); horn(M, p, p.normalized() * .5 + U, .95 + .25 * math.sin(k * .39), .08, tuple(-p.normalized() * .2 + U * .02), "bone", 10)
    for s in (-1, 1): a = F * .28 + S_ * s * .13; pole(M, a + U * .08, F * .74 + S_ * s * .13 + U * .52, .03)
    [pole(M, F * (.36 + i * .12) - S_ * .15 + U * (.18 + i * .115), F * (.36 + i * .12) + S_ * .15 + U * (.18 + i * .115), .022) for i in range(4)]
    for s in (-1, 1):   # war drums
        c = S_ * s * .78 + F * .42; lathe(M, [(.2, 0), (.25, .12), (.25, .3), (.2, .42)], "wood", n=18, c=(c.x, c.y), squash=1); cyl(M, c + U * .4, c + U * .44, .215, .215, "tan", 18, 1.4); [cyl(M, c + Vector((math.cos(k * .8) * .235, math.sin(k * .8) * .235, .06)), c + Vector((math.cos(k * .8 + .4) * .22, math.sin(k * .8 + .4) * .22, .41)), .012, .012, "straw", 5) for k in range(8)]; m.bones(M, c + U * .47 - S_ * .1, c + U * .5 + S_ * .12, .018)
    for x, y in ((-.62, -.7), (.7, .74)): torchpole(M, x, y, .8)
    for k in range(5): a = 3.9 + k * .13; p = Vector((math.cos(a) * .3, math.sin(a) * .3 + .1, .16)); ball(M, p, .012, "gobeye", n=5); ball(M, p + S_ * .05, .012, "gobeye", n=5)
    M.lights += [((0, 0, .5), "fire", 9)]; return M
def chiefhall():
    """The goblins' main hall: a long house of mud and thatch with a gate like a mouth."""
    M = Model(); q = random.Random(5); a, b = 1.08, .8
    for x0, y0, x1, y1 in ((-a, -b, a, -b), (a, -b, a, b), (a, b, -a, b), (-a, b, -a, -b)):
        n = 13 if x0 != x1 else 10
        for k in range(n): t = (k + .5) / n; p = Vector((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 0)); cyl(M, p, p + U * R.uniform(.86, .98), .1, .09, "log", 9, R.uniform(.6, 1.3))
    box(M, (0, 0, .42), (2 * a - .05, 2 * b - .05, .84), "mud", None, .01)
    # thatch along a ridge: rows of straw on both slopes
    for s in (-1, 1):
        for i in range(5200):
            u = q.random(); x = q.uniform(-a - .2, a + .2); y = s * (b + .22) * (1 - u); z = .86 + 1.12 * u + .06 * math.sin(x * 5); d = Vector((q.uniform(-.06, .06), s * .67, -.74)) * q.uniform(.14, .3); p = Vector((x, y, z + .03)); v = Vector((.011, 0, 0)); M.add([p - v, p + v, p + d + v * .4, p + d - v * .4], [(0, 1, 2, 3)], "straw", q.uniform(.45, 1.5))
        M.add([(-a - .18, s * (b + .2), .84), (a + .18, s * (b + .2), .84), (a + .18, 0, 1.97), (-a - .18, 0, 1.97)], [(0, 1, 2, 3), (3, 2, 1, 0)], "straw", .5)
    for x in (-a, a): M.add([(x, -b, .84), (x, b, .84), (x, 0, 1.95)], [(0, 1, 2), (2, 1, 0)], "mudpale", 1); [horn(M, (x * 1.08, s * .1, 1.86), (.25 if x > 0 else -.25, s * .8, 1), .7, .075, (0, -s * .1, .12), "bone", 9) for s in (-1, 1)]
    # the gate, a skull's jaw as big as a cart, on the long side
    p = Vector((0, -b - .12, 0)); hole(M, p + U * .02, (0, -1, 0), .36, .78)
    for k in range(7): x = (k - 3) * .1; h = .78 * math.sqrt(1 - (x / .38) ** 2); cyl(M, p + Vector((x, -.06, .36 + h * .54)), p + Vector((x, -.08, .36 + h * .54 - .2)), .045, .003, "bone", 7)
    for s in (-1, 1): tusk(M, p + Vector((s * .5, -.08, 0)), (s * .5, -.2, 1), 1.15, .1); torchpole(M, s * .74, -b - .36, .7); rag(M, (s * .78, -b - .12, .84), 0, .26, .5)
    hole(M, (a + .12, .1, .1), (1, 0, 0), .2, .46); rag(M, (a + .13, -.45, .84), math.pi / 2, .26, .5, "patch"); chimney(M, (-.5, .42, 1.2), (-.48, .46, 2.15), .11); patches(M, (0, 0), 1.0, 1.0, 0); skull(M, tuple(p + Vector((0, -.02, 1.24))), .17)
    M.lights += [((0, -b - .5, .6), "fire", 10), ((a + .4, 0, .6), "fire", 5)]; return M

# ---------- beasts ----------
def gobhound(f):
    """A lean, mangy thing that is mostly teeth."""
    M = Model(); w, at = frames(f)
    hd, bk, hr = quad(M, dict(h=.46, l=.46, r=.125, leg=.029, step=.14, coat="mangy", foot="dark", claw=True, neck=(0, -.2, .06), head=.092, hips=.68, hump=.5, tail=[((0, 0, 0), .024), ((0, .13, .0), .014), ((0, .26, .07), .004)], tufts=70, long=.3), w, at)
    gape = .075 if at in (1, 2) else .03; cyl(M, hd + Vector((0, -.05, 0)), hd + Vector((0, -.21, -.02)), .07, .044, "mangy", 9, 1.2); cyl(M, hd + Vector((0, -.04, -.05)), hd + Vector((0, -.19, -.05 - gape)), .05, .032, "mangy", 8, .8); cyl(M, hd + Vector((0, -.06, -.03)), hd + Vector((0, -.17, -.035 - gape * .5)), .036, .022, "red", 7); eyes(M, hd, hr, "gobeye", r=.17)
    for s in (-1, 1):
        cyl(M, hd + Vector((s * .05, .03, .05)), hd + Vector((s * .15, .1, .12)), .035, .003, "mangy", 6, .9); [cyl(M, hd + Vector((s * (.045 - k * .008), -.1 - k * .045, -.03)), hd + Vector((s * (.047 - k * .008), -.105 - k * .045, -.075)), .011, .001, "bone", 5) for k in range(3)]; cyl(M, hd + Vector((s * .03, -.17, -.05 - gape)), hd + Vector((s * .04, -.185, .0 - gape)), .012, .001, "bone", 5)
    q = random.Random(5); [horn(M, (0, bk.y - .1 + k * .06, bk.z - .02 - max(0, k - 3) * .014), (0, .5, 1), .13, .02, (0, .1, 0), "bone", 4) for k in range(7)]
    d = (bk - hd).normalized(); c = hd + d * hr * 1.25; cyl(M, c - d * .025, c + d * .025, .1, .105, "rust", 12); [cyl(M, c + Vector((math.cos(k * .9), 0, math.sin(k * .9))) * .1, c + Vector((math.cos(k * .9), 0, math.sin(k * .9))) * .16, .016, .001, "scrap", 5) for k in range(7)]; return M
def gobbat(f):
    """A bat the size of a pony."""
    M = Model(); w, beat, at = beats(f); z = .56 - .06 * beat; dip = 0 if at is None else [.05, .1, -.14, -.05][at]
    trunk(M, [((0, -.14 + dip, z + .05), .1), ((0, .02 + dip * .5, z), .115), ((0, .19, z - .02), .07)], "batskin"); hd = Vector((0, -.27 + dip, z + .1)); ball(M, hd, .092, "batskin", 1.4, 1, 1.05, .95, 14); ball(M, hd + Vector((0, -.08, -.02)), .045, "batwing", 1.2, 1, .8, .8, 9); eyes(M, hd, .092, "gobeye", x=.45, z=.25, r=.17)
    gape = .05 if at in (1, 2) else .018; ball(M, hd + Vector((0, -.09, -.045)), .032, "red", 1, 1, .8, .5 + gape * 8, 8)
    q = random.Random(3); [cyl(M, Vector((math.cos(a) * .1, -.12 + dip + t, z + .05 + math.sin(a) * .1)), Vector((math.cos(a) * .14, -.06 + dip + t, z + .04 + math.sin(a) * .13)), .026, .002, "batskin", 4, q.uniform(.9, 1.9)) for a, t in [(q.uniform(0, 6.3), q.uniform(0, .22)) for _ in range(70)]]
    for s in (-1, 1):
        cyl(M, hd + Vector((s * .05, .02, .05)), hd + Vector((s * .12, .03, .24)), .046, .004, "batskin", 7, 1.3); cyl(M, hd + Vector((s * .022, -.1, -.03)), hd + Vector((s * .022, -.105, -.085)), .01, .001, "bone", 5); wing(M, Vector((s * .07, -.06 + dip * .6, z + .07)), s, beat, .74, "batwing", "batskin", th=.032)
        p = Vector((s * .05, .14, z - .06)); c = p + Vector((s * .02, .04 + dip * 1.2, -.13)); cyl(M, p, c, .026, .014, "batskin", 7); [cyl(M, c, c + Vector(((e - 1) * .025, -.03, -.04)), .009, .001, "bone", 5) for e in range(3)]
    M.marks["tip"] = hd + Vector((0, -.12, -.03)); return M

for k_ in ("gobhound", "gobbat"): setattr(m, k_, globals()[k_])
BUILDINGS = {"three": [("loot", loot, .95), ("throne", throne, .94), ("goblinhall", chiefhall, .97)],
    "two": [("warren", warren, .97), ("greatwarren", greatwarren, .97), ("warcamp", warcamp, .95), ("kennel", kennel, .95), ("bombshop", bombshop, .95), ("batroost", batroost, .97), ("tunnel", tunnel, .95)],
    "one": [("palisade", palisade, .92), ("bombtower", bombtower, .86)]}
