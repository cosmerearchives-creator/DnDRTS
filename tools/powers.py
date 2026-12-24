"""What the superpowers and abilities need: the Dawn Altar, the Burning Idol, the Avatar and the wings of ash. Same rules as models.py."""
import models as m
from models import *
from crown import rays
from ember import swap, horn, cracks, flames, brazier, wing, colossus, DARK

MAT.update(ash=material("ash", "221b1c", .95, 0, 14, .7, .7, moss=False), molten=glow("molten", "ff5a10", 1.5), hotskin=material("hotskin", "b8320c", .55, 0, 8, .9, .7, moss=False))
for k_ in ("ash", "molten", "lava", "fire"): MAT[k_].cycles.emission_sampling = 'NONE'   # so many small lights would take forever, and they are lit by lamps already

def altar():
    """A great golden sun held up over a round floor of pale stone."""
    M = Model()
    for i, r in enumerate((.96, .82, .68)):
        n = 22 - i * 3
        for k in range(n): a = k * 2 * math.pi / n; box(M, (math.cos(a) * (r - .09), math.sin(a) * (r - .09), .06 + i * .12), (.22, 2 * math.pi * r / n - .012, .13), "stone", rz(a), .008)
        cyl(M, (0, 0, 0), (0, 0, .11 + i * .12), r - .1, r - .1, "limestone", 30, .85)
    # broken pillars around the back, whole ones beside
    for k, h in enumerate((.95, 1.25, 1.35, 1.25, .95)):
        a = math.pi * 3 / 4 + (k - 2) * .56; p = Vector((math.cos(a) * .76, math.sin(a) * .76, .2)); cyl(M, p, p + Vector((0, 0, h)), .085, .07, "limestone", 14, 1.15); box(M, p + Vector((0, 0, h + .03)), (.2, .2, .08), "limestone", rz(a), .006); box(M, p + Vector((0, 0, .03)), (.22, .22, .08), "limestone", rz(a), .006); ball(M, p + Vector((0, 0, h + .12)), .055, "leafgold", n=10)
    face = rz(math.pi / 4); f = Vector((.707, -.707, 0)); s_ = Vector((.707, .707, 0)); c = Vector((0, 0, 1.42))
    for s in (-1, 1): cyl(M, s_ * s * .34 + Vector((0, 0, .34)), c + s_ * s * .4 - Vector((0, 0, .32)), .06, .04, "leafgold", 9); ball(M, s_ * s * .34 + Vector((0, 0, .36)), .1, "gold", n=10)
    for r, w, mat in ((.52, .045, "leafgold"), (.42, .022, "gold")):
        for k in range(40): a, b = k * math.pi / 20, (k + 1) * math.pi / 20; cyl(M, c + s_ * math.cos(a) * r + Vector((0, 0, math.sin(a) * r)), c + s_ * math.cos(b) * r + Vector((0, 0, math.sin(b) * r)), w, w, mat, 7)
    rays(M, c, .4, 16, face); ball(M, c, .23, "sun", n=18)
    for k in range(16): a = k * math.pi / 8; d = s_ * math.cos(a) + Vector((0, 0, math.sin(a))); cyl(M, c + d * .54, c + d * (.82 if k % 2 == 0 else .68), .05, .004, "leafgold", 6)
    box(M, f * .3 + Vector((0, 0, .44)), (.5, .24, .2), "limestone", face, .01); lathe(M, [(.03, .54), (.1, .58), (.12, .64), (.1, .64)], "leafgold", n=16, c=(f.x * .3, f.y * .3), squash=1); ball(M, f * .3 + Vector((0, 0, .65)), .07, "sun", n=10)
    M.lights += [((0, 0, 1.42), "holy", 20), ((f.x * .5, f.y * .5, .7), "holy", 8)]; return M

def idol():
    """The Burning God in black stone, sunk to the waist in his own fire, with a bowl of it between his hands."""
    M = Model(); cyl(M, (0, 0, 0), (0, 0, .16), .96, .9, "basalt", 32, .9); cyl(M, (0, 0, .16), (0, 0, .26), .74, .7, "obsidian", 28, 1.6); f = Vector((.707, -.707, 0)); s_ = Vector((.707, .707, 0)); u = Vector((0, 0, 1))
    for k in range(20): a = k * math.pi / 10; box(M, (math.cos(a) * .88, math.sin(a) * .88, .14), (.2, .22, .2 + R.uniform(0, .08)), "basalt", rz(a), .02)
    lathe(M, [(.5, .2), (.42, .45), (.33, .7), (.42, 1.0), (.48, 1.2), (.34, 1.38), (.12, 1.46)], "slag", 6, .06, squash=.95, tone=1.4); cracks(M, (0, 0), .43, .3, 1.25, 12, 4, .045)
    hd = u * 1.66 + f * .1; ball(M, hd, .23, "slag", 1.5, .95, 1, 1.1, 18); cyl(M, hd + f * .08 - u * .06, hd + f * .28 - u * .12, .15, .1, "slag", 12, 1.4); box(M, hd + f * .3 - u * .12, (.17, .06, .05), "lava", rz(math.pi / 4), tone=1)
    for s in (-1, 1):
        ball(M, hd + f * .19 + s_ * s * .09 + u * .05, .045, "lava", n=9); horn(M, hd + s_ * s * .17 + u * .1, s_ * s + u * .25, .8, .1, (-s_.x * s * .1, -s_.y * s * .1, .24), n=12)
        sh = u * 1.22 + s_ * s * .46; el = sh + s_ * s * .2 + f * .22 - u * .34; h = f * .5 + s_ * s * .2 + u * .84
        ball(M, sh, .2, "basalt", 1.3, n=14); cyl(M, sh, el, .13, .1, "slag", 11, 1.4); ball(M, el, .11, "basalt", 1.3, n=10); cyl(M, el, h, .1, .08, "slag", 11, 1.4); ball(M, h, .1, "basalt", 1.2, n=10)
    b = f * .56 + u * .86; lathe(M, [(.04, .72), (.16, .8), (.27, .94), (.24, .94)], "blackiron", n=20, c=(b.x, b.y), squash=1); ball(M, b + u * .06, .2, "lava", 1, 1, 1, .4, 12); flames(M, b + u * .04, .2, .55, 24, 3)
    for a in (.55, 2.0, 3.4, 4.9): p = Vector((math.cos(a + .4) * .78, math.sin(a + .4) * .78, .2)); flames(M, p, .1, .3, 9, int(a * 9))
    M.lights += [(tuple(b + u * .3), "fire", 26), ((0, -.0, 2.0), "fire", 6)]; return M

def avatar(f):
    """The Burning God himself: the shape of the colossus with the stone burned off, wings and a crown of fire."""
    P = pose(f); P["lean"] += .1; M = swap(colossus(f), {"slag": "hotskin", "blackcloth": "ash", "brass": "leafgold"}); N = Model(); beat = .35 + .45 * math.sin((f - 1) * math.pi / 3) if 1 <= f <= 6 else [.35][0] if f == 0 else [.9, 1.0, -.3, .1][f - 7]
    for s in (-1, 1): wing(N, Vector((s * .1, .1, .66)), s, beat, .74, "ash", "molten", th=.035); flames(N, (s * .2, .02, .72), .07, .26, 9, 5 + s + f)
    flames(N, (0, -.02, .82), .07, .34, 14, 3 + f); flames(N, (0, .1, .6), .1, .3, 9, 11 + f); finish(N, P); join(M, N); M.marks["tip"] = Vector((0, -.32, .5)); return M

def ashwings(f):
    """Only the wings, for whoever is lent a pair. f: 0-3, one beat."""
    M = Model(); beat = (.75, .1, -.55, .1)[f]
    for s in (-1, 1): wing(M, Vector((s * .05, .1, .62)), s, beat, .72, "ash", "lava", th=.022)
    return M

for k_ in ("avatar", "ashwings"): setattr(m, k_, globals()[k_])
m.TIP_LIGHT.update(avatar="fire")
BUILDINGS = {"two": [("altar", altar, .95), ("idol", idol, .93)]}
