"""The light tower of each faction. Used by render.py inside Blender."""
import math, random
from mathutils import Vector
import models as m
from models import Model, MAT, glow, material, rz, cyl, ball, box, lathe, rtower, banner
from crown import rays
from ember import swap, horn, cracks, flames, DARK
from horde import pole, rag

MAT.update(jar=material("jar", "9fc47a", .12, 0, 5, .2, .2, moss=False), firefly=glow("firefly", "c8ff3a", 9), jarlight=glow("jarlight", "9ae02a", 1.6), hellfire=glow("hellfire", "e01204", 1.7))

def beacon():
    """The Crown's: a tall white lighthouse with a golden lamp between four posts."""
    M = Model(); rtower(M, (0, 0), .36, 0, 1.75, .3, True, [(-.8, .6, .95)])
    for i in range(16): a = i * math.pi / 8; box(M, (math.cos(a) * .43, math.sin(a) * .43, .1), (.2, .16, .2), "limestone", rz(a), .015)
    for k in range(4): a = k * math.pi / 2 + math.pi / 4; d = Vector((math.cos(a), math.sin(a), 0)); cyl(M, d * .24 + Vector((0, 0, 1.72)), d * .24 + Vector((0, 0, 2.35)), .03, .03, "leafgold", 8)
    lathe(M, [(.1, 1.76), (.17, 1.84), (.19, 1.9), (.08, 1.92)], "leafgold", squash=1, n=14); ball(M, (0, 0, 2.08), .18, "sun", n=16)
    lathe(M, [(.34, 2.34), (.3, 2.42), (.14, 2.6), (.03, 2.78)], "blueroof", squash=1, n=16); ball(M, (0, 0, 2.8), .05, "leafgold", n=9)
    banner(M, (.3, -.3, 1.45), math.pi / 4, .22, .6, "royal")
    M.lights.append(((0, 0, 2.08), "holy", 26)); return M

def brazier():
    """The Ember Court's: a wide iron bowl of hellfire, held up by horns over a cracked black foot."""
    M = Model(); rtower(M, (0, 0), .4, 0, .55, .15, False); swap(M, DARK); cracks(M, (0, 0), .4, .05, .5, 6, 9, .035, .2)
    for i in range(14): a = i * math.pi / 7; box(M, (math.cos(a) * .47, math.sin(a) * .47, .08), (.24, .18, .17), "basalt", rz(a), .02)
    cyl(M, (0, 0, .5), (0, 0, 1.0), .13, .1, "blackiron", 10)
    lathe(M, [(.1, .95), (.3, 1.05), (.46, 1.25), (.5, 1.36), (.45, 1.36), (.3, 1.2)], "blackiron", squash=1, n=20)
    ball(M, (0, 0, 1.28), .38, "lava", 1, 1, 1, .3, 14); flames(M, (0, 0, 1.3), .34, .8, 34, 5, "hellfire"); flames(M, (0, 0, 1.3), .18, 1.0, 12, 8)
    for k in range(5): a = k * math.pi * .4 + .3; d = Vector((math.cos(a), math.sin(a), 0)); horn(M, d * .4 + Vector((0, 0, .45)), d * .6 + Vector((0, 0, 1)), 1.15, .075, (-d.x * .08, -d.y * .08, .05), "horn_" if k % 2 else "blackiron", 10)
    M.lights.append(((0, 0, 1.6), "fire", 26)); return M

def lantern():
    """The goblins': a crooked pole with a stolen jar full of fireflies."""
    M = Model(); q = random.Random(4); top = Vector((.05, .05, 1.5))
    for k in range(6): a = k * 1.05; ball(M, (math.cos(a) * .17, math.sin(a) * .17, .04), .09, "mud", 1, 1, 1, .7, 7)
    pole(M, (0, 0, 0), top, .06); arm = top + Vector((.42, -.42, .12)); pole(M, top - Vector((.12, -.12, .1)), arm, .045); pole(M, (.03, .03, 1.05), top + Vector((.24, -.24, .04)), .03)
    c = arm - Vector((0, 0, .5)); cyl(M, arm, c + Vector((0, 0, .28)), .012, .012, "rust", 6)
    ball(M, c, .2, "jarlight", 1, 1, 1, 1.15, 16); cyl(M, c + Vector((0, 0, .2)), c + Vector((0, 0, .29)), .13, .13, "rust", 12)
    for k in range(5): a = k * 1.257; d = Vector((math.cos(a), math.sin(a), 0)); cyl(M, c + d * .215 - Vector((0, 0, .15)), c + d * .15 + Vector((0, 0, .22)), .012, .012, "rust", 5)
    for k in range(16): d = Vector((q.gauss(0, 1), q.gauss(0, 1), q.gauss(0, 1))).normalized(); ball(M, c + d * q.uniform(.2, .24), .024, "firefly", n=6)
    for k in range(7): d = Vector((q.uniform(-.45, .45), q.uniform(-.45, .45), q.uniform(-.3, .45))); ball(M, c + d, .018, "firefly", n=6)
    rag(M, (-.03, -.06, 1.3), 0, .2, .38); M.lights.append((tuple(c), "leaf", 14)); return M

BUILDINGS = [("beacon", beacon, .86), ("brazier", brazier, .84), ("lantern", lantern, 1.12)]
