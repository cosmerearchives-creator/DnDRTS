"""3D models for every sprite, built from code. Used by render.py inside Blender."""
import bpy, math, random
import numpy as np
from mathutils import Vector, Matrix, Euler, noise
R = random.Random(4)
sc = bpy.context.scene
LOOKS = {
    "forest": dict(stone="69665c", roof="3a3d42", wood="3d2b1c", moss=("2f3a18", .45), trees="pine"),
    "dead": dict(stone="55504c", roof="262326", wood="241a14", moss=("2a2a1c", .2), trees="dead"),
    "snow": dict(stone="55565b", roof="35322f", wood="38271b", moss=("e6ecf4", .95), trees="pine"),
}
import sys
LOOK = sys.argv[sys.argv.index("--") + 1]
L = LOOKS.get(LOOK, LOOKS["forest"])
def rgb(h):
    c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x < .04045 else ((x + .055) / 1.055) ** 2.4 for x in c)

# ---------- materials ----------
def material(name, base, rough=.85, metal=0., scale=9., bump=.5, var=.5, moss=True, stretch=None):
    m = bpy.data.materials.new(name); m.use_nodes = True
    N, K = m.node_tree.nodes, m.node_tree.links
    b = next(n for n in N if n.type == 'BSDF_PRINCIPLED')
    co = N.new('ShaderNodeTexCoord'); mp = N.new('ShaderNodeMapping'); K.new(co.outputs['Object'], mp.inputs[0])
    if stretch: mp.inputs['Scale'].default_value = stretch
    n1 = N.new('ShaderNodeTexNoise'); n1.inputs['Scale'].default_value = scale; n1.inputs['Detail'].default_value = 9; n1.inputs['Roughness'].default_value = .68
    K.new(mp.outputs[0], n1.inputs['Vector'])
    n2 = N.new('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value = 1.3; n2.inputs['Detail'].default_value = 4; K.new(co.outputs['Object'], n2.inputs['Vector'])
    at = N.new('ShaderNodeAttribute'); at.attribute_name = "tone"
    def math_(op, a, b_, c=None):
        x = N.new('ShaderNodeMath'); x.operation = op
        for i, v in enumerate((a, b_, c)):
            if v is None: continue
            if isinstance(v, (int, float)): x.inputs[i].default_value = v
            else: K.new(v, x.inputs[i])
        return x.outputs[0]
    f = math_('MULTIPLY_ADD', n1.outputs[0], 2 * var, 1 - var)
    f = math_('MULTIPLY', f, math_('MULTIPLY_ADD', n2.outputs[0], .9, .55))
    f = math_('MULTIPLY', f, at.outputs['Fac'])
    col = N.new('ShaderNodeVectorMath'); col.operation = 'SCALE'; col.inputs[0].default_value = rgb(base); K.new(f, col.inputs['Scale'])
    out = col.outputs[0]
    if moss:
        g = N.new('ShaderNodeNewGeometry'); s = N.new('ShaderNodeSeparateXYZ'); K.new(g.outputs['Normal'], s.inputs[0])
        n3 = N.new('ShaderNodeTexNoise'); n3.inputs['Scale'].default_value = 3.2; n3.inputs['Detail'].default_value = 6; K.new(co.outputs['Object'], n3.inputs['Vector'])
        amt = L["moss"][1]
        w = math_('ADD', math_('MULTIPLY', s.outputs[2], .75), n3.outputs[0])
        w = math_('MULTIPLY', math_('SUBTRACT', w, 1.32 - .55 * amt), 7); w = N.new('ShaderNodeClamp') and w
        c = N.new('ShaderNodeClamp'); K.new(w, c.inputs[0]); c.inputs['Max'].default_value = min(1, amt + .15)
        mx = N.new('ShaderNodeMix'); mx.data_type = 'RGBA'; K.new(c.outputs[0], mx.inputs[0]); K.new(out, mx.inputs[6]); mx.inputs[7].default_value = (*rgb(L["moss"][0]), 1)
        out = mx.outputs[2]
    K.new(out, b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    bp = N.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = bump; bp.inputs['Distance'].default_value = .03
    K.new(n1.outputs[0], bp.inputs['Height']); K.new(bp.outputs[0], b.inputs['Normal'])
    return m
def glow(name, col, power):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = (*rgb(col), 1); b.inputs['Emission Color'].default_value = (*rgb(col), 1); b.inputs['Emission Strength'].default_value = power
    return m
MAT = dict(
    stone=material("stone", L["stone"], .9, 0, 7, .9, .6), mortar=material("mortar", "1c1a18", .95, moss=False),
    wood=material("wood", L["wood"], .8, 0, 6, .8, .7, stretch=(1, 1, .15)), roof=material("roof", L["roof"], .75, 0, 8, .6, .5),
    iron=material("iron", "6a6a6c", .58, .75, 16, .5, .7, moss=False), gold=material("gold", "c98a1e", .35, 1, 14, .3, .3, moss=False),
    cloth=material("cloth", "25183a", .95, 0, 30, .5, .3, moss=False), blue=material("blue", "17356e", .9, 0, 24, .5, .35, moss=False),
    leather=material("leather", "3a2415", .65, 0, 18, .5, .5, moss=False), skin=material("skin", "a8745a", .6, 0, 20, .2, .2, moss=False),
    needle=material("needle", "2f4526", .8, 0, 4, .1, .5, moss=LOOK == "snow"), bark=material("bark", "2c221b", .95, 0, 14, 1, .6, stretch=(1, 1, .3)),
    rock=material("rock", L["stone"], .92, 0, 4, 1, .7), dark=material("dark", "070605", 1, moss=False),
    window=glow("window", "ff9a3c", 5), fire=glow("fire", "ff7a20", 22), eld=glow("eld", "5dff6a", 16),
)

# ---------- mesh building ----------
class Model:
    def __init__(s): s.v, s.f, s.m, s.t, s.mats, s.lights, s.marks = [], [], [], [], [], [], {}
    def add(s, vs, fs, mat, tone=1.):
        if mat not in s.mats: s.mats.append(mat)
        o, i = len(s.v), s.mats.index(mat)
        s.v += [tuple(v) for v in vs]; s.t += [tone] * len(vs)
        for f in fs: s.f.append([o + k for k in f]); s.m.append(i)
    def mesh(s, name):
        me = bpy.data.meshes.new(name); me.from_pydata(s.v, [], s.f)
        for m in s.mats: me.materials.append(MAT[m])
        me.polygons.foreach_set("material_index", s.m)
        a = me.attributes.new("tone", 'FLOAT', 'POINT'); a.data.foreach_set("value", s.t); me.update(); return me
def place(me, loc=(0, 0, 0), rot=0, scale=1, bevel=0, smooth=False):
    o = bpy.data.objects.new(me.name, me); sc.collection.objects.link(o); o.location = loc; o.rotation_euler[2] = rot; o.scale = (scale,) * 3
    if bevel:
        b = o.modifiers.new("b", 'BEVEL'); b.width = bevel; b.segments = 2; b.limit_method = 'ANGLE'
    if smooth: me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return o
CUBE = [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]
CF = [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
def box(M, c, size, mat, rot=None, jit=0., tone=None):
    h = Vector(size) / 2; vs = []
    for p in CUBE:
        v = Vector((p[0] * h.x, p[1] * h.y, p[2] * h.z)) + Vector([R.uniform(-jit, jit) for _ in range(3)])
        vs.append((rot @ v if rot else v) + Vector(c))
    M.add(vs, CF, mat, R.uniform(.62, 1.3) if tone is None else tone)
def rz(a): return Matrix.Rotation(a, 3, 'Z')
def wall(M, a, b, z0, z1, holes=(), th=.16, course=.135):
    a, b = Vector((*a, 0)), Vector((*b, 0)); d = b - a; n = d.length; ang = math.atan2(d.y, d.x); rot = rz(ang)
    box(M, (a + b) / 2 + Vector((0, 0, (z0 + z1) / 2)), (n, th * .7, z1 - z0), "mortar", rot, tone=1)
    z = z0
    while z < z1 - .03:
        h = min(course * R.uniform(.85, 1.15), z1 - z); x = -R.uniform(0, .15)
        while x < n:
            w = R.uniform(.17, .36); x0, x1 = max(x, 0), min(x + w, n); x += w
            if x1 - x0 < .04 or any(x1 > u0 and x0 < u1 and z + h > v0 and z < v1 for u0, u1, v0, v1 in holes): continue
            p = a + d.normalized() * ((x0 + x1) / 2)
            box(M, (p.x, p.y, z + h / 2), (x1 - x0 - .014, th * R.uniform(.95, 1.25), h - .014), "stone", rot, .009)
        z += h
def rtower(M, c, r, z0, z1, taper=0., crown=True, slits=()):
    z = z0; k = 0
    while z < z1:
        h = R.uniform(.12, .16); rr = r * (1 - taper * (z - z0) / (z1 - z0)); n = max(8, int(2 * math.pi * rr / .25)); off = R.random()
        for i in range(n):
            a = (i + off) * 2 * math.pi / n
            if any(abs((a - s[0] + math.pi) % (2 * math.pi) - math.pi) < .22 and s[1] < z < s[2] for s in slits): continue
            box(M, (c[0] + math.cos(a) * rr, c[1] + math.sin(a) * rr, z + h / 2), (R.uniform(.13, .18), 2 * math.pi * rr / n - .012, h - .012), "stone", rz(a), .009)
        z += h
    cyl(M, (*c, z0), (*c, z1 - .02), r * .97, r * (1 - taper) * .97, "mortar", 24)
    for s in slits: box(M, (c[0] + math.cos(s[0]) * r * .985, c[1] + math.sin(s[0]) * r * .985, (s[1] + s[2]) / 2 + .06), (.06, .09, s[2] - s[1]), "window", rz(s[0]), tone=1)
    if crown:
        rr = r * (1 - taper) + .07; n = max(7, int(2 * math.pi * rr / .36))
        for i in range(n * 2):
            a = i * math.pi / n
            box(M, (c[0] + math.cos(a) * rr, c[1] + math.sin(a) * rr, z1 + (.05 if i % 2 else .14)), (.16, math.pi * rr / n - .01, .14 if i % 2 else .32), "stone", rz(a), .01)
def cyl(M, a, b, ra, rb, mat, n=10, tone=1.):
    a, b = Vector(a), Vector(b); q = (b - a).to_track_quat('Z', 'Y'); vs = []
    for p, r in ((a, ra), (b, rb)): vs += [p + q @ Vector((math.cos(i * 2 * math.pi / n) * r, math.sin(i * 2 * math.pi / n) * r, 0)) for i in range(n)]
    M.add(vs, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n))[::-1], tuple(range(n, 2 * n))], mat, tone)
def gable(M, x0, x1, y0, y1, z, rise, over=.16, mat="roof"):
    """Ridge along x. Every tile is its own slab."""
    x0 -= over; x1 += over; ym = (y0 + y1) / 2; half = (y1 - y0) / 2 + over; slope = math.atan2(rise, half); ln = math.hypot(rise, half)
    M.add([(x0+.05, ym-half+.04, z-.05), (x1-.05, ym-half+.04, z-.05), (x1-.05, ym+half-.04, z-.05), (x0+.05, ym+half-.04, z-.05), (x0+.05, ym, z+rise-.06), (x1-.05, ym, z+rise-.06)],
          [(0,1,5,4), (2,3,4,5), (0,4,3), (1,2,5), (3,2,1,0)], "wood", .6)
    for s in (-1, 1):
        rot = Matrix.Rotation(-s * slope, 3, 'X') ; rows = int(ln / .13)
        for i in range(rows + 1):
            u = i * ln / rows; x = x0 - R.uniform(0, .1)
            while x < x1:
                w = R.uniform(.11, .17); y = ym + s * (half - u * math.cos(slope)); zz = z + u * math.sin(slope)
                if R.random() > .012: box(M, (x + w / 2, y, zz + .015), (w - .01, .2, .028), mat, rot @ Matrix.Rotation(s * -.1 + R.uniform(-.04, .04), 3, 'X') @ rz(R.uniform(-.04, .04)), .005)
                x += w
    x = x0
    while x < x1: box(M, (x + .1, ym, z + rise + .03), (.19, .16, .07), mat, None, .008); x += .2
def cone(M, c, r, z, h, mat="roof"):
    sl = math.atan2(h, r); ln = math.hypot(h, r); rows = int(ln / .12)
    cyl(M, (*c, z - .02), (*c, z + h - .03), r - .03, .01, "wood", 20, .5)
    for i in range(rows):
        u = i / rows; rr = r * (1 - u); n = max(5, int(2 * math.pi * rr / .15)); off = R.random()
        for k in range(n):
            a = (k + off) * 2 * math.pi / n
            box(M, (c[0] + math.cos(a) * rr, c[1] + math.sin(a) * rr, z + h * u + .01), (.2, 2 * math.pi * rr / n * 1.02, .028), mat, rz(a) @ Matrix.Rotation(sl - .1, 3, 'Y'), .005)
    cyl(M, (*c, z + h - .1), (*c, z + h + .22), .03, .008, "iron", 6)
def timber(M, a, b, w=.09, tone=None):
    a, b = Vector(a), Vector(b); q = (b - a).to_track_quat('Z', 'Y').to_matrix(); box(M, (a + b) / 2, (w, w, (b - a).length), "wood", q, .008, tone)
def door(M, p, ang, w=.42, h=.7):
    rot = rz(ang); p = Vector(p); f = lambda x, y, z: p + rot @ Vector((x, y, z))
    for i in range(4): box(M, f((i - 1.5) * w / 4, .0, h / 2), (w / 4 - .01, .07, h), "wood", rot, .004)
    for z in (.2, .52): box(M, f(0, -.045, z * h / .7), (w * .95, .02, .05), "iron", rot, tone=1)
    for s in (-1, 1): box(M, f(s * (w / 2 + .05), -.03, h / 2), (.1, .17, h), "stone", rot, .01)
    box(M, f(0, -.03, h + .06), (w + .3, .2, .13), "stone", rot, .01)
def window(M, p, ang, w=.2, h=.32):
    rot = rz(ang); p = Vector(p); f = lambda x, y, z: p + rot @ Vector((x, y, z))
    box(M, f(0, -.0, 0), (w, .15, h), "window", rot, tone=1); box(M, f(0, -.08, 0), (.022, .03, h), "iron", rot, tone=1); box(M, f(0, -.08, 0), (w, .03, .022), "iron", rot, tone=1)
    box(M, f(0, -.06, -h / 2 - .04), (w + .14, .16, .07), "stone", rot, .006); box(M, f(0, -.04, h / 2 + .04), (w + .14, .13, .08), "stone", rot, .006)
def torch(M, p):
    cyl(M, p, (p[0], p[1], p[2] + .22), .018, .026, "wood", 6); 
    for i in range(3): cyl(M, (p[0], p[1], p[2] + .2), (p[0] + R.uniform(-.02, .02), p[1] + R.uniform(-.02, .02), p[2] + .36), .035, .002, "fire", 6)
    M.lights.append(((p[0], p[1], p[2] + .34), "fire", 7))
def banner(M, p, ang, w=.3, h=.75, mat="blue"):
    rot = rz(ang); p = Vector(p); vs = []; n = 10
    for j in range(n + 1):
        for i in range(5):
            x = (i / 4 - .5) * w; z = -j / n * h + (.09 * (1 - abs(i - 2) / 2) if j == n else 0) * -1
            vs.append(p + rot @ Vector((x, -.03 - .022 * math.sin(i * 2.4 + j * .5) * j / n, z)))
    M.add(vs, [(j*5+i, j*5+i+1, j*5+i+6, j*5+i+5) for j in range(n) for i in range(4)], mat, 1)
    box(M, p + rot @ Vector((0, -.03, .01)), (w + .1, .035, .035), "wood", rot, tone=1)

def hall():
    M = Model(); a, b = 1.15, .85
    # The camera looks at the -y and +x faces.
    wall(M, (-a, -b), (a, -b), 0, 1.25, [(.95, 1.35, 0, .72), (.3, .52, .55, .87), (1.78, 2.0, .55, .87)])
    wall(M, (a, -b), (a, b), 0, 1.25, [(.35, .57, .55, .87), (1.13, 1.35, .55, .87)])
    wall(M, (a, b), (-a, b), 0, 1.25); wall(M, (-a, b), (-a, -b), 0, 1.25)
    door(M, (0, -b - .04, 0), 0); 
    for x in (-.74, .74): window(M, (x, -b - .03, .71), 0)
    for y in (-.39, .39): window(M, (a + .03, y, .71), math.pi / 2)
    gable(M, -a, a, -b, b, 1.25, 1.0)
    # gable end in stone
    for i in range(8):
        w = 2 * b * (1 - i / 8) - .1; y = -w / 2
        while y < w / 2 - .03: 
            d = min(R.uniform(.18, .32), w / 2 - y); box(M, (a + .02, y + d / 2, 1.3 + i * .125), (.14, d - .012, .115), "stone", None, .008); y += d
    for s in (-1, 1): timber(M, (a + .13, s * (b + .1), 1.2), (a + .13, 0, 2.3), .1)
    for x, y in ((-a, -b), (a, -b), (a, b), (-a, b)):  # buttresses
        box(M, (x, y, .5), (.34, .34, 1.0), "stone", None, .012); box(M, (x, y, 1.12), (.26, .26, .3), "stone", None, .012)
    rtower(M, (-a + .05, b - .1), .5, 0, 2.5, .08, False, [(-1.2, 1.5, 1.85), (-.5, 1.9, 2.25)]); cone(M, (-a + .05, b - .1), .66, 2.47, 1.15)
    box(M, (.6, .45, 2.1), (.3, .3, .9), "stone", None, .01); box(M, (.6, .45, 2.57), (.38, .38, .09), "stone", None, .01)
    banner(M, (-.38, -b - .1, 1.12), 0, .24, .62); banner(M, (.38, -b - .1, 1.12), 0, .24, .62)
    for x in (-.3, .3): torch(M, (x, -b - .2, .55))
    M.lights += [((a + .25, 0, .7), "fire", 5)]
    return M
def watch():
    M = Model(); rtower(M, (0, 0), .52, 0, 2.2, .16, True, [(-1.0, .9, 1.25), (-.35, 1.45, 1.8)])
    for i in range(18):
        a = i * 2 * math.pi / 18; box(M, (math.cos(a) * .58, math.sin(a) * .58, .1), (.24, .19, .2 + R.uniform(0, .1)), "stone", rz(a), .02)
    banner(M, (.42, -.42, 1.95), math.pi / 4, .26, .7)
    # ballista, aimed at the camera's right
    cyl(M, (0, 0, 2.2), (0, 0, 2.5), .06, .05, "wood", 8); timber(M, (-.3, .3, 2.5), (.34, -.34, 2.6), .09)
    for s in (-1, 1): timber(M, (.24, -.24, 2.58), (.24 + s * .34 - .1, -.24 + s * .34 + .1, 2.58), .05); cyl(M, (.24 + s * .34 - .1, -.24 + s * .34 + .1, 2.58), (-.12, .12, 2.58), .008, .008, "leather", 4)
    cyl(M, (-.1, .1, 2.62), (.45, -.45, 2.68), .014, .014, "wood", 5); cyl(M, (.45, -.45, 2.68), (.54, -.54, 2.69), .035, .002, "iron", 5)
    torch(M, (.3, .28, 2.2)); return M
def barracks():
    M = Model(); a, b = .85, .7
    wall(M, (-a, -b), (a, -b), 0, .5); wall(M, (a, -b), (a, b), 0, .5); wall(M, (a, b), (-a, b), 0, .5); wall(M, (-a, b), (-a, -b), 0, .5)
    box(M, (0, 0, .85), (2 * a, 2 * b, .75), "plaster", None, tone=1)
    for z in (.52, 1.2):
        timber(M, (-a, -b - .02, z), (a, -b - .02, z)); timber(M, (a + .02, -b, z), (a + .02, b, z))
    for x in (-a, -.42, .42, a): timber(M, (x, -b - .02, .5), (x, -b - .02, 1.22))
    for y in (-b, 0, b): timber(M, (a + .02, y, .5), (a + .02, y, 1.22))
    timber(M, (-a, -b - .02, .55), (-.42, -b - .02, 1.18), .07); timber(M, (a, -b - .02, .55), (.42, -b - .02, 1.18), .07)
    timber(M, (a + .02, -b, .55), (a + .02, 0, 1.18), .07); timber(M, (a + .02, b, .55), (a + .02, 0, 1.18), .07)
    door(M, (0, -b - .06, 0), 0, .44, .76); gable(M, -a, a, -b, b, 1.22, .85)
    M.add([(a + .03, -b, 1.22), (a + .03, b, 1.22), (a + .03, 0, 2.02)], [(0, 1, 2)], "plaster", .8)
    timber(M, (a + .06, 0, 1.2), (a + .06, 0, 2.0)); 
    for s in (-1, 1): timber(M, (a + .13, s * (b + .1), 1.17), (a + .13, 0, 2.1), .09)
    for i in range(5):  # weapon rack
        x = a + .24; y = -.45 + i * .2; cyl(M, (x, y, 0), (x - .12, y, .85), .014, .014, "wood", 6); cyl(M, (x - .12, y, .85), (x - .14, y, 1.02), .035, .002, "iron", 4)
    torch(M, (-.36, -b - .15, .5)); banner(M, (.62, -b - .1, 1.15), 0, .2, .5); return M
def gloom():
    """A black spire that holds a ball of darkness between four claws."""
    M = Model(); MAT["basalt"] = material("basalt", "2b2833", .7, 0, 7, .9, .6); MAT["void"] = material("void", "0a0510", .25, 0, 5, .3, .4, moss=False); MAT["gloom"] = glow("gloom", "8a3cff", 9)
    for i in range(16):
        a = i * 2 * math.pi / 16; box(M, (math.cos(a) * .56, math.sin(a) * .56, .1), (.24, .2, .2 + R.uniform(0, .12)), "basalt", rz(a), .02)
    z, r = 0, .46
    while z < 1.75:
        for i in range(6):
            a = i * math.pi / 3 + z * .35; box(M, (math.cos(a) * r * .72, math.sin(a) * r * .72, z + .11), (r * .62, r * .98, .21), "basalt", rz(a), .012)
        z += .22; r = .46 - .2 * z / 1.75
    for i in range(3):   # glowing cracks
        a = -math.pi / 2 + (i - 1) * .95 + .35; box(M, (math.cos(a) * (.43 - i * .03), math.sin(a) * (.43 - i * .03), .62 + i * .4), (.05, .045, .3), "gloom", rz(a), tone=1)
    for i in range(4):
        a = i * math.pi / 2; way = Vector((math.cos(a), math.sin(a), 0))
        pts = [way * .2 + Vector((0, 0, 1.7)), way * .42 + Vector((0, 0, 1.95)), way * .46 + Vector((0, 0, 2.25)), way * .3 + Vector((0, 0, 2.58)), way * .12 + Vector((0, 0, 2.72))]
        for p, q, k in zip(pts, pts[1:], (.085, .07, .052, .034)): cyl(M, p, q, k, k * .74, "basalt", 6)
        foot = way * .6; cyl(M, foot, foot * 1.05 + Vector((0, 0, .75)), .1, .01, "basalt", 5)
    ball(M, (0, 0, 2.2), .24, "void"); ball(M, (0, 0, 2.2), .1, "gloom", sx=2.55, sy=2.55, sz=.16)
    M.lights.append(((0, 0, 2.2), "gloom", 16)); M.lights.append(((.3, -.45, .5), "gloom", 5)); return M
def pillar_shrine():
    M = Model()
    for i, r in enumerate((1.0, .86, .72)):
        n = int(22 - i * 3)
        for k in range(n): 
            an = k * 2 * math.pi / n; box(M, (math.cos(an) * (r - .1), math.sin(an) * (r - .1), .06 + i * .11), (.3, 2 * math.pi * r / n - .012, .12), "stone", rz(an), .012)
        cyl(M, (0, 0, 0), (0, 0, .1 + i * .11), r - .15, r - .15, "stone", 20, .7)
    for k in range(6):
        an = k * math.pi / 3 + .2; c = Vector((math.cos(an) * .62, math.sin(an) * .62, .34)); h = R.choice((1.15, 1.3, 1.0, .5))
        z = 0
        while z < h: box(M, c + Vector((-c.x * .16 * z / h, -c.y * .16 * z / h, z + .11)), (.2 - .05 * z, .24 - .05 * z, .215), "stone", rz(an), .018); z += .22
        cyl(M, c + Vector((-c.x * .15, -c.y * .15, h)), c + Vector((-c.x * .4, -c.y * .4, h + .42)), .085, .008, "stone", 5)
    cyl(M, (0, 0, .33), (0, 0, .62), .2, .15, "stone", 8, .8)
    cyl(M, (0, 0, .78), (0, 0, 1.12), .11, .01, "eld", 5); cyl(M, (0, 0, .78), (0, 0, .62), .11, .01, "eld", 5)
    M.lights.append(((0, 0, .95), "eld", 22)); return M
MAT["plaster"] = material("plaster", "6f6250", .95, 0, 5, .5, .5)

def tube(M, pts, rs, mat, n=7):
    for i in range(len(pts) - 1): cyl(M, pts[i], pts[i + 1], rs[i], rs[i + 1], mat, n, R.uniform(.8, 1.2))
def dead_tree(seed):
    M = Model(); q = random.Random(seed)
    def grow(p, d, r, ln, depth):
        pts, rs = [p], [r]
        for i in range(4):
            d = (d + Vector([q.uniform(-.28, .28) for _ in range(3)]) + Vector((0, 0, .05))).normalized(); p = p + d * ln / 4; pts.append(p); rs.append(r * (1 - .12 * (i + 1)))
        tube(M, pts, rs, "bark", max(4, 9 - depth * 2))
        if depth < 4:
            for _ in range(3 if depth < 2 else 2):
                nd = (d + Vector([q.uniform(-.95, .95), q.uniform(-.95, .95), q.uniform(-.2, .5)])).normalized(); grow(p, nd, rs[-1] * .72, ln * q.uniform(.55, .8), depth + 1)
    grow(Vector((0, 0, -.05)), Vector((q.uniform(-.2, .2), q.uniform(-.2, .2), 1)), .12, .85, 0)
    for k in range(5): a = k * 1.26 + q.random(); cyl(M, (0, 0, .16), (math.cos(a) * .32, math.sin(a) * .32, -.04), .07, .02, "bark", 5)
    return M
def pine(seed):
    M = Model(); q = random.Random(seed); H = q.uniform(2.3, 2.9); cyl(M, (0, 0, -.05), (0, 0, H), .085, .008, "bark", 8)
    vs, fs = [], []
    n = 105
    for i in range(n):
        t = i / n; z = .3 + (H - .32) * t; ln = (.78 * (1 - t) ** .8 + .05) * q.uniform(.65, 1.12); a = i * 2.4 + q.uniform(-.4, .4); out = Vector((math.cos(a), math.sin(a), 0)); side = Vector((-out.y, out.x, 0))
        k = int(ln / .017)
        for j in range(k):
            u = j / k; p = Vector((0, 0, z)) + out * ln * u + Vector((0, 0, -.42 * ln * u * u - .06 * u + .04))
            for s in (-1, 1):
                w = (.17 * (1 - u) + .06) * q.uniform(.7, 1.2); d = (side * s + out * .75 + Vector((0, 0, q.uniform(-.55, .15)))).normalized() * w; e = out * .013
                o = len(vs); vs += [p - e, p + e, p + d]; fs.append((o, o + 1, o + 2))
    M.add(vs, fs, "needle", 1)
    return M
def boulder(seed, sub=6):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub); o = bpy.context.object; me = o.data; off = Vector((seed * 7.1, 3, 1)); q = random.Random(seed)
    cuts = [(Vector([q.gauss(0, 1) for _ in range(3)]).normalized(), q.uniform(.55, .85)) for _ in range(12)]
    for v in me.vertices:
        p = v.co.copy()
        for n, d in cuts:
            e = p.dot(n) - d
            if e > 0: p -= n * e * .92
        p *= 1 + .16 * noise.fractal(p * 1.5 + off, 1, 2, 5) ; p += p.normalized() * .035 * noise.fractal(p * 7 + off, .8, 2, 4); p.z *= .8; v.co = p
    a = me.attributes.new("tone", 'FLOAT', 'POINT'); a.data.foreach_set("value", [1.] * len(me.vertices)); me.materials.append(MAT["rock"]); bpy.data.objects.remove(o); return me

def lathe(M, prof, mat, folds=0, amp=0., n=48, c=(0, 0), tone=1., squash=.8):
    vs = []
    for k, (r, z) in enumerate(prof):
        for i in range(n):
            a = i * 2 * math.pi / n; f = 1 + amp * (1 - k / len(prof)) * math.sin(a * folds + .6 * math.sin(a * 3 + k * .3)) if folds else 1
            vs.append((c[0] + math.cos(a) * r * f, c[1] + math.sin(a) * r * f * squash, z))
    m = len(prof); M.add(vs, [(k*n+i, k*n+(i+1)%n, (k+1)*n+(i+1)%n, (k+1)*n+i) for k in range(m-1) for i in range(n)] + [tuple((m-1)*n+i for i in range(n))], mat, tone)
def ball(M, c, r, mat, tone=1., sx=1, sy=1, sz=1, n=16):
    vs, fs = [], []
    for j in range(n // 2 + 1):
        for i in range(n): t, a = math.pi * j / (n // 2), 2 * math.pi * i / n; vs.append((c[0] + r*sx*math.sin(t)*math.cos(a), c[1] + r*sy*math.sin(t)*math.sin(a), c[2] + r*sz*math.cos(t)))
    for j in range(n // 2):
        for i in range(n): fs.append((j*n+i, (j+1)*n+i, (j+1)*n+(i+1)%n, j*n+(i+1)%n))
    M.add(vs, fs, mat, tone)

# ---------- more buildings ----------
for n_, a_ in dict(mana=("1c7fe0", 2.2), ember=("ff6a18", 3.0), doorway=("ff8a35", 1.1)).items(): MAT[n_] = glow(n_, *a_)
MAT.update(red=material("red", "6e1712", .9, 0, 24, .5, .35, moss=False), log=material("log", "4a3524", .9, 0, 9, 1, .7, stretch=(1, 1, .2)),
    straw=material("straw", "6b5530", .95, 0, 6, .2, .5), bone=material("bone", "b8a98a", .7, 0, 12, .4, .4, moss=False), hide=material("hide", "4a3626", .95, 0, 5, .8, .7),
    orc=material("orc", "5d6b3c", .6, 0, 16, .5, .35, moss=False), goblin=material("goblin", "67812f", .6, 0, 18, .5, .35, moss=False), ogre=material("ogre", "8d7350", .65, 0, 9, .6, .4, moss=False),
    tan=material("tan", "7d6340", .95, 0, 24, .5, .4, moss=False), hair=material("hair", "2a1a10", .9, 0, 30, .6, .5, moss=False), nugget=material("nugget", "e0a020", .32, 1, 9, .6, .3, moss=False))
def well():
    M = Model()
    for r, z, n in ((.95, .07, 22), (.8, .2, 19), (.78, .35, 19)):
        for k in range(n): a = (k + z * 3) * 2 * math.pi / n; box(M, (math.cos(a) * r, math.sin(a) * r, z), (.22, 2 * math.pi * r / n - .012, .145), "stone", rz(a), .012)
    cyl(M, (0, 0, 0), (0, 0, .12), .85, .85, "stone", 24, .6); cyl(M, (0, 0, .12), (0, 0, .33), .68, .68, "mana", 24, 1)
    for k in range(4):
        a = k * math.pi / 2; c = Vector((math.cos(a) * .78, math.sin(a) * .78, .42)); z = 0
        while z < .95: box(M, c + Vector((0, 0, z + .08)), (.19, .19, .155), "stone", rz(a), .012); z += .165
        box(M, c + Vector((0, 0, 1.04)), (.27, .27, .09), "stone", rz(a), .008); cyl(M, c + Vector((0, 0, 1.08)), c + Vector((0, 0, 1.3)), .06, .005, "mana", 5)
        timber(M, c + Vector((0, 0, .96)), Vector((0, 0, 1.75)), .06)
    cyl(M, (0, 0, 1.0), (0, 0, 1.5), .15, .01, "mana", 6); cyl(M, (0, 0, 1.0), (0, 0, .72), .15, .01, "mana", 6)
    M.lights.append(((0, 0, .62), "mana", 12)); M.lights.append(((.2, -.2, 1.2), "mana", 6)); return M
def refinery():
    M = Model(); a, b = .8, .75; o = .35
    wall(M, (-a - o, -b + .3), (a - o, -b + .3), 0, 1.0, [(.25, .47, .45, .75)]); wall(M, (a - o, -b + .3), (a - o, b + .3), 0, 1.0); wall(M, (a - o, b + .3), (-a - o, b + .3), 0, 1.0); wall(M, (-a - o, b + .3), (-a - o, -b + .3), 0, 1.0)
    window(M, (-a - o + .36, -b + .27, .6), 0); door(M, (.0 - o + .35, -b + .26, 0), 0, .46, .72); gable(M, -a - o, a - o, -b + .3, b + .3, 1.0, .85)
    c = (.95, .35); rtower(M, c, .46, 0, 2.7, .38, True, ())   # furnace
    for an in (-1.1, -.25): box(M, (c[0] + math.cos(an) * .5, c[1] + math.sin(an) * .5, .26), (.12, .24, .36), "ember", rz(an), tone=1); M.lights.append(((c[0] + math.cos(an) * .8, c[1] + math.sin(an) * .8, .35), "fire", 6))
    cyl(M, (*c, 2.6), (*c, 2.74), .2, .2, "ember", 12)
    for x, y, n in ((.95, -.85, 34), (-.9, -1.05, 22)):   # ore heaps
        for _ in range(n): d = R.random() * .32; t = R.random() * 6.3; ball(M, (x + math.cos(t) * d, y + math.sin(t) * d, (.32 - d) * .7), R.uniform(.045, .1), R.choice(("nugget", "nugget", "rock")), R.uniform(.7, 1.2), 1, 1, .8, 6)
    for i in range(3): cyl(M, (.1 + i * .27, -1.05 + (i % 2) * .1, 0), (.1 + i * .27, -1.05 + (i % 2) * .1, .3), .12, .12, "log", 12, .9)
    return M
def logs(M, pts, h, r=.075, spike=.18):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = max(1, int(math.hypot(x1 - x0, y1 - y0) / (r * 1.95)))
        for i in range(n): t = i / n; x, y = x0 + (x1 - x0) * t + R.uniform(-.01, .01), y0 + (y1 - y0) * t + R.uniform(-.01, .01); k = h * R.uniform(.92, 1.08); q = r * R.uniform(.85, 1.1); tn = R.uniform(.6, 1.3); cyl(M, (x, y, 0), (x + R.uniform(-.02, .02), y, k), q, q * .9, "log", 8, tn); cyl(M, (x, y, k), (x, y, k + spike), q * .9, .005, "log", 8, tn * 1.3)
def tusk(M, p, d, ln=.8, r=.07):
    p = Vector(p); d = Vector(d).normalized()
    for i in range(6): q = p + d * ln / 6; cyl(M, p, q, r * (1 - i / 6), r * (1 - (i + 1) / 6) + .003, "bone", 8, 1); p = q; d = (d + Vector((0, 0, .22)) - Vector((d.x, d.y, 0)) * .18).normalized()
def skull(M, p, r=.09): p = Vector(p); ball(M, p, r, "bone", 1, 1, 1, .95); box(M, p + Vector((0, -r * .55, -r * .75)), (r * 1.1, r, r * .7), "bone", tone=.9); [ball(M, p + Vector((s * r * .4, -r * .85, -.005)), r * .27, "dark", 1, 1, 1, 1, 8) for s in (-1, 1)]
def thatch(M, c, r, z, h, n=9000):
    vs, fs = [], []; cyl(M, (*c, z), (*c, z + h), r * .96, .02, "straw", 24, .5)
    for i in range(n):
        u = 1 - math.sqrt(R.random()); a = R.random() * 6.283; rr = r * (1 - u) + .015; ln = R.uniform(.14, .3); w = .009; out = Vector((math.cos(a), math.sin(a), 0)); sd = Vector((-out.y, out.x, 0)); p = Vector((*c, z + h * u)) + out * rr
        dn = (out * r - Vector((0, 0, h))).normalized() * ln + sd * R.uniform(-.05, .05) + out * R.uniform(0, .05); k = len(vs); vs += [p - sd * w, p + sd * w, p + dn + sd * w * .5, p + dn - sd * w * .5]; fs.append((k, k + 1, k + 2, k + 3))
        if i % 6 == 0: M.add(vs, fs, "straw", R.uniform(.45, 1.5)); vs, fs = [], []
def hut():
    M = Model(); n = 26; r = .72
    for i in range(n):
        a = i * 2 * math.pi / n
        if abs((a - 5.0 + math.pi) % (2 * math.pi) - math.pi) < .28: continue
        cyl(M, (math.cos(a) * r, math.sin(a) * r, 0), (math.cos(a) * r, math.sin(a) * r, .72), .088, .082, "log", 8, R.uniform(.6, 1.3))
    d = Vector((math.cos(5.0), math.sin(5.0), 0)); cyl(M, (0, 0, 0), (0, 0, .7), .66, .66, "dark", 20); box(M, d * .66 + Vector((0, 0, .3)), (.05, .36, .6), "doorway", rz(5.0), tone=.3)
    thatch(M, (0, 0), 1.0, .62, 1.05); 
    for i in range(5): a = i * 1.26; cyl(M, (0, 0, 1.5), (math.cos(a) * .16, math.sin(a) * .16, 1.95 + R.uniform(-.08, .08)), .022, .014, "log", 6)
    skull(M, d * 1.0 + Vector((0, 0, .78)), .1)
    for s in (-1, 1): p = d * 1.0 + rz(5.0) @ Vector((0, s * .4, 0)); cyl(M, p, p + Vector((0, 0, .5)), .028, .024, "log", 6); torch(M, (p.x, p.y, .42))
    banner(M, (.72, -.62, 1.12), .8, .24, .55, "red"); cyl(M, (.75, -.65, 0), (.72, -.62, 1.2), .02, .02, "log", 6); return M
def stronghold():
    M = Model(); a, b = 1.05, .75
    logs(M, [(-a, -b), (-.28, -b)], 1.0, .085, .02); logs(M, [(.28, -b), (a, -b), (a, b), (-a, b), (-a, -b)], 1.0, .085, .02)
    box(M, (0, 0, .5), (2 * a - .05, 2 * b - .05, 1.0), "dark", tone=1); box(M, (0, -b - .0, .4), (.5, .06, .8), "doorway", tone=.3)
    gable(M, -a, a, -b, b, 1.0, 1.35, .2, "hide")
    for x in (-a - .16, a + .16): 
        for s in (-1, 1): timber(M, (x, s * (b + .22), .9), (x, -s * .22, 2.72), .1)
        skull(M, (x + .05, -.05, 2.15), .13)
    logs(M, [(a + .02, -b), (a + .02, b)], 1.45, .08, .15)
    for s in (-1, 1): tusk(M, (s * .42, -b - .2, 0), (s * .55, -.35, 1), 1.15, .085); torch(M, (s * .4, -b - .32, .5)); cyl(M, (s * .4, -b - .32, 0), (s * .4, -b - .32, .55), .03, .025, "log", 6)
    skull(M, (0, -b - .28, 1.0), .16); banner(M, (-.72, -b - .16, .98), 0, .26, .68, "red"); banner(M, (.72, -b - .16, .98), 0, .26, .68, "red")
    logs(M, [(-1.42, -.3), (-1.42, 1.38), (1.42, 1.38), (1.42, .2)], .7, .07); logs(M, [(1.42, -.7), (1.42, -1.38), (.75, -1.38)], .55, .07); logs(M, [(-.8, -1.38), (-1.42, -1.38), (-1.42, -.9)], .55, .07)
    M.lights.append(((0, -b - .3, .4), "fire", 5)); return M
def gold(n, seed):
    M = Model(); q = random.Random(seed)
    for i in range(n):
        d = .42 * math.sqrt(q.random()); t = q.random() * 6.3; r = q.uniform(.05, .13); p = Vector((math.cos(t) * d, math.sin(t) * d, r * .45 + (.42 - d) * .22 * (n > 14)))
        kind = "rock" if q.random() < .3 else "nugget"; k = q.randint(4, 6); up = Vector((q.uniform(-.7, .7), q.uniform(-.7, .7), 1)).normalized()
        cyl(M, p - up * r * .5, p + up * r * .5, r, r * .75, kind, k, q.uniform(.6, 1.2)); cyl(M, p + up * r * .5, p + up * r * 1.15, r * .75, r * .15, kind, k, q.uniform(.7, 1.3))
    return M

# ---------- people and monsters ----------
# Frames: 0 stand, 1-6 walk, 7-10 attack (wind up, raise, strike, recover). Figures face -y, about .85 tall.
FRAMES = 11
def pose(f):
    w = (f - 1) * math.pi / 3 if 1 <= f <= 6 else None; at = f - 7 if f >= 7 else None
    feet = {}
    for s in (-1, 1):
        if w is not None: feet[s] = (-s * math.sin(w) * .125, max(0, s * math.cos(w)) * .055)
        elif at is not None: feet[s] = (s * .06 * (1 + .6 * (at >= 2)), 0)
        else: feet[s] = (s * .035, 0)
    return dict(w=w, at=at, feet=feet, sw=math.sin(w) if w is not None else 0, bob=-.014 * abs(math.sin(w)) if w is not None else 0, lean=[.02, -.05, .24, .16][at] if at is not None else (.04 if w is not None else 0))
def bend(a, b, ln, d):
    a, b = Vector(a), Vector(b); h = math.sqrt(max(0, (ln / 2) ** 2 - ((b - a).length / 2) ** 2)); return (a + b) / 2 + Vector(d).normalized() * h
def leg(M, s, P, hip, r, up, low, boot, wide=.062):
    fy, fz = P["feet"][s]; foot = Vector((s * wide * 1.05, fy, .06 + fz)); h = Vector((s * wide * .85, 0, hip)); k = bend(h, foot, (hip - .05) * 1.03, (0, -1, 0))
    cyl(M, h, k, r * 1.25, r, up, 10, .9); ball(M, k, r * 1.02, low, .9, 1, 1, 1.1, 10); cyl(M, k, foot, r * .98, r * .72, low, 10, .8); ball(M, foot + Vector((0, -.035, -.025)), r * 1.15, boot, .9, .9, 1.75, .75, 10)
def arm(M, s, sh, hand, r, up, low, skin, ln=.33):
    e = bend(sh, hand, ln, (s * .8, .7, -.7)); cyl(M, sh, e, r * 1.1, r * .95, up, 9, .85); ball(M, e, r * .95, up, .85, n=8); cyl(M, e, hand, r * .95, r * .75, low, 9, .9); ball(M, hand, r * .95, skin, 1, n=8)
def finish(M, P, z0=.4):
    M.v = [(x, y - P["lean"] * max(0, z - z0), z + P["bob"] * min(1, z / z0)) for x, y, z in M.v]
    for k, p in M.marks.items(): M.marks[k] = Vector((p[0], p[1] - P["lean"] * max(0, p[2] - z0), p[2] + P["bob"]))
    return M
def swing(P, big=False):
    """Hand position and weapon direction for a one or two handed swing."""
    if P["at"] is None: h, d = ((.18, -.14 + .05 * P["sw"], .45), (.12, -.35, .55)) if not big else ((.14, -.2, .42 + .015 * P["sw"]), (-.42, -.18, .8))
    else: h, d = [((.23, -.02, .6), (.15, .1, .9)), ((.17, .03, .76), (.0, .75, .65)), ((.09, -.27, .54), (-.12, -.95, -.12)), ((.0, -.25, .38), (-.55, -.65, -.42))][P["at"]]
    return Vector(h), Vector(d).normalized()
def blade(M, h, d, ln=.42, w=.03, mat="iron"):
    m = d.to_track_quat('Z', 'Y').to_matrix(); box(M, h + d * (ln / 2 + .04), (w, .008, ln), mat, m, tone=1.5); box(M, h + d * .04, (.11, .024, .018), "gold", m, tone=.8); cyl(M, h - d * .06, h + d * .04, .011, .011, "leather", 6)

def staff_pose(P, thrust):
    at = P["at"]; sw = P["sw"]
    if at is None: return Vector((-.2, -.18 - .05 * sw, 0 if P["w"] is None else .03)), Vector((-.215, -.2 - .02 * sw, .92))
    return [(Vector((-.21, -.2, .05)), Vector((-.2, -.02, .95))), (Vector((-.2, -.22, .18)), Vector((-.2, .06, 1.08))), (Vector((-.18, .02, .36)), Vector((-.1, -.6, .42 if thrust else .86))), (Vector((-.2, -.08, .16)), Vector((-.16, -.4, .93)))][at]
def warlock(f):
    M, P = Model(), pose(f); sw = P["sw"]
    prof = [(.2, 0), (.18, .05), (.15, .2), (.118, .36), (.095, .46), (.115, .55), (.118, .61), (.075, .67), (.04, .69)]; o = len(M.v)
    for s in (-1, 1): fy, fz = P["feet"][s]; ball(M, (s * .06, fy * 1.25 - .06, .03 + fz * .5), .045, "leather", .8, .9, 1.7, .7, 10)
    n0 = len(M.v); lathe(M, prof, "cloth", 11, .16)
    for i in range(n0, len(M.v)):   # the hem follows the feet
        x, y, z = M.v[i]; k = max(0, 1 - z / .42); s = 1 if x > 0 else -1; g = min(1, abs(x) / .1) * s; M.v[i] = (x, y - g * sw * .075 * k * (1 if y < 0 else -.4) + .035 * k * (P["w"] is not None), z)
    lathe(M, [(.104, .44), (.106, .48)], "leather"); lathe(M, [(.155, .52), (.14, .62), (.055, .7)], "cloth", 7, .1, tone=.65)
    ball(M, (0, .01, .74), .074, "cloth", .8, 1, 1.1, 1.25); ball(M, (0, .065, .79), .045, "cloth", .8, .8, 1.5, .9); ball(M, (0, -.038, .73), .055, "dark", 1, .82, .9, 1.1)
    for s in (-1, 1): ball(M, (s * .018, -.086, .738), .005, "eld")
    a, b = staff_pose(P, False); g = a.lerp(b, .52 if P["at"] != 2 else .3); other = Vector((.19, -.16 + .05 * sw, .44)) if P["at"] is None else [Vector((.17, -.2, .5)), Vector((.16, -.2, .62)), Vector((.14, -.36, .62)), Vector((.17, -.24, .5))][P["at"]]
    for s, h in ((-1, g), (1, other)): cyl(M, (s * .1, 0, .6), Vector((s * .1, 0, .6)).lerp(h, .93), .05, .07, "cloth", 10, .85); ball(M, h, .028, "skin", n=8)
    d = (b - a).normalized(); cyl(M, a, b, .014, .018, "wood", 7); m = d.to_track_quat('Z', 'Y')
    for k in range(3): cyl(M, b - d * .02, b + d * .09 + m @ Vector((.055 * math.cos(k * 2.1), .055 * math.sin(k * 2.1), 0)), .012, .004, "wood", 5)
    c = b + d * .065; cyl(M, c - d * .05, c + d * .005, .008, .036, "eld", 7); cyl(M, c + d * .005, c + d * .07, .036, .004, "eld", 7); M.marks["tip"] = c; return finish(M, P)
def fighter(f):
    M, P = Model(), pose(f)
    for s in (-1, 1):
        leg(M, s, P, .4, .043, "leather", "iron", "leather")
        for k in range(3): ball(M, (s * (.125 + k * .012), 0, .645 - k * .03), .055 - k * .004, "iron", 1.1 - k * .15, 1, 1.1, .62, 12)
    lathe(M, [(.115, .39), (.1, .46), (.118, .56), (.112, .63), (.045, .67)], "iron", tone=.8, squash=.68)
    lathe(M, [(.15, .24), (.125, .34), (.106, .44), (.122, .56), (.108, .635)], "blue", 8, .13, squash=.8); lathe(M, [(.112, .425), (.112, .46)], "leather", squash=.82)
    vs = []; n = 9; back = .1 + .1 * (P["w"] is not None)
    for j in range(n + 1):
        for i in range(9): u = i / 8 - .5; t = j / n; vs.append((u * (.2 + .16 * t), .085 + back * t + .02 * math.sin(i * 2.1 + (P["w"] or 0)) * t - .25 * u * u, .64 - .5 * t))
    M.add(vs, [(j*9+i, j*9+i+1, j*9+i+10, j*9+i+9) for j in range(n) for i in range(8)], "blue", .6)
    lathe(M, [(.048, .67), (.058, .7), (.06, .76), (.052, .805), (.028, .835), (.004, .85)], "iron", squash=1.1); box(M, (0, -.062, .755), (.075, .02, .014), "dark", tone=1); box(M, (0, -.066, .735), (.014, .02, .07), "iron", tone=1.3)
    h, d = swing(P); arm(M, 1, (.135, 0, .62), h, .034, "leather", "iron", "leather"); blade(M, h, d)
    sh = Vector((-.165, -.1 - .03 * P["sw"], .46 + (.05 if P["at"] is not None else 0))); arm(M, -1, (-.135, 0, .62), sh, .034, "leather", "iron", "leather")
    vs = []; pts = [(-.12, .16), (0, .185), (.12, .16), (.125, .02), (.075, -.13), (0, -.23), (-.075, -.13), (-.125, .02)]; q = rz(-.35); c = sh + Vector((-.02, -.06, .01))
    for k, y in ((1, 0), (1, -.022), (.86, -.03)): vs += [c + q @ Vector((x * k, y + x * x * 1.6, z * k)) for x, z in pts]
    f8 = lambda o: [(o+i, o+(i+1)%8, o+8+(i+1)%8, o+8+i) for i in range(8)]
    M.add(vs, f8(0) + f8(8) + [tuple(range(8))], "iron", .9); M.add([Vector(v) + q @ Vector((0, -.002, 0)) for v in vs[16:]], [tuple(range(8))[::-1]], "blue", 1.1); ball(M, c + q @ Vector((0, -.035, .02)), .03, "iron", 1.2, 1, .7, 1, 10)
    return finish(M, P)
def commoner(f):
    M, P = Model(), pose(f)
    for s in (-1, 1): leg(M, s, P, .4, .037, "leather", "leather", "leather")
    lathe(M, [(.135, .25), (.115, .34), (.095, .45), (.112, .56), (.105, .63), (.04, .67)], "tan", 9, .13, squash=.75); lathe(M, [(.1, .43), (.1, .455)], "leather", squash=.8)
    ball(M, (0, -.005, .74), .056, "skin", 1, .95, 1, 1.2); ball(M, (0, .014, .76), .06, "hair", 1, 1, 1, 1.05); ball(M, (0, -.062, .733), .01, "skin", 1, n=8)
    lathe(M, [(.12, .782), (.115, .79), (.05, .8), (.045, .85), (.01, .862)], "straw", squash=1)
    a, b = staff_pose(P, True); b = b + (b - a).normalized() * -.03; g = a.lerp(b, .5 if P["at"] != 2 else .28); d = (b - a).normalized(); m = d.to_track_quat('Z', 'Y')
    arm(M, -1, (-.12, 0, .61), g, .03, "tan", "tan", "skin"); o = Vector((.16, -.08 + .09 * P["sw"], .4)) if P["at"] is None else a.lerp(b, .62 if P["at"] == 2 else .75); arm(M, 1, (.12, 0, .61), o, .03, "tan", "tan", "skin")
    cyl(M, a, b, .012, .012, "wood", 6)
    for k in (-1, 0, 1): cyl(M, b, b + d * .04 + m @ Vector((k * .045, 0, 0)), .008, .007, "iron", 5); cyl(M, b + d * .04 + m @ Vector((k * .045, 0, 0)), b + d * .17 + m @ Vector((k * .045, 0, 0)), .007, .002, "iron", 5)
    return finish(M, P)
def goblin(f):
    M, P = Model(), pose(f); P["lean"] += .22
    for s in (-1, 1): leg(M, s, P, .33, .034, "goblin", "goblin", "leather", .075)
    lathe(M, [(.14, .2), (.115, .3), (.1, .38), (.125, .48), (.115, .55), (.04, .6)], "leather", 7, .2, squash=.8); lathe(M, [(.11, .35), (.11, .38)], "iron", squash=.85, tone=.5)
    ball(M, (0, -.03, .67), .088, "goblin", 1, 1.05, 1, .95); cyl(M, (0, -.1, .665), (0, -.19, .635), .024, .006, "goblin", 7, 1.1); box(M, (0, -.105, .622), (.09, .03, .012), "dark", tone=1)
    for s in (-1, 1): cyl(M, (s * .07, -.02, .68), (s * .26, .04, .75), .036, .003, "goblin", 6, .9); ball(M, (s * .035, -.112, .69), .012, "window", n=6); ball(M, (s * .12, 0, .54), .05, "iron", .6, 1, 1, .7, 10)
    h, d = swing(P); h.z -= .06; arm(M, 1, (.12, 0, .53), h, .028, "goblin", "goblin", "goblin", .36); blade(M, h, d, .32, .045); arm(M, -1, (-.12, 0, .53), (-.18, -.1 - .07 * P["sw"], .36), .028, "goblin", "goblin", "goblin", .34)
    c = Vector((-.2, -.15 - .07 * P["sw"], .37)); cyl(M, c, c + Vector((-.01, -.022, 0)), .13, .125, "wood", 16, 1.3); cyl(M, c + Vector((-.01, -.022, 0)), c + Vector((-.012, -.045, 0)), .035, .02, "iron", 10); return finish(M, P, .3)
def orc(f):
    M, P = Model(), pose(f); P["lean"] += .08
    for s in (-1, 1): leg(M, s, P, .4, .056, "hide", "orc", "leather", .078)
    lathe(M, [(.15, .25), (.14, .34), (.13, .42), (.165, .53), (.17, .61), (.1, .68)], "orc", squash=.72); lathe(M, [(.165, .22), (.15, .34), (.138, .42)], "hide", 9, .15, squash=.78); lathe(M, [(.142, .41), (.142, .455)], "leather", squash=.78)
    timber(M, (-.13, -.115, .62), (.11, -.115, .44), .03, .6)
    ball(M, (0, -.045, .75), .072, "orc", 1, 1, 1.05, 1.1); ball(M, (0, -.085, .712), .05, "orc", 1, 1.15, .8, .7); box(M, (0, -.115, .77), (.085, .02, .014), "dark", tone=1)
    for s in (-1, 1):
        cyl(M, (s * .032, -.115, .705), (s * .038, -.135, .75), .011, .002, "bone", 6); cyl(M, (s * .06, -.02, .75), (s * .12, .02, .78), .022, .003, "orc", 5); ball(M, (s * .175, 0, .635), .085, "iron" if s > 0 else "hide", .7, 1, 1, .85, 12)
        for k in range(3): cyl(M, (s * .19, (k - 1) * .05, .68), (s * .25, (k - 1) * .07, .75), .016, .002, "bone", 5)
    ball(M, (0, .02, .8), .05, "hair", 1, .8, 1.3, .8); cyl(M, (0, .03, .84), (0, .13, .72), .025, .008, "hair", 6)
    h, d = swing(P, True); o = h - d * .2; arm(M, 1, (.17, 0, .61), h, .045, "orc", "orc", "orc", .36); arm(M, -1, (-.17, 0, .61), o + Vector((-.03, 0, 0)), .045, "orc", "leather", "orc", .42)
    cyl(M, h - d * .3, h + d * .42, .016, .016, "wood", 7); m = d.to_track_quat('Z', 'Y').to_matrix(); c = h + d * .34
    for s in (-1, 1): M.add([c + m @ Vector(v) for v in ((0, s * .015, -.05), (0, s * .015, .05), (0, s * .15, .12), (0, s * .18, 0), (0, s * .15, -.12), (.018, s * .015, 0), (-.018, s * .015, 0))], [(5, 1, 2, 3), (5, 3, 4, 0), (6, 3, 2, 1), (6, 0, 4, 3)], "iron", 1.3)
    return finish(M, P)
def ogre(f):
    M, P = Model(), pose(f); P["lean"] += .06
    for s in (-1, 1): leg(M, s, P, .34, .072, "ogre", "ogre", "ogre", .1)
    lathe(M, [(.17, .24), (.205, .34), (.21, .43), (.19, .54), (.175, .63), (.09, .7)], "ogre", squash=.88); lathe(M, [(.2, .16), (.215, .3), (.212, .36)], "hide", 8, .18, squash=.9); lathe(M, [(.218, .35), (.218, .39)], "leather", squash=.9); skull(M, (0, -.2, .36), .045)
    ball(M, (0, -.05, .77), .078, "ogre", 1, 1, 1, 1.05); ball(M, (0, -.085, .735), .058, "ogre", .95, 1.15, .85, .65); box(M, (0, -.122, .79), (.1, .025, .018), "ogre", tone=.5); box(M, (0, -.128, .73), (.07, .02, .01), "dark", tone=1); ball(M, (0, -.128, .765), .017, "ogre", n=8)
    for s in (-1, 1): ball(M, (s * .19, 0, .64), .082, "ogre", 1, 1, 1, .95, 12); ball(M, (s * .032, -.125, .783), .007, "window", n=6); cyl(M, (s * .035, -.13, .725), (s * .037, -.14, .755), .01, .002, "bone", 5); cyl(M, (s * .07, -.03, .77), (s * .115, -.01, .785), .02, .006, "ogre", 6)
    cyl(M, (.19, -.13, .62), (-.15, -.17, .42), .018, .018, "leather", 6); ball(M, (-.19, .02, .67), .1, "hide", 1, 1, 1, .7, 14)
    h, d = swing(P); h = Vector((h.x * 1.35, h.y * 1.15, h.z)); arm(M, 1, (.2, 0, .63), h, .058, "ogre", "ogre", "ogre", .4); arm(M, -1, (-.2, 0, .63), (-.27, -.1 - .1 * P["sw"], .38), .058, "ogre", "leather", "ogre", .38)
    cyl(M, h - d * .1, h + d * .15, .024, .035, "log", 8); cyl(M, h + d * .15, h + d * .5, .035, .075, "log", 9); m = d.to_track_quat('Z', 'Y')
    for k in range(8): c = h + d * (.28 + .06 * (k % 4)); e = m @ Vector((math.cos(k * 2.4), math.sin(k * 2.4), 0)); cyl(M, c + e * .04, c + e * .13, .015, .002, "iron", 5)
    return finish(M, P)
def wagon(f, full):
    """f 0-3: a pony pulling a cart, one step of the walk."""
    M = Model(); w = f * math.pi / 2; turn = f * math.pi / 12
    box(M, (0, .28, .3), (.44, .72, .05), "wood", None, .004, .8)
    for s in (-1, 1):
        for k in range(3): box(M, (s * .23, .28, .36 + k * .075), (.03, .74, .068), "wood", None, .006)
        for y in (.05, .5):
            c = Vector((s * .29, y, .2))
            for k in range(14): a = k * math.pi / 7 + turn; box(M, c + Vector((0, math.cos(a) * .18, math.sin(a) * .18)), (.035, .035, .085), "wood", Matrix.Rotation(a, 3, 'X'), .002, .7)
            for k in range(6): a = k * math.pi / 3 + turn; cyl(M, c, c + Vector((0, math.cos(a) * .17, math.sin(a) * .17)), .012, .01, "wood", 5)
            cyl(M, c - Vector((.03, 0, 0)), c + Vector((.03, 0, 0)), .035, .035, "iron", 8)
        timber(M, (s * .12, -.06, .3), (s * .13, -.62, .36), .025)
    for y in (-.08, .64): 
        for k in range(3): box(M, (0, y, .36 + k * .075), (.45, .03, .068), "wood", None, .006)
    for k in range(3): cyl(M, (.24, .0 + k * .28, .3), (.24, .0 + k * .28, .6), .016, .016, "iron", 5); cyl(M, (-.24, .0 + k * .28, .3), (-.24, .0 + k * .28, .6), .016, .016, "iron", 5)
    if full:
        q = random.Random(2)
        for _ in range(60): x, y = q.uniform(-.18, .18), q.uniform(-.02, .58); ball(M, (x, y, .46 + .18 * (1 - (x / .2) ** 2) * (1 - ((y - .28) / .34) ** 2)), q.uniform(.035, .065), "nugget", q.uniform(.7, 1.3), 1, 1, .8, 6)
    ball(M, (0, -.42, .43), .13, "leather", 1.7, .85, 1.75, 1); ball(M, (0, -.58, .44), .115, "leather", 1.7, .85, 1, 1.05)
    cyl(M, (0, -.62, .47), (0, -.76, .66), .085, .055, "leather", 10, 1.7); ball(M, (0, -.8, .67), .058, "leather", 1.7, .85, 1.2, 1); cyl(M, (0, -.82, .67), (0, -.93, .585), .048, .034, "leather", 9, 1.6)
    for s in (-1, 1): cyl(M, (s * .03, -.77, .71), (s * .04, -.77, .79), .02, .003, "leather", 5, 1.5)
    for k in range(6): t = k / 5; ball(M, (0, -.585 - .16 * t, .56 + .17 * t), .034, "hair", 1, .5, 1, 1.2, 8)
    cyl(M, (0, -.2, .5), (0, -.13, .25), .03, .012, "hair", 6); lathe(M, [(0, 0), (.001, .001)], "hair", n=3)
    for i, (s, y) in enumerate(((-1, -.6), (1, -.6), (1, -.26), (-1, -.26))):
        ph = w + (0 if i % 2 else math.pi); fy = y + .09 * math.sin(ph); fz = .03 + max(0, math.cos(ph)) * .04; h = Vector((s * .065, y, .38)); k = bend(h, (s * .065, fy, fz), .37, (0, -1 if y < -.4 else 1, 0)); cyl(M, h, k, .045, .028, "leather", 8, 1.6); cyl(M, k, (s * .065, fy, fz), .028, .022, "leather", 8, 1.4); cyl(M, (s * .065, fy, fz + .02), (s * .065, fy - .01, fz - .03), .028, .034, "dark", 8)
    return M

# ---------- the other classes ----------
for n_, c_ in dict(cream="a89c80", crimson="701a12", teal="1d5a55", saffron="a5561c", ranger="2c4320", shadow="232329", navy="1c3170").items():
    MAT[n_] = material(n_, c_, .92, 0, 26, .5, .35, moss=False)
MAT.update(silver=material("silver", "a2a2a6", .42, .7, 16, .4, .5, moss=False), white=material("white", "b9b4aa", .9, 0, 30, .6, .3, moss=False),
    redhair=material("redhair", "6e2c10", .9, 0, 30, .6, .5, moss=False), frost=glow("frost", "4aa8ff", 9), holy=glow("holy", "ffcf6a", 9), song=glow("song", "d65cff", 9), leaf=glow("leaf", "b8ff3a", 6))

def head(M, hair="hair", beard=None, bald=False):
    ball(M, (0, -.005, .745), .056, "skin", 1, .95, 1, 1.2); ball(M, (0, -.062, .737), .011, "skin", 1, n=8); cyl(M, (0, 0, .64), (0, 0, .71), .032, .03, "skin", 8)
    for s in (-1, 1): ball(M, (s * .021, -.054, .757), .007, "dark", n=6); ball(M, (s * .054, 0, .745), .014, "skin", .9, .6, 1, 1.3, 8)
    if not bald: ball(M, (0, .016, .768), .061, hair, 1, 1, 1, 1.02)
    if beard: ball(M, (0, -.036, .705), .046, beard, 1, 1, .8, 1.1); cyl(M, (0, -.05, .7), (0, -.085, .56), .04, .004, beard, 8)
def robe(M, P, mat, sash="leather", folds=11, wide=1.):
    sw = P["sw"]
    for s in (-1, 1): fy, fz = P["feet"][s]; ball(M, (s * .06, fy * 1.25 - .06, .03 + fz * .5), .045, "leather", .8, .9, 1.7, .7, 10)
    n0 = len(M.v); lathe(M, [(.19 * wide, 0), (.172 * wide, .05), (.145 * wide, .2), (.115, .36), (.093, .46), (.112, .55), (.114, .61), (.07, .66), (.035, .68)], mat, folds, .15)
    for i in range(n0, len(M.v)):
        x, y, z = M.v[i]; k = max(0, 1 - z / .42); s = 1 if x > 0 else -1; g = min(1, abs(x) / .1) * s; M.v[i] = (x, y - g * sw * .075 * k * (1 if y < 0 else -.4) + .035 * k * (P["w"] is not None), z)
    lathe(M, [(.101, .435), (.103, .475)], sash)
def sleeve(M, s, h, mat, skin="skin", r=.062): cyl(M, (s * .1, 0, .6), Vector((s * .1, 0, .6)).lerp(Vector(h), .92), .046, r, mat, 10, .85); ball(M, h, .027, skin, n=8)
def staff(M, P, mat="wood"):
    a, b = staff_pose(P, False); g = a.lerp(b, .52 if P["at"] != 2 else .3); d = (b - a).normalized(); cyl(M, a, b, .014, .017, mat, 7)
    other = Vector((.19, -.16 + .05 * P["sw"], .44)) if P["at"] is None else [Vector((.17, -.2, .5)), Vector((.16, -.2, .62)), Vector((.14, -.36, .62)), Vector((.17, -.24, .5))][P["at"]]
    M.marks["tip"] = b + d * .06; return g, other, b, d
def cape(M, P, mat, length=.5, wide=.2, tone=.75):
    vs = []; n = 9; back = .08 + .1 * (P["w"] is not None)
    for j in range(n + 1):
        for i in range(9): u = i / 8 - .5; t = j / n; vs.append((u * (wide + .16 * t), .085 + back * t + .02 * math.sin(i * 2.1 + (P["w"] or 0)) * t - .25 * u * u, .645 - length * t))
    M.add(vs, [(j*9+i, j*9+i+1, j*9+i+10, j*9+i+9) for j in range(n) for i in range(8)], mat, tone)
def hood(M, mat, tone=.9):
    ball(M, (0, .012, .75), .073, mat, tone, 1, 1.08, 1.18); ball(M, (0, .06, .79), .04, mat, tone, .8, 1.4, .9); lathe(M, [(.135, .56), (.12, .63), (.05, .69)], mat, 7, .1, tone=tone * .85)

def wizard(f):
    M, P = Model(), pose(f); robe(M, P, "navy", "gold"); lathe(M, [(.15, .53), (.135, .62), (.05, .685)], "navy", 6, .08, tone=.75); head(M, "white", "white")
    lathe(M, [(.135, .79), (.125, .797), (.066, .81), (.056, .86), (.036, .95)], "navy", squash=1, tone=1.1); cyl(M, (0, 0, .945), (.03, .05, 1.04), .036, .003, "navy", 12, 1.1); lathe(M, [(.068, .806), (.064, .828)], "gold", squash=1)
    g, o, b, d = staff(M, P); sleeve(M, -1, g, "navy"); sleeve(M, 1, o, "navy"); ball(M, b + d * .055, .038, "frost", n=12); m = d.to_track_quat('Z', 'Y')
    for k in range(4): e = m @ Vector((math.cos(k * 1.57), math.sin(k * 1.57), 0)); cyl(M, b, b + d * .055 + e * .045, .01, .008, "gold", 5); cyl(M, b + d * .055 + e * .045, b + d * .11 + e * .02, .008, .003, "gold", 5)
    return finish(M, P)
def druid(f):
    M, P = Model(), pose(f); robe(M, P, "ranger", "leather", 8, 1.05); hood(M, "hide", 1.3); ball(M, (0, -.03, .742), .05, "skin", 1, .9, .9, 1.1); ball(M, (0, -.05, .71), .042, "hair", 1, 1, .8, 1.1)
    for k in range(26): a = k * 2.4; z = .52 + .1 * (k % 5) / 5; r = .15 - (z - .52) * .4; p = Vector((math.cos(a) * r, math.sin(a) * r * .8, z)); cyl(M, p, p + Vector((math.cos(a) * .035, math.sin(a) * .035, -.06)), .022, .002, "ranger", 4, R.uniform(.9, 1.9))
    for s in (-1, 1):   # antlers
        p = Vector((s * .04, .0, .82)); q = p + Vector((s * .07, .02, .08)); t = q + Vector((s * .03, -.01, .1)); cyl(M, p, q, .013, .011, "bone", 6); cyl(M, q, t, .011, .003, "bone", 6); cyl(M, q, q + Vector((s * .07, -.02, .045)), .009, .002, "bone", 5); cyl(M, p.lerp(q, .5), p.lerp(q, .5) + Vector((0, -.05, .06)), .008, .002, "bone", 5)
    g, o, b, d = staff(M, P, "bark"); sleeve(M, -1, g, "ranger"); sleeve(M, 1, o, "ranger"); m = d.to_track_quat('Z', 'Y'); p = b
    for k in range(9): a = k * .75; q = b + d * (.015 + .09 * math.sin(k / 8 * 3.1)) + m @ Vector((.055 * math.sin(a), .03 * math.cos(a) - .03, 0)); cyl(M, p, q, .015, .012, "bark", 6); p = q
    ball(M, b + d * .06, .024, "leaf", n=10); return finish(M, P)
def sorcerer(f):
    M, P = Model(), pose(f); robe(M, P, "crimson", "gold"); lathe(M, [(.13, .56), (.115, .62), (.05, .675), (.066, .69)], "crimson", tone=.6); head(M, "hair")
    cyl(M, (0, .03, .78), (0, .1, .5), .06, .03, "hair", 10); lathe(M, [(.062, .79), (.063, .803)], "gold", squash=1.05)
    for x in (-.03, .03): box(M, (x, -.115 + abs(x) * .2, .27), (.012, .012, .3), "gold", tone=.8)
    at, sw = P["at"], P["sw"]
    r, l = ((.2, -.15 + .04 * sw, .5), (-.2, -.13 - .04 * sw, .47)) if at is None else [((.17, -.08, .52), (-.15, -.1, .5)), ((.2, .0, .74), (-.18, -.02, .72)), ((.08, -.33, .6), (-.07, -.33, .58)), ((.15, -.24, .52), (-.15, -.22, .5))][at]
    for s, h in ((1, Vector(r)), (-1, Vector(l))):
        sleeve(M, s, h, "crimson"); up = Vector((0, -.4 if at == 2 else 0, 1)).normalized(); big = 1.5 if at in (1, 2) else 1.
        for k in range(4): e = Vector((R.uniform(-.018, .018), R.uniform(-.018, .018), 0)); cyl(M, h + up * .025 + e, h + up * (.08 + .03 * k) * big + e * .5, .022 * big, .002, "fire", 6)
    M.marks["tip"] = Vector((0, r[1] - .03, r[2] + .05)) if at == 2 else Vector(r) + Vector((0, 0, .06)); return finish(M, P)
def cleric(f):
    M, P = Model(), pose(f); robe(M, P, "cream", "gold", 9); lathe(M, [(.14, .54), (.125, .62), (.045, .685)], "blue", 5, .06, tone=.9)
    box(M, (0, -.128, .24), (.07, .012, .36), "blue", tone=1.1); head(M, "hair"); lathe(M, [(.066, .745), (.069, .78), (.058, .82), (.03, .845), (.003, .85)], "silver", squash=1.08); box(M, (0, -.071, .79), (.02, .01, .05), "gold", tone=1)
    at = P["at"]; h, d = (Vector((.19, -.15 + .04 * P["sw"], .45)), Vector((.05, -.25, .9))) if at is None else [(Vector((.2, -.08, .56)), Vector((.1, 0, 1))), (Vector((.17, -.06, .76)), Vector((.05, .1, 1))), (Vector((.1, -.28, .72)), Vector((0, -.45, .9))), (Vector((.17, -.2, .56)), Vector((.05, -.3, .9)))][at]
    d = d.normalized(); sleeve(M, 1, h, "cream", r=.05); cyl(M, h - d * .08, h + d * .22, .012, .012, "wood", 7); c = h + d * .25; ball(M, c, .036, "holy", n=10); m = d.to_track_quat('Z', 'Y')
    for k in range(6): e = m @ Vector((math.cos(k * 1.047), math.sin(k * 1.047), 0)); box(M, c + e * .04, (.03, .008, .08), "gold", (m @ Matrix.Rotation(k * 1.047, 3, 'Z').to_quaternion()).to_matrix(), tone=1)
    M.marks["tip"] = c; sh = Vector((-.17, -.11 - .03 * P["sw"], .46)); sleeve(M, -1, sh, "cream", r=.05); q = rz(-.35); c = sh + Vector((-.02, -.05, 0)); n = q @ Vector((0, -1, 0))
    cyl(M, c, c + n * .02, .15, .145, "gold", 24, .8); cyl(M, c + n * .018, c + n * .03, .128, .12, "cream", 24, 1.2); cyl(M, c + n * .03, c + n * .045, .04, .03, "gold", 12)
    for k in range(8): a = k * math.pi / 4; e = q @ Vector((math.cos(a), 0, math.sin(a))); cyl(M, c + n * .032 + e * .045, c + n * .032 + e * .1, .012, .002, "gold", 5)
    return finish(M, P)
def bard(f):
    M, P = Model(), pose(f); at = P["at"]
    for s in (-1, 1): leg(M, s, P, .4, .037, "shadow", "cream", "leather")
    lathe(M, [(.145, .3), (.115, .37), (.095, .45), (.113, .56), (.105, .63), (.04, .67)], "teal", 9, .12, squash=.76); lathe(M, [(.099, .43), (.1, .46)], "gold", squash=.8); cape(M, P, "crimson", .42, .2, 1.); head(M, "redhair"); ball(M, (0, -.052, .708), .02, "redhair", n=8)
    lathe(M, [(.125, .79), (.12, .797), (.066, .803), (.066, .84), (.04, .86), (.003, .865)], "teal", squash=1.05, tone=.8); cyl(M, (.06, .02, .82), (.12, .1, .97), .012, .02, "cream", 6, 1.4); cyl(M, (.12, .1, .97), (.13, .17, 1.0), .02, .003, "cream", 6, 1.4)
    c = Vector((.05, -.17, .45)) if at is None else [Vector((.06, -.15, .47)), Vector((.06, -.13, .53)), Vector((.03, -.23, .53)), Vector((.05, -.18, .48))][at]; d = Vector((-.8, -.1, .5)).normalized()
    n = Vector((0, -1, .1)).normalized(); m = d.to_track_quat('Z', 'Y'); ball(M, c, .085, "wood", 2.2, 1, .5, 1.05, 16); cyl(M, c + n * .035, c + n * .046, .075, .072, "wood", 18, 3.2); cyl(M, c + n * .046, c + n * .048, .024, .024, "dark", 12)
    cyl(M, c + d * .06 + n * .035, c + d * .3 + n * .035, .014, .012, "wood", 6, 1.2); cyl(M, c + d * .3 + n * .035, c + d * .36 - n * .02, .02, .014, "wood", 6, 1.); up = .05 * math.sin((P["w"] or 0) * 2) + (.05 if at == 1 else -.04 if at == 2 else 0)
    arm(M, 1, (.115, 0, .61), c + n * .06 + Vector((.02, 0, up)), .031, "teal", "cream", "skin"); arm(M, -1, (-.115, 0, .61), c + d * .24 + n * .03, .031, "teal", "cream", "skin")
    M.marks["tip"] = c + n * .1
    if at in (1, 2):
        for k in range(3): ball(M, c + n * (.12 + .05 * k) + Vector((.06 * (k - 1), 0, .05 + .05 * k)), .014, "song", n=8)
    return finish(M, P)
def barbarian(f):
    M, P = Model(), pose(f); P["lean"] += .06
    for s in (-1, 1): leg(M, s, P, .4, .052, "skin", "hide", "hide", .074); cyl(M, (s * .078, P["feet"][s][0], .1 + P["feet"][s][1]), (s * .078, P["feet"][s][0], .2 + P["feet"][s][1]), .056, .06, "hide", 10, 1.4)
    lathe(M, [(.12, .3), (.112, .42), (.143, .53), (.15, .6), (.08, .675)], "skin", squash=.72, tone=.95); lathe(M, [(.155, .2), (.14, .33), (.12, .42)], "hide", 9, .16, squash=.8, tone=1.2); lathe(M, [(.123, .41), (.123, .455)], "leather", squash=.8); cyl(M, (0, -.1, .432), (0, -.115, .432), .03, .028, "gold", 10)
    head(M, "redhair"); ball(M, (0, .03, .755), .07, "redhair", 1, 1.05, 1, 1.15); ball(M, (0, -.04, .705), .048, "redhair", 1, 1.05, .8, 1.2); cyl(M, (0, .05, .75), (0, .11, .56), .055, .02, "redhair", 8)
    for x in (-.03, .03): box(M, (x, -.053, .74), (.012, .012, .05), "blue", tone=1.6)   # war paint
    timber(M, (-.1, -.1, .63), (.1, -.095, .46), .026, .8)
    for k in range(44): a = k * 2.4; r = .07 + .1 * R.random(); p = Vector((math.cos(a) * r * 1.15, math.sin(a) * r * .8 + .015, .69 - r * .35)); cyl(M, p, p + Vector((math.cos(a) * .045, math.sin(a) * .045, -.03)), .024, .002, "hide", 5, R.uniform(1.2, 2.2))
    h, d = swing(P, True); arm(M, 1, (.15, 0, .61), h, .042, "skin", "leather", "skin", .35); arm(M, -1, (-.15, 0, .61), h - d * .2 + Vector((-.03, 0, 0)), .042, "skin", "leather", "skin", .41)
    cyl(M, h - d * .32, h + d * .4, .014, .015, "wood", 7); m = d.to_track_quat('Z', 'Y').to_matrix(); c = h + d * .32
    for s in (-1, 1): M.add([c + m @ Vector(v) for v in ((0, s * .014, -.045), (0, s * .014, .045), (0, s * .13, .11), (0, s * .165, 0), (0, s * .13, -.11), (.017, s * .014, 0), (-.017, s * .014, 0))], [(5, 1, 2, 3), (5, 3, 4, 0), (6, 3, 2, 1), (6, 0, 4, 3)], "silver", 1.2)
    return finish(M, P)
def monk(f):
    M, P = Model(), pose(f); at = P["at"]
    if at == 2: P["feet"] = {1: (-.33, .42), -1: (.05, 0)}; P["lean"] = -.18
    if at == 1: P["feet"] = {1: (-.12, .22), -1: (.05, 0)}
    for s in (-1, 1): leg(M, s, P, .4, .04, "saffron", "cream", "leather")
    lathe(M, [(.14, .27), (.115, .36), (.093, .45), (.112, .56), (.105, .62), (.05, .665)], "saffron", 9, .13, squash=.76); lathe(M, [(.098, .425), (.1, .47)], "crimson", squash=.82); timber(M, (-.085, -.09, .63), (.07, -.09, .46), .03, 1.); M.m[-6:] = [M.mats.index("crimson")] * 6
    for x in (.02, .055): cyl(M, (x, -.09, .44), (x + .01, -.13 - .02 * P["sw"], .24), .014, .018, "crimson", 5)
    head(M, bald=True); lathe(M, [(.075, .645), (.078, .66), (.074, .675)], "wood", squash=.95, tone=1.6)
    if at is None: hs = {1: (.15, -.17 + .07 * P["sw"], .46), -1: (-.15, -.17 - .07 * P["sw"], .46)}
    else: hs = [{1: (.1, -.16, .54), -1: (-.07, -.26, .58)}, {1: (.14, -.02, .55), -1: (-.05, -.28, .6)}, {1: (.18, .05, .52), -1: (-.1, -.2, .64)}, {1: (.04, -.38, .6), -1: (-.13, -.06, .5)}][at]
    for s in (-1, 1): arm(M, s, (s * .115, 0, .605), hs[s], .032, "skin", "cream", "skin")
    return finish(M, P)
def join(M, N):
    for m_ in N.mats:
        if m_ not in M.mats: M.mats.append(m_)
    o = len(M.v); M.v += N.v; M.t += N.t; M.f += [[k + o for k in q] for q in N.f]; M.m += [M.mats.index(N.mats[i]) for i in N.m]
def paladin(f):
    M, P = fighter(f), pose(f); M.mats = [{"blue": "cream", "iron": "silver"}.get(x, x) for x in M.mats]; N = Model()
    for s in (-1, 1):
        for k in range(4): cyl(N, (s * .055, .0, .77 + k * .012), (s * (.1 + .012 * k), .05 + .02 * (3 - k), .83 + k * .035), .016, .003, "gold", 5, 1.1)
        cyl(N, (s * .13, 0, .655), (s * .13, 0, .672), .05, .035, "gold", 12)
    lathe(N, [(.0605, .745), (.0615, .765)], "gold", squash=1.12); box(N, (0, -.112, .5), (.035, .012, .2), "gold", tone=1); box(N, (0, -.112, .53), (.11, .012, .035), "gold", tone=1)
    sh = Vector((-.165, -.1 - .03 * P["sw"], .46 + (.05 if P["at"] is not None else 0))); q = rz(-.35); c = sh + Vector((-.02, -.095, .01)); box(N, c + Vector((0, 0, -.01)), (.03, .014, .27), "gold", q, tone=1); box(N, c + Vector((0, 0, .04)), (.16, .014, .03), "gold", q, tone=1)
    h, d = swing(P); m = d.to_track_quat('Z', 'Y').to_matrix(); box(N, h + d * .26, (.012, .013, .38), "holy", m, tone=1); N.marks["tip"] = h + d * .4; finish(N, P); join(M, N); M.marks = N.marks; return M
def bow(M, h, up, fwd, string, size=.36):
    """A bow held at h. string is where the string hand pulls to, or None."""
    p = None; pts = []
    for k in range(-5, 6): t = k / 5; pts.append(h + up * size * t * (1 - .1 * t * t) + fwd * (-.13 * t * t + (.03 if abs(k) == 5 else 0)) )
    for a, b in zip(pts, pts[1:]): cyl(M, a, b, .012, .012, "wood", 6, 1.5)
    s = string if string is not None else None
    for e in (pts[0], pts[-1]): cyl(M, e, s if s is not None else (pts[0] + pts[-1]) / 2, .0035, .0035, "cream", 4, 1.5)
def ranger(f):
    M, P = Model(), pose(f); at = P["at"]
    if at is not None: P["lean"] = 0
    for s in (-1, 1): leg(M, s, P, .4, .037, "leather", "leather", "hide")
    lathe(M, [(.145, .25), (.118, .35), (.095, .45), (.112, .56), (.105, .63), (.04, .67)], "ranger", 8, .13, squash=.76, tone=1.2); lathe(M, [(.099, .43), (.1, .46)], "leather", squash=.8); cape(M, P, "ranger", .52, .2, .8)
    head(M, "hair"); ball(M, (0, .022, .76), .069, "ranger", .9, 1, 1.05, 1.15); lathe(M, [(.12, .585), (.105, .64), (.05, .685)], "ranger", 6, .08, tone=.8)
    cyl(M, (.05, .13, .4), (.1, .13, .7), .036, .042, "leather", 9, 1.2)
    for k in range(5): p = Vector((.095 + .018 * math.cos(k * 1.3), .13 + .018 * math.sin(k * 1.3), .7)); cyl(M, p, p + Vector((.015, 0, .09)), .004, .004, "wood", 4); cyl(M, p + Vector((.01, 0, .05)), p + Vector((.018, 0, .1)), .012, .009, "cream", 4, 1.3)
    if at is None: l, r, up, st = Vector((-.19, -.13 - .03 * P["sw"], .44)), Vector((.17, -.08 + .08 * P["sw"], .42)), Vector((.05, -.25, 1)).normalized(), None
    else: l = [Vector((-.1, -.28, .55)), Vector((-.05, -.36, .62)), Vector((-.05, -.36, .62)), Vector((-.12, -.27, .54))][at]; r = [Vector((-.02, -.24, .56)), Vector((.05, -.04, .65)), Vector((.12, .03, .66)), Vector((.12, -.1, .54))][at]; up = Vector((.12, 0, 1)).normalized(); st = r if at < 2 else None
    fwd = Vector((0, -1, 0)); fwd = (fwd - up * fwd.dot(up)).normalized(); bow(M, l, up, fwd, st); arm(M, -1, (-.115, 0, .61), l, .031, "ranger", "leather", "leather", .36); arm(M, 1, (.115, 0, .61), r, .031, "ranger", "leather", "leather", .36)
    if at in (0, 1): d = (l - r).normalized(); cyl(M, r, r + d * .42, .005, .005, "wood", 5, 1.8); cyl(M, r + d * .42, r + d * .47, .012, .001, "silver", 5); cyl(M, r + d * .01, r + d * .07, .012, .01, "cream", 4, 1.3)
    M.marks["tip"] = l + Vector((0, -.05, .02)); return finish(M, P)
def rogue(f):
    M, P = Model(), pose(f); at = P["at"]; P["lean"] += .06
    for s in (-1, 1): leg(M, s, P, .4, .036, "shadow", "leather", "shadow")
    lathe(M, [(.135, .29), (.112, .36), (.093, .45), (.11, .56), (.102, .63), (.04, .67)], "shadow", 7, .12, squash=.74, tone=1.3); lathe(M, [(.098, .425), (.099, .455)], "leather", squash=.8, tone=1.5); timber(M, (-.09, -.088, .62), (.08, -.085, .46), .024, 1.4); cape(M, P, "shadow", .4, .19, .9)
    hood(M, "shadow", 1.1); ball(M, (0, -.035, .745), .05, "skin", .9, .85, .9, 1.05); ball(M, (0, -.047, .72), .046, "crimson", .8, .95, .85, .75)
    for s in (-1, 1): ball(M, (s * .019, -.08, .76), .0065, "dark", n=6); cyl(M, (s * .1, -.03, .43), (s * .125, .0, .3), .014, .006, "iron", 5); cyl(M, (s * .1, -.03, .43), (s * .09, -.04, .49), .009, .009, "leather", 5)
    h, d = (Vector((.15, -.17 + .03 * P["sw"], .43)), Vector((-.15, -1, -.25))) if at is None else [(Vector((.1, -.24, .56)), Vector((0, -1, .1))), (Vector((.06, -.3, .64)), Vector((0, -1, 0))), (Vector((.06, -.25, .67)), Vector((0, -1, .22))), (Vector((.12, -.2, .52)), Vector((-.1, -1, -.1)))][at]
    d = d.normalized(); m = d.to_track_quat('Z', 'Y').to_matrix(); side = m @ Vector((1, 0, 0)); side = Vector((d.y, -d.x, 0)).normalized(); o = Vector((-.13, -.13 - .05 * P["sw"], .45)) if at is None else h + d * .12 + Vector((0, 0, -.03))
    arm(M, 1, (.11, 0, .61), h, .03, "shadow", "leather", "leather"); arm(M, -1, (-.11, 0, .61), o, .03, "shadow", "leather", "leather")
    box(M, h + d * .1, (.028, .035, .27), "wood", m, tone=1.5); c = h + d * .2
    for s in (-1, 1): e = c + side * s * .13 - d * .05; cyl(M, c, e, .011, .006, "iron", 6, 1.2); cyl(M, e, h + d * (.04 if at in (0, 1) else .17), .0035, .0035, "cream", 4)
    if at != 2: cyl(M, h + d * .04 + Vector((0, 0, .022)), h + d * .27 + Vector((0, 0, .022)), .006, .004, "silver", 5)
    M.marks["tip"] = h + d * .27; return finish(M, P)
TIP_LIGHT = {"wizard": "frost", "druid": "leaf", "sorcerer": "fire", "cleric": "holy", "paladin": "holy", "warlock": "eld"}   # the rest have none

# ---------- buildings for them ----------
def cottage(M, c, a, b, h, rise, ang, roof):
    N = Model(); wall(N, (-a, -b), (a, -b), 0, .22, th=.12); wall(N, (a, -b), (a, b), 0, .22, th=.12); wall(N, (a, b), (-a, b), 0, .22, th=.12); wall(N, (-a, b), (-a, -b), 0, .22, th=.12); box(N, (0, 0, h / 2 + .1), (2 * a, 2 * b, h - .2), "plaster", None, tone=1.15)
    for x in (-a, a): timber(N, (x, -b - .015, .2), (x, -b - .015, h), .07)
    for y in (-b, b): timber(N, (a + .015, y, .2), (a + .015, y, h), .07)
    timber(N, (-a, -b - .015, h - .03), (a, -b - .015, h - .03), .07); timber(N, (a + .015, -b, h - .03), (a + .015, b, h - .03), .07); timber(N, (a + .015, -b, .25), (a + .015, b, h - .05), .05)
    door(N, (-a * .35, -b - .05, 0), 0, .28, .5); window(N, (a * .5, -b - .01, h * .62), 0, .16, .18); window(N, (a + .01, b * .1, h * .62), math.pi / 2, .16, .18); N.add([(a + .02, -b, h), (a + .02, b, h), (a + .02, 0, h + rise * .95)], [(0, 1, 2)], "plaster", .9)
    gable(N, -a, a, -b, b, h, rise, .13, roof); box(N, (-a * .55, b * .35, h + rise * .8), (.17, .17, .55), "stone", None, .01); q = rz(ang); N.v = [tuple(q @ Vector(v) + Vector((*c, 0))) for v in N.v]; join(M, N); M.lights.append((tuple(q @ Vector((a * .5, -b - .15, h * .6)) + Vector((*c, 0))), "fire", 2.5)); return M
def house():
    M = Model(); cottage(M, (-.18, .42), .56, .38, .68, .55, 0, "straw"); cottage(M, (.48, -.42), .4, .3, .56, .45, 0, "roof")
    for i in range(7): timber(M, (-.92 + i * .13, -.9, 0), (-.92 + i * .13, -.9, .24), .035)
    timber(M, (-.95, -.9, .17), (-.1, -.9, .17), .03); 
    for i in range(5): timber(M, (-.94, -.88 + i * .14, 0), (-.94, -.88 + i * .14, .24), .035)
    timber(M, (-.94, -.9, .17), (-.94, -.3, .17), .03)
    for i in range(14): x, y = -.8 + (i % 5) * .15, -.75 + (i // 5) * .16; ball(M, (x, y, .035), .05, "needle", R.uniform(1.2, 2.2), 1, 1, .8, 8)   # cabbages
    for i in range(9): cyl(M, (.86, .1 + (i % 3) * .1 + (i // 3) * .05, .05 + (i // 3) * .085), (.62, .1 + (i % 3) * .1 + (i // 3) * .05, .05 + (i // 3) * .085), .046, .046, "log", 8, R.uniform(.8, 1.4))
    return M
def archery():
    M = Model(); a, b = .85, .32   # an open shed along the back, targets in the yard
    for x in (-a, -a / 3, a / 3, a):
        for y in (.95 - 2 * b, .95): timber(M, (x, y, 0), (x, y, .85), .08)
    timber(M, (-a, .95 - 2 * b, .82), (a, .95 - 2 * b, .82), .08); gable(M, -a, a, .95 - 2 * b, .95, .85, .42, .12); 
    for z in (.2, .4, .6): timber(M, (-a, .93, z), (a, .93, z), .12, .8)
    box(M, (-.35, .62, .3), (.7, .28, .05), "wood", None, .005); [box(M, (x, .62, .14), (.06, .22, .28), "wood", None, .004) for x in (-.62, -.08)]
    for i in range(4): bow(M, Vector((.25 + i * .16, .86, .46)), Vector((0, 0, 1)), Vector((0, -1, 0)), None, .27)
    for x, y, s in ((-.6, -.62, 1), (.0, -.75, .9), (.6, -.55, 1.05)):
        c = Vector((x, y, .42 * s)); n = Vector((.25, -.95, .22)).normalized(); r = .27 * s
        for k, (q, mt, t) in enumerate(((1, "straw", 1.), (.82, "cream", 1.1), (.6, "blue", 1.2), (.38, "red", 1.3), (.16, "gold", 1.2))): cyl(M, c - n * (.04 if k == 0 else -.028 - k * .003), c + n * (.03 + k * .003), r * q, r * q, mt, 28, t)
        for dx in (-.16, .16): timber(M, (x + dx, y + .02, 0), (x + dx * .4, y + .05, .75 * s), .04)
        timber(M, (x, y + .32, 0), (x, y + .06, .7 * s), .04)
        for k in range(3): e = c + n * .03 + Vector((R.uniform(-.12, .12), 0, R.uniform(-.12, .12))); cyl(M, e, e + n * .2 + Vector((0, 0, .02)), .007, .007, "wood", 5, 1.8); cyl(M, e + n * .15, e + n * .2, .02, .016, "cream", 4, 1.4)
    banner(M, (a, .95 - 2 * b - .06, .8), 0, .2, .45); M.lights.append(((0, .3, .6), "fire", 3)); torch(M, (-a, .95 - 2 * b - .08, .5)); return M

# ---------- tougher monsters ----------
MAT.update(troll=material("troll", "47594a", .7, 0, 9, .8, .5, moss=False), frostskin=material("frostskin", "6f8fa8", .6, 0, 11, .4, .35, moss=False),
    fur=material("fur", "8d8a84", .95, 0, 30, 1, .6, moss=False), scale=material("scale", "7a1710", .5, .1, 22, 1, .6, moss=False), belly=material("belly", "a5652c", .6, 0, 16, .7, .4, moss=False),
    wing=material("wing", "5a130d", .75, 0, 8, .5, .5, moss=False), grave=material("grave", "2a2433", .95, 0, 26, .6, .45, moss=False), spark=glow("spark", "a8c8ff", 10))

def bones(M, a, b, r=.014): cyl(M, a, b, r, r * .8, "bone", 7); [ball(M, p, r * 1.5, "bone", .95, n=7) for p in (a, b)]
def skeleton(f):
    M, P = Model(), pose(f); at = P["at"]
    if at is not None: P["lean"] = 0
    for s in (-1, 1): fy, fz = P["feet"][s]; h, ft = Vector((s * .05, 0, .4)), Vector((s * .065, fy, .05 + fz)); k = bend(h, ft, .36, (0, -1, 0)); bones(M, h, k, .017); bones(M, k, ft, .014); ball(M, ft + Vector((0, -.03, -.02)), .032, "bone", .9, .8, 1.6, .6, 8)
    ball(M, (0, 0, .41), .062, "bone", .8, 1.1, .7, .6, 10); cyl(M, (0, .02, .4), (0, .02, .68), .018, .016, "bone", 7, .8); lathe(M, [(.1, .26), (.09, .36), (.075, .43)], "leather", 6, .25, squash=.8, tone=.7)
    for k in range(5): lathe(M, [(.06 + .02 * math.sin(k * .7 + .4), .49 + k * .03), (.066 + .02 * math.sin(k * .7 + .4), .498 + k * .03), (.06 + .02 * math.sin(k * .7 + .4), .506 + k * .03)], "bone", squash=.72)
    cyl(M, (-.11, 0, .625), (.11, 0, .625), .013, .013, "bone", 6); skull(M, (0, -.01, .755), .06); lathe(M, [(.063, .765), (.066, .785), (.05, .825), (.012, .85)], "iron", squash=1.05, tone=.6)
    for s in (-1, 1): ball(M, (s * .024, -.066, .752), .008, "window", n=6)
    cyl(M, (.05, .1, .4), (.1, .1, .68), .034, .04, "leather", 9, .9)
    for k in range(4): p = Vector((.095 + .018 * math.cos(k * 1.6), .1 + .018 * math.sin(k * 1.6), .68)); cyl(M, p, p + Vector((.015, 0, .1)), .006, .01, "cream", 4)
    if at is None: l, r, up, st = Vector((-.18, -.13 - .03 * P["sw"], .43)), Vector((.17, -.08 + .08 * P["sw"], .41)), Vector((.05, -.25, 1)).normalized(), None
    else: l = [Vector((-.1, -.28, .55)), Vector((-.05, -.36, .62)), Vector((-.05, -.36, .62)), Vector((-.12, -.27, .54))][at]; r = [Vector((-.02, -.24, .56)), Vector((.05, -.04, .65)), Vector((.12, .03, .66)), Vector((.12, -.1, .54))][at]; up = Vector((.12, 0, 1)).normalized(); st = r if at < 2 else None
    fwd = Vector((0, -1, 0)); fwd = (fwd - up * fwd.dot(up)).normalized(); bow(M, l, up, fwd, st)
    for s, h in ((-1, l), (1, r)): sh = Vector((s * .11, 0, .62)); e = bend(sh, h, .36, (s * .8, .7, -.7)); bones(M, sh, e, .013); bones(M, e, h, .011)
    if at in (0, 1): d = (l - r).normalized(); cyl(M, r, r + d * .44, .005, .005, "wood", 5, 1.8); cyl(M, r + d * .44, r + d * .48, .012, .001, "iron", 5)
    M.marks["tip"] = l + Vector((0, -.05, .02)); return finish(M, P)
def shaman(f):
    M, P = Model(), pose(f); P["lean"] += .06; robe(M, P, "hide", "leather", 7, 1.08); lathe(M, [(.17, .5), (.155, .6), (.08, .69)], "fur", 9, .2, tone=.6)
    ball(M, (0, -.045, .75), .07, "orc", 1, 1, 1.05, 1.1); ball(M, (0, -.085, .712), .048, "orc", 1, 1.15, .8, .7); box(M, (0, -.113, .77), (.08, .02, .014), "dark", tone=1)
    for s in (-1, 1): cyl(M, (s * .032, -.113, .705), (s * .038, -.133, .75), .011, .002, "bone", 6); ball(M, (s * .024, -.118, .77), .007, "spark", n=6)
    for k in range(9): a = (k - 4) * .28; p = Vector((math.sin(a) * .05, .03, .8)); cyl(M, p, p + Vector((math.sin(a) * .2, .07, .2 - abs(a) * .08)), .018, .004, ("crimson", "cream", "dark")[k % 3], 5, 1.4)
    for k in range(7): a = (k - 3) * .4; skull(M, (math.sin(a) * .13, -math.cos(a) * .12, .57 - .03 * math.cos(a)), .02)
    g, o, b, d = staff(M, P, "bark"); sleeve(M, -1, g, "hide", "orc", .05); sleeve(M, 1, o, "hide", "orc", .05); skull(M, b + d * .05, .055); m = d.to_track_quat('Z', 'Y')
    for s in (-1, 1): cyl(M, b + d * .07 + m @ Vector((s * .04, 0, 0)), b + d * .17 + m @ Vector((s * .11, 0, 0)), .016, .003, "bone", 6); cyl(M, b - d * .03, b - d * .16 + Vector((s * .05, 0, -.02)), .012, .002, "crimson", 5)
    ball(M, b + d * .15, .028, "spark", n=9); M.marks["tip"] = b + d * .15; return finish(M, P)
def lich(f):
    M, P = Model(), pose(f); robe(M, P, "grave", "gold", 12, 1.05); lathe(M, [(.175, .52), (.16, .6), (.1, .66), (.12, .74)], "grave", 8, .12, tone=.7); cape(M, P, "crimson", .6, .22, .6)
    for i in range(0, 12): a = i * math.tau / 12; cyl(M, (math.cos(a) * .19, math.sin(a) * .16, .06), (math.cos(a) * .22, math.sin(a) * .18, -.0), .03, .002, "grave", 4, .7)
    skull(M, (0, -.015, .765), .068); lathe(M, [(.066, .8), (.07, .825)], "gold", squash=1)
    for k in range(7): a = k * math.tau / 7; cyl(M, (math.cos(a) * .066, math.sin(a) * .066, .82), (math.cos(a) * .078, math.sin(a) * .078, .89), .014, .002, "gold", 5)
    for s in (-1, 1): ball(M, (s * .027, -.078, .762), .012, "eld", n=8); cyl(M, (s * .1, .02, .63), (s * .2, .06, .75), .04, .004, "gold", 6, .7)
    box(M, (0, -.125, .36), (.05, .012, .3), "gold", tone=.7); g, o, b, d = staff(M, P, "bone"); sleeve(M, -1, g, "grave", "bone", .075); sleeve(M, 1, o, "grave", "bone", .075); m = d.to_track_quat('Z', 'Y')
    for k in range(4): e = m @ Vector((math.cos(k * 1.57), math.sin(k * 1.57), 0)); cyl(M, b, b + d * .06 + e * .06, .012, .009, "bone", 5); cyl(M, b + d * .06 + e * .06, b + d * .16 + e * .02, .009, .002, "bone", 5)
    ball(M, b + d * .07, .035, "eld", n=12)
    if P["at"] in (1, 2): ball(M, o + Vector((0, -.03, .05)), .03, "eld", n=10)
    M.marks["tip"] = b + d * .07; return finish(M, P)
def troll(f):
    M, P = Model(), pose(f); P["lean"] += .28
    for s in (-1, 1): leg(M, s, P, .4, .05, "troll", "troll", "troll", .095)
    lathe(M, [(.12, .32), (.125, .4), (.125, .48), (.165, .58), (.165, .65), (.08, .72)], "troll", squash=.82); lathe(M, [(.14, .24), (.135, .34), (.128, .42)], "hide", 7, .25, squash=.85)
    ball(M, (0, -.09, .755), .07, "troll", 1, .95, 1.1, 1.05); ball(M, (0, -.13, .71), .05, "troll", .95, 1.05, 1, .7); cyl(M, (0, -.15, .765), (0, -.245, .715), .022, .012, "troll", 7, 1.2); box(M, (0, -.172, .7), (.075, .025, .012), "dark", tone=1)
    for s in (-1, 1):
        ball(M, (s * .03, -.15, .78), .009, "window", n=6); cyl(M, (s * .06, -.07, .765), (s * .17, .0, .82), .025, .003, "troll", 6); cyl(M, (s * .028, -.17, .7), (s * .03, -.185, .74), .01, .002, "bone", 5); ball(M, (s * .165, 0, .645), .07, "troll", .95, 1, 1, .9, 12)
    for k in range(9): a = (k - 4) * .22; cyl(M, (math.sin(a) * .05, -.04, .82), (math.sin(a) * .14, .13, .74 - .02 * (k % 3)), .02, .003, "needle", 5, .5)
    for k in range(12): cyl(M, (R.uniform(-.1, .1), .1, .5 + k * .013), (R.uniform(-.12, .12), .17, .47 + k * .013), .012, .002, "troll", 4, .7)
    at, sw = P["at"], P["sw"]; hs = {1: (.25, -.16 + .12 * sw, .2), -1: (-.25, -.16 - .12 * sw, .2)} if at is None else [{1: (.32, .0, .62), -1: (-.24, -.18, .32)}, {1: (.28, .06, .92), -1: (-.3, .02, .7)}, {1: (.02, -.42, .42), -1: (-.16, -.36, .5)}, {1: (-.08, -.3, .22), -1: (-.2, -.25, .28)}][at]
    for s in (-1, 1):
        h = Vector(hs[s]); sh = Vector((s * .17, 0, .64)); arm(M, s, sh, h, .042, "troll", "troll", "troll", .54); d = (h - sh).normalized()
        for k in range(4): e = Vector(((k - 1.5) * .022, -.01, 0)); cyl(M, h + e, h + e + d * .05 + Vector((0, -.05, -.02)), .012, .002, "bone", 5)
    return finish(M, P, .35)
def giant(f):
    M, P = Model(), pose(f)
    for s in (-1, 1): leg(M, s, P, .4, .055, "leather", "fur", "leather", .08); cyl(M, (s * .084, P["feet"][s][0], .1 + P["feet"][s][1]), (s * .084, P["feet"][s][0], .22 + P["feet"][s][1]), .062, .066, "fur", 10, 1.1)
    lathe(M, [(.13, .3), (.13, .42), (.155, .53), (.165, .61), (.08, .69)], "frostskin", squash=.75); lathe(M, [(.17, .2), (.155, .33), (.135, .43)], "fur", 9, .2, squash=.82, tone=.8); lathe(M, [(.138, .41), (.138, .46)], "iron", squash=.8); skull(M, (0, -.115, .435), .032)
    lathe(M, [(.14, .46), (.158, .54), (.162, .6)], "iron", squash=.77, tone=.65); cape(M, P, "fur", .5, .26, .9)
    for k in range(50): a = k * 2.4; r = .08 + .1 * R.random(); p = Vector((math.cos(a) * r * 1.2, math.sin(a) * r * .8 + .015, .71 - r * .35)); cyl(M, p, p + Vector((math.cos(a) * .05, math.sin(a) * .05, -.035)), .026, .002, "fur", 5, R.uniform(.9, 1.6))
    ball(M, (0, -.01, .765), .06, "frostskin", 1.05, .98, 1, 1.15); ball(M, (0, -.05, .72), .05, "white", 1.1, 1.05, .8, 1.1); cyl(M, (0, -.06, .71), (0, -.12, .54), .048, .006, "white", 9, 1.1); ball(M, (0, -.07, .76), .013, "frostskin", 1, n=8)
    for s in (-1, 1): ball(M, (s * .023, -.062, .782), .008, "frost", n=6); cyl(M, (s * .055, 0, .81), (s * .13, -.02, .84), .022, .016, "bone", 7); cyl(M, (s * .13, -.02, .84), (s * .15, -.05, .93), .016, .002, "bone", 7)
    lathe(M, [(.063, .785), (.066, .805), (.05, .845), (.01, .87)], "iron", squash=1.02)
    h, d = swing(P, True); arm(M, 1, (.165, 0, .61), h, .046, "frostskin", "leather", "frostskin", .36); arm(M, -1, (-.165, 0, .61), h - d * .2 + Vector((-.03, 0, 0)), .046, "frostskin", "leather", "frostskin", .42)
    cyl(M, h - d * .34, h + d * .46, .017, .018, "wood", 7); m = d.to_track_quat('Z', 'Y').to_matrix(); c = h + d * .36
    for s in (-1, 1): M.add([c + m @ Vector(v) for v in ((0, s * .016, -.06), (0, s * .016, .06), (0, s * .16, .14), (0, s * .2, 0), (0, s * .16, -.14), (.02, s * .016, 0), (-.02, s * .016, 0))], [(5, 1, 2, 3), (5, 3, 4, 0), (6, 3, 2, 1), (6, 0, 4, 3)], "silver", 1.1)
    return finish(M, P)
def dragon(f):
    """Always in the air. Facing -y like everyone else. f 0-6 beat the wings, 7-10 breathe fire."""
    M = Model(); w = (f - 1) * math.pi / 3 if 1 <= f <= 6 else (0 if f == 0 else [.6, 1.6, 3.4, 4.6][f - 7]); beat = math.sin(w); at = f - 7 if f >= 7 else None; z = .62 - .05 * beat
    spine = [((0, -.42, z + .07), .1), ((0, -.25, z + .05), .15), ((0, 0, z), .165), ((0, .25, z - .02), .13), ((0, .45, z - .02), .085), ((.03 * math.cos(w), .7, z + .0), .055), ((.08 * math.cos(w), .95, z + .06), .035), ((.05 * math.cos(w), 1.2, z + .14), .014)]
    reach = 0 if at is None else [-.12, -.16, .16, .08][at]; up = 0 if at is None else [.08, .13, -.1, -.03][at]
    neck = [((0, -.42, z + .07), .1), ((0, -.55, z + .2 + up * .5), .075), ((0, -.65 - reach * .5, z + .33 + up), .062), ((0, -.78 - reach, z + .38 + up), .058)]
    for pts in (spine, neck):
        for (a, ra), (b, rb) in zip(pts, pts[1:]): cyl(M, a, b, ra, rb, "scale", 14); ball(M, b, rb, "scale", n=12)
        for (a, ra), (b, rb) in zip(pts, pts[1:]):
            a, b = Vector(a), Vector(b)
            for k in range(3): p = a.lerp(b, k / 3); r = ra + (rb - ra) * k / 3; cyl(M, p + Vector((0, 0, r * .8)), p + Vector((0, .05, r + .05)), .02, .002, "dark", 5, 12)
        for (a, ra), (b, rb) in list(zip(pts, pts[1:]))[:4]: a, b = Vector(a), Vector(b); cyl(M, a - Vector((0, 0, ra * .28)), b - Vector((0, 0, rb * .28)), ra * .84, rb * .84, "belly", 12)
    e = Vector(spine[-1][0]); M.add([e + Vector(v) for v in ((0, -.03, 0), (.06, .07, .01), (0, .16, .03), (-.06, .07, .01), (0, .06, .03))], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], "scale", 1.2)
    h = Vector(neck[-1][0]); gape = .09 if at in (1, 2) else .015
    ball(M, h + Vector((0, -.03, .01)), .075, "scale", 1.1, 1, 1.25, .9); cyl(M, h + Vector((0, -.07, .015)), h + Vector((0, -.25, .0)), .058, .034, "scale", 9, 1.1); cyl(M, h + Vector((0, -.05, -.035)), h + Vector((0, -.22, -.03 - gape)), .042, .022, "belly", 8)
    for s in (-1, 1):
        cyl(M, h + Vector((s * .045, .03, .05)), h + Vector((s * .1, .16, .12)), .022, .012, "bone", 7, .8); cyl(M, h + Vector((s * .1, .16, .12)), h + Vector((s * .09, .27, .2)), .012, .002, "bone", 7, .8); ball(M, h + Vector((s * .05, -.085, .04)), .013, "window", n=7)
        for k in range(4): cyl(M, h + Vector((s * .03, -.1 - .04 * k, -.015)), h + Vector((s * .03, -.105 - .04 * k, -.045)), .008, .001, "bone", 4)
        for y, a in ((-.2, .1), (.3, .22)):   # legs tucked up
            p = Vector((s * .12, y, z - .06)); q = p + Vector((s * .07, .03 + a * .4, -.14)); t = q + Vector((0, -.05 + a, -.1)); cyl(M, p, q, .065, .042, "scale", 9, .9); cyl(M, q, t, .04, .026, "scale", 8, .8)
            for k in range(3): cyl(M, t, t + Vector(((k - 1) * .03, -.055, -.035)), .014, .002, "bone", 5)
        # wings: shoulder, wrist, then four fingers with skin between them
        sh = Vector((s * .1, -.18, z + .1)); wr = sh + Vector((s * .42, -.12, .2 + .26 * beat)); tips = [sh + Vector(v) for v in ((s * 1.12, -.04, .16 + .5 * beat), (s * 1.02, .3, .08 + .36 * beat), (s * .74, .5, .02 + .2 * beat), (s * .38, .54, -.02 + .08 * beat))]
        cyl(M, sh, wr, .042, .028, "scale", 8); [cyl(M, wr, t, .018, .005, "scale", 6, 1.2) for t in tips]; cyl(M, wr, wr + Vector((0, -.08, .05)), .014, .001, "bone", 5); root = Vector((s * .1, .28, z + .04)); edge = tips + [root]
        for a, b in zip(edge, edge[1:]):
            n = 6; vs = []
            for j in range(n + 1):
                t = j / n
                for i in range(n + 1): u = i / n; p = (wr if b is not root else wr.lerp(sh, u)).lerp(a.lerp(b, u), t); p = p + (wr - p) * (.22 * t * 4 * u * (1 - u)) - Vector((0, 0, .05 * t * 4 * u * (1 - u))); vs.append(p)
            fs = [(j*(n+1)+i, j*(n+1)+i+1, (j+1)*(n+1)+i+1, (j+1)*(n+1)+i) for j in range(n) for i in range(n)]; M.add(vs, fs, "wing", 1.3)
    M.marks["tip"] = h + Vector((0, -.27, -.03))
    if at in (1, 2): ball(M, h + Vector((0, -.17, -.035)), .035, "fire", n=9)
    return M
TIP_LIGHT.update(shaman="spark", lich="eld")
