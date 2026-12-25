"""The Runeforged's machines: rigged models from build/models, walked by code and dressed for their three Marks.
Mark I looks as the model came, Mark II is plated in steel, Mark III is black steel with glowing runes.
The files are not part of the repository. Everything faces -y, like the rest of models.py."""
import bpy, math, os
import numpy as np
from mathutils import Vector, Matrix
import models as m
from models import rgb, Model, cyl, ball, box, lathe, rz
from hero import Posed, merge, put

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "build", "models")
RUNES = "1f9cff"
def T(p): return Matrix.Translation(p)
def about(p, a, axis): return T(p) @ Matrix.Rotation(a, 4, axis) @ T(-Vector(p))

# ---------- the Marks ----------
def link_of(sock): return sock.links[0].from_socket if sock.links else None
def dress(mat, mark, light=1.6):
    """Changes a material that came with a model into what it looks like at this Mark."""
    N, K = mat.node_tree.nodes, mat.node_tree.links; b = next((n for n in N if n.type == 'BSDF_PRINCIPLED'), None)
    if b is None or mark < 2: return
    col = link_of(b.inputs['Base Color'])
    if col is None: return
    hs = N.new('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value = {2: .22, 3: .3}[mark]; hs.inputs['Value'].default_value = {2: light, 3: .62 if light > 1.2 else .45}[mark]; K.new(col, hs.inputs['Color'])
    mx = N.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'; mx.inputs[0].default_value = 1; K.new(hs.outputs[0], mx.inputs[6]); mx.inputs[7].default_value = {2: (.82, .93, 1.08, 1), 3: (.62, .74, 1.0, 1)}[mark]; K.new(mx.outputs[2], b.inputs['Base Color'])
    if mark < 3: return
    # Lines of light that follow the plates: the seams between cells, only here and there. They sit where the model stood at rest, so they do not swim when it moves.
    at = N.new('ShaderNodeAttribute'); at.attribute_name = "rest"; v = N.new('ShaderNodeTexVoronoi'); v.feature = 'DISTANCE_TO_EDGE'; v.inputs['Scale'].default_value = 4.2; K.new(at.outputs['Vector'], v.inputs['Vector'])
    lt = N.new('ShaderNodeMath'); lt.operation = 'LESS_THAN'; lt.inputs[1].default_value = .017; K.new(v.outputs['Distance'], lt.inputs[0])
    n = N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = 3.2; K.new(at.outputs['Vector'], n.inputs['Vector']); gt = N.new('ShaderNodeMath'); gt.operation = 'GREATER_THAN'; gt.inputs[1].default_value = .52; K.new(n.outputs[0], gt.inputs[0])
    mu = N.new('ShaderNodeMath'); mu.operation = 'MULTIPLY'; K.new(lt.outputs[0], mu.inputs[0]); K.new(gt.outputs[0], mu.inputs[1]); st = N.new('ShaderNodeMath'); st.operation = 'MULTIPLY'; st.inputs[1].default_value = 3.5; K.new(mu.outputs[0], st.inputs[0])
    b.inputs['Emission Color'].default_value = (*rgb(RUNES), 1); [K.remove(l) for l in list(b.inputs['Emission Color'].links) + list(b.inputs['Emission Strength'].links)]; K.new(st.outputs[0], b.inputs['Emission Strength']); mat.cycles.emission_sampling = 'NONE'

def repaint(img):
    """The Marauder's flags become the gear of the Runeforged on blue: where each disc is in the picture, 0 to 1 from the top left, and how wide."""
    w, h = img.size; a = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(a); a = a.reshape(h, w, 4); r, g, b = a[..., 0], a[..., 1], a[..., 2]
    red = (r > .3) & (g < r * .42) & (b < r * .42); lum = r[red]; a[red, 0] = lum * .1; a[red, 1] = lum * .32; a[red, 2] = lum * .72
    for cx, cy, wide in ((182 / 1500, 76 / 1500, 25 / 1500), (1221 / 1500, 124 / 1500, 25 / 1500)):
        x, y, R = cx * w, (1 - cy) * h, wide * w; x0, x1, y0, y1 = int(x - R * 1.1), int(x + R * 1.1), int(y - R * 1.1), int(y + R * 1.1); gy, gx = np.mgrid[y0:y1, x0:x1]; d = np.hypot(gx - x, gy - y) / R; an = np.arctan2(gy - y, gx - x)
        part = a[y0:y1, x0:x1]; part[d < 1.05, :3] = (.06, .19, .45); gear = (d < np.where(np.cos(an * 8) > 0, .8, .6)) & (d > .27); part[gear, :3] = (.85, .62, .25)
    img.pixels.foreach_set(a.ravel()); img.update()

# ---------- loading ----------
def bring(file, faces=0):
    old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(PATH, file)); new = [o for o in bpy.data.objects if o not in old]
    rig = next((o for o in new if o.type == 'ARMATURE'), None); body = max((o for o in new if o.type == 'MESH'), key=lambda o: len(o.data.polygons))
    if faces and len(body.data.polygons) > faces:
        d = body.modifiers.new("d", 'DECIMATE'); d.ratio = faces / len(body.data.polygons)
    a = body.data.attributes.new("rest", 'FLOAT_VECTOR', 'POINT'); co = np.empty(len(body.data.vertices) * 3, np.float32); body.data.vertices.foreach_get("co", co); a.data.foreach_set("vector", co)
    return new, rig, body
def shot(body):
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(body.evaluated_get(dg), depsgraph=dg); me.transform(body.matrix_world); return me
def rest(rig):
    for p in rig.pose.bones: p.matrix_basis = Matrix()
    bpy.context.view_layer.update()
def bow(rig, bone, a, axis, at=None):
    """Turns a bone and all that hangs on it around a line through its joint, in the directions of the world."""
    p = rig.pose.bones[bone]; W = rig.matrix_world; c = W @ p.head if at is None else at; p.matrix = W.inverted() @ about(c, a, axis) @ W @ p.matrix; bpy.context.view_layer.update()
def aim(rig, bone, d):
    p = rig.pose.bones[bone]; W = rig.matrix_world; h, t = W @ p.head, W @ p.tail; q = (t - h).rotation_difference(Vector(d)).to_matrix().to_4x4(); p.matrix = W.inverted() @ T(h) @ q @ T(-h) @ W @ p.matrix; bpy.context.view_layer.update()

# ---------- how each one moves. Each gives its frames as they are drawn; ORDER says which of them stand for the 11 of a unit ----------
def rhino(rig, body):
    """Faces +x in its file, and the names of its bones have front and back the wrong way round. A heavy trot; to attack it drops its head and drives the horn upward."""
    P = "Y"; out = []
    def legs(w):
        for front, rows in ((0, ("clavicle", "frontLwr", "frontHorselink")), (1, ("rearUpr", "rearLwr", "rearHorselink"))):
            for s, side in ((0, ".R"), (1, ".L")):
                ph = w + (math.pi if (s + front) % 2 else 0); sw, up = math.sin(ph), max(0, math.cos(ph))
                bow(rig, rows[0] + side, .3 * sw - .2 * up, P); bow(rig, rows[1] + side, .5 * up, P); bow(rig, rows[2] + side, .25 * up, P)
    rest(rig); out.append(shot(body))
    for i in range(6): rest(rig); w = i * math.pi / 3; legs(w); bow(rig, "tail1", .05 * math.sin(2 * w), P); me = shot(body); me.transform(T((0, 0, .008 * math.cos(2 * w)))); out.append(me)
    rest(rig); bow(rig, "tail1", .5, P); me = shot(body); me.transform(T((-.05, 0, 0))); out.append(me)
    rest(rig); legs(math.pi * .4); bow(rig, "tail1", -.28, P); me = shot(body); me.transform(T((.14, 0, .01))); out.append(me)
    return out
def mechanist(rig, body):
    """Walks as in its file. The gun arm comes up and points ahead."""
    out = []
    def gun(kick):
        put(rig, "Walking", .0)
        d = Vector((.12, -1, .0)); aim(rig, "mixamorig:RightArm", (-.35, -.75, -.5 + kick)); aim(rig, "mixamorig:RightForeArm", d + Vector((0, 0, kick))); aim(rig, "mixamorig:RightHand", d)
        if "mixamorig:Spine1" in rig.pose.bones: bow(rig, "mixamorig:Spine1", -kick * .3, "X")
    put(rig, "Walking", .0); out.append(shot(body))
    for i in range(6): put(rig, "Walking", i / 6); out.append(shot(body))
    gun(0); out.append(shot(body)); gun(.16); out.append(shot(body)); return out
LEGS = [("Bone_004", "Bone_003", "Bone_002", "Bone_001"), ("Bone_008", "Bone_007", "Bone_006", "Bone_005"), ("Bone_012", "Bone_011", "Bone_010", "Bone_009"), ("Bone_020", "Bone_019", "Bone_018", "Bone_017"), ("Bone_024", "Bone_023", "Bone_022", "Bone_021"), ("Bone_016", "Bone_015", "Bone_014", "Bone_013")]
def spider(rig, body):
    """Six legs in two threes. One three carries while the other swings ahead."""
    out = []; W = rig.matrix_world
    def step(w, squat=0.):
        rest(rig)
        for i, leg in enumerate(LEGS):
            ph = w + math.pi * (i % 2); hip = W @ rig.data.bones[leg[0]].head_local; r = Vector((hip.x + .02, hip.y - .02, 0)).normalized(); side = Vector((-r.y, r.x, 0)); fwd = Vector((0, -1, 0)); sw = math.sin(ph) * .2 if w is not None else 0; up = max(0, math.cos(ph)) if w is not None else 0
            bow(rig, leg[0], sw * (1 if r.cross(fwd).z > 0 else -1) * max(.35, abs(r.cross(fwd).z)), "Z")
            line = W @ rig.pose.bones[leg[2]].head - W @ rig.pose.bones[leg[1]].head; ax = Vector((-line.y, line.x, 0)).normalized()
            bow(rig, leg[1], -.26 * up - squat, ax); bow(rig, leg[2], .22 * up + squat, ax)
    for i in range(6): step(i * math.pi / 3); me = shot(body); out.append(me)
    rest(rig); me = shot(body); out.append(me); me = shot(body); me.transform(T((0, .05, -.05))); out.append(me); return out
def cannon(rig, body):
    """Its wheels are not cleanly rigged, so they are found by where they are and turned as a whole. Faces -x in its file."""
    base = shot(body); n = len(base.vertices); co = np.empty(n * 3, np.float32); base.vertices.foreach_get("co", co); co = co.reshape(-1, 3); out = []
    names = {g.index: g.name for g in body.vertex_groups}; big = np.array([names[max(v.groups, key=lambda g: g.weight).group] if v.groups else "" for v in body.data.vertices])
    c = np.array([-.4, 0, .44]); far = np.hypot(co[:, 0] - c[0], co[:, 2] - c[2]); wheel = (np.abs(co[:, 1]) > .44) & (far < .47)
    tube = np.isin(big, ["Bone_014"]) | ((co[:, 2] > 1.0) & (co[:, 0] < .7) & (np.abs(co[:, 1]) < .22))
    for i in range(4):
        q = co.copy()
        if i < 3: a = -i * math.pi / 18; x, z = q[wheel, 0] - c[0], q[wheel, 2] - c[2]; q[wheel, 0] = c[0] + x * math.cos(a) + z * math.sin(a); q[wheel, 2] = c[2] - x * math.sin(a) + z * math.cos(a)
        else: q[tube] += np.array([.2, 0, -.14]); q[:, 0] += .05
        me = base.copy(); me.vertices.foreach_set("co", q.astype(np.float32).ravel()); me.update(); out.append(me)
    return out
def marauder(rig, body):
    """Faces -x in its file. The bars of its two round windows look like a cross from afar, so each gets a lens of lit glass."""
    import bmesh
    me = shot(body); glass = bpy.data.materials.new("lens"); glass.use_nodes = True; b = glass.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (.9, .55, .2, 1); b.inputs['Roughness'].default_value = .2; b.inputs['Emission Color'].default_value = (1, .45, .1, 1); b.inputs['Emission Strength'].default_value = .5
    me.materials.append(glass); bm = bmesh.new(); bm.from_mesh(me)
    for s in (-1, 1):
        n = Vector((-.47, .656 * s, .59)); new = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=8, radius=1, matrix=T((-.493, .143 * s, -.022)) @ n.to_track_quat('Z', 'Y').to_matrix().to_4x4() @ Matrix.Diagonal((.06, .06, .042, 1)))
        for f in {f for v in new["verts"] for f in v.link_faces}: f.material_index = len(me.materials) - 1; f.smooth = True
    bm.to_mesh(me); bm.free(); return [me]

# file; how long or tall it is in cells, and by which side that is measured; how far to turn it so that it faces -y; how high it flies; how many faces are enough
MACHINES = {"rhino": dict(file="rhino.glb", make=rhino, wide=1.2, yaw=-math.pi / 2, order=(0, 1, 2, 3, 4, 5, 6, 7, 7, 8, 0), tip=(0, -.6, .4)),
    "mechanist": dict(file="mechanist.glb", make=mechanist, tall=1.12, yaw=0, order=(0, 1, 2, 3, 4, 5, 6, 7, 7, 8, 7), tip=(-.3, -.62, .66), hips="mixamorig:Hips"),
    "spider": dict(file="spider.glb", make=spider, tall=1.18, yaw=0, order=(6, 0, 1, 2, 3, 4, 5, 6, 6, 7, 6), tip=(0, .1, 1.05)),
    "cannon": dict(file="launcher.glb", make=cannon, wide=1.15, yaw=math.pi / 2, order=(0, 0, 1, 2, 0, 1, 2, 0, 0, 3, 0), tip=(0, -.5, .85)),
    "marauder": dict(file="marauder.glb", make=marauder, wide=1.55, yaw=math.pi / 2, high=.75, order=(0,) * 11, tip=(0, -.5, .85))}
GROWS = {1: 1.0, 2: 1.05, 3: 1.1}

def frames(name, mark):
    h = MACHINES[name]; new, rig, body = bring(h["file"], h.get("faces", 0)); out = []
    if name == "marauder": repaint(max((n.image for s in body.material_slots for n in s.material.node_tree.nodes if n.type == 'TEX_IMAGE' and n.outputs[0].links and any(l.to_socket.name == 'Base Color' for l in n.outputs[0].links)), key=lambda i: i.size[0]))
    for s in body.material_slots: dress(s.material, mark, {"rhino": 1.0, "marauder": .95}.get(name, 1.6))
    size = None
    for i, me in enumerate(h["make"](rig, body)):
        me.transform(Matrix.Rotation(h["yaw"], 4, 'Z')); co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3); lo, hi = co.min(0), co.max(0)
        if size is None: size = (h["tall"] / (hi[2] - lo[2]) if "tall" in h else h["wide"] / max(hi[0] - lo[0], hi[1] - lo[1])) * GROWS[mark]; mid = (lo + hi) / 2; floor = lo[2]
        z = floor if name != "mechanist" else lo[2]
        me.transform(Matrix.Scale(size, 4) @ T((-mid[0], -mid[1], -z + h.get("high", 0) / size))); me.name = "%s%d_%d" % (name, mark, i); P = Posed(); P.me = me; P.marks = {"tip": Vector(h["tip"]) * GROWS[mark]}; out.append(P)
    for o in new: bpy.data.objects.remove(o)
    return out

def rocket():
    """The Skylance itself, nose first along -y: climbing, level and coming down."""
    new, rig, body = bring("rocket.glb", 60000); me = shot(body); co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3); lo, hi = co.min(0), co.max(0); out = []
    for a in (.75, 0, -.8):
        c = me.copy(); c.transform(Matrix.Rotation(-a, 4, 'X') @ Matrix.Rotation(math.pi / 2, 4, 'X') @ Matrix.Scale(.95 / (hi[2] - lo[2]), 4) @ T(-Vector((lo + hi) / 2))); c.transform(T((0, 0, .5))); P = Posed(); P.me = c; out.append(P)
    for o in new: bpy.data.objects.remove(o)
    return out

def install():
    """Makes models.rhino1(frame) to models.marauder3(frame), loaded when first asked for."""
    for name in MACHINES:
        for mark in (1, 2, 3):
            kept = []
            def one(f, name=name, mark=mark, kept=kept):
                if not kept: kept.extend(frames(name, mark))
                return kept[f]
            setattr(m, "%s%d" % (name, mark), one)
install()
