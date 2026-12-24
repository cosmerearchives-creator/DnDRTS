"""What gives light on the map. Used by render.py inside Blender."""
import math
from mathutils import Vector
import models as m
from models import Model, MAT, material, glow, cyl, ball, box, lathe

MAT.update(ice=material("ice", "5f9fce", .18, 0, 5, .4, .35, moss=False), icelight=glow("icelight", "7fd0ff", 5))

def torch():
    """An old stone foot with an iron bowl of fire."""
    M = Model()
    lathe(M, [(.24, 0), (.23, .08), (.15, .14), (.12, .2)], "stone", squash=1, n=12)
    for k in range(5): a = k * 1.26 + .3; ball(M, (math.cos(a) * .27, math.sin(a) * .27, .03), .06, "rock", m.R.uniform(.7, 1.1), 1.2, 1, .7, 7)
    cyl(M, (0, 0, .18), (0, 0, .95), .055, .045, "wood", 8)
    for z in (.3, .6, .88): cyl(M, (0, 0, z), (0, 0, z + .05), .066, .066, "iron", 10)
    lathe(M, [(.05, .92), (.13, .98), (.2, 1.1), (.215, 1.14), (.19, 1.14), (.12, 1.02)], "iron", squash=1, n=14)
    for k in range(4): a = k * math.pi / 2 + .4; d = Vector((math.cos(a), math.sin(a), 0)); cyl(M, d * .2 + Vector((0, 0, 1.1)), d * .25 + Vector((0, 0, 1.26)), .018, .004, "iron", 6)
    for k in range(9): a = k * 2.4; r = .035 * (k % 4); cyl(M, (math.cos(a) * r, math.sin(a) * r, 1.06), (math.cos(a) * r * .5 + .02, math.sin(a) * r * .5, 1.34 + .13 * (k % 3)), .065, .003, "fire", 7)
    M.lights.append(((0, 0, 1.3), "fire", 14)); return M

def crystals():
    """Ice that kept the light of a thousand winters."""
    M = Model()
    for k, (x, y, h, r, lx, ly) in enumerate([(0, 0, 1.15, .15, .06, .02), (.2, -.08, .8, .11, .3, -.12), (-.2, -.02, .72, .11, -.3, .0), (.03, -.23, .55, .09, .06, -.28), (-.1, .2, .85, .1, -.12, .22), (.24, .17, .5, .08, .28, .2), (-.28, -.2, .38, .07, -.3, -.24)]):
        a = Vector((x, y, -.02)); d = Vector((lx * .7, ly * .7, h)); s = a + d * .72
        cyl(M, a, s, r * .85, r, "ice", 6, 1 + .1 * (k % 3)); cyl(M, s, a + d, r, .004, "ice", 6, 1.5)
        if k < 5: cyl(M, a, a + d * .5, r * 1.02, r * .5, "icelight", 6)
    for k in range(8): a = k * .8; ball(M, (math.cos(a) * .36, math.sin(a) * .34, .02), .06 + .02 * (k % 3), "rock", 1, 1.2, 1, .7, 7)
    for p in ((.05, -.32, .35), (-.3, -.15, .3)): M.lights.append((p, "frost", 9))
    return M
