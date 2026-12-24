"""Turns a rigged GLB into the 11 frames of a unit, posed by the animations it came with.
The files live in build/models and are not part of the repository. One row of HEROES per character."""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix
import models as m
from models import MAT, Model, material, glow, cyl, ball, lathe, L

# file; how tall it stands (a common unit is about .85); the walking clip and the part of it that is one round;
# the attack clip and the moments of it, 0 to 1, for wind-up, raised, release and after; the hand that spells leave from.
# The attack is turned so that this hand points ahead at the release.
HEROES = {"raven": dict(file="raven.glb", tall=.98, walk="Walking_Woman", cast="mage_soell_cast_4", at=(.2, .32, .45, .6), stand=.0, hand="mixamorig:LeftHand", light="gloom"),
    "leira": dict(file="leira.glb", tall=.97, walk="Walking", cast="Attack", at=(.13, .27, .42, .58), stand=.0, hand="mixamorig:RightHand", light="holy", blade=1.45)}
# Those who fetch gold: four frames of drifting along, then four with a load. pose: the moments of the clip for each.
WORKERS = {"witch": dict(file="witch.glb", tall=.8, clip="mage_soell_cast", pose=(0, .03, .06, .03), full=(.40, .42, .44, .42))}
MAT.update(hex=glow("hex", "8a3cff", 1.6))
MAT["hex"].cycles.emission_sampling = 'NONE'

class Posed(m.Model):
    """A finished mesh that the sheet can lay out like any other model."""

def load(name):
    h = HEROES.get(name) or WORKERS[name]; old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "build", "models", h["file"]))
    new = [o for o in bpy.data.objects if o not in old]; rig = next(o for o in new if o.type == 'ARMATURE'); body = [o for o in new if o.type == 'MESH' and o.find_armature()]
    return h, new, rig, body

def longer(rig, body, h):
    """Makes the weapon in the hand longer, so it can be made out from high above."""
    b = rig.data.bones[h["hand"]]; o = body[0]; to = o.matrix_world.inverted() @ rig.matrix_world; c = to @ b.head_local; g = {x.index for x in o.vertex_groups if x.name in [h["hand"]] + [k.name for k in b.children_recursive]};   # the weapon may have a bone of its own
    unit = (to @ b.tail_local - c).length
    far = [v for v in o.data.vertices if v.groups and max(v.groups, key=lambda x: x.weight).group in g]; print("weapon", len(far), round(unit, 3), round(max((v.co - c).length for v in far), 3))
    for v in far: d = (v.co - c).length; k = min(1, max(0, (d - 1.8 * unit) / (1.5 * unit))); v.co = c + (v.co - c) * (1 + (h["blade"] - 1) * k)

def put(rig, clip, t):
    """Puts the rig in a clip at t, 0 to 1."""
    act = next(a for a in bpy.data.actions if a.name == clip or a.name.startswith(clip + "_" + rig.name) or a.name.split(".")[0] == clip)
    ad = rig.animation_data or rig.animation_data_create()
    for tr in ad.nla_tracks: tr.mute = True
    ad.action = act
    if hasattr(ad, "action_slot") and len(act.slots): ad.action_slot = act.slots[0]
    a, b = act.frame_range; f = a + (b - a) * t; bpy.context.scene.frame_set(int(f), subframe=f % 1)

def turn(h, rig):
    """How far the attack clip has to turn to aim ahead, which is -y."""
    put(rig, h["cast"], h["at"][2]); a = rig.matrix_world @ rig.pose.bones["mixamorig:Hips"].head; b = rig.matrix_world @ rig.pose.bones[h["hand"]].tail; return -math.pi / 2 - math.atan2(b.y - a.y, b.x - a.x)

def frames(name):
    h, new, rig, body = load(name); out = []
    if h.get("blade"): longer(rig, body, h)
    scale = None; aim = turn(h, rig); moments = [(h["walk"], h["stand"])] + [(h["walk"], i / 6) for i in range(6)] + [(h["cast"], t) for t in h["at"]]
    for i, (clip, t) in enumerate(moments):
        put(rig, clip, t); dg = bpy.context.evaluated_depsgraph_get(); vs = []; me = None
        for o in body:
            e = o.evaluated_get(dg); me = bpy.data.meshes.new_from_object(e, depsgraph=dg); me.transform(o.matrix_world)
        z = [v.co.z for v in me.vertices]
        if scale is None: scale = h["tall"] / (max(z) - min(z))
        hip = rig.matrix_world @ rig.pose.bones["mixamorig:Hips"].head; hand = rig.matrix_world @ rig.pose.bones[h["hand"]].tail
        # over its own feet, whatever the clip does with the place it stands on
        fix = Matrix.Rotation(aim if i > 6 else 0, 4, "Z") @ Matrix.Scale(scale, 4) @ Matrix.Translation((-hip.x, -hip.y, -min(z))); me.transform(fix); me.name = "%s%d" % (name, i)
        P = Posed(); P.me = me; P.marks = {"tip": fix @ hand}; out.append(P)
    for o in new: bpy.data.objects.remove(o)
    return out

def witch(name="witch"):
    """The body as it is in the file, afloat on a spell that carries it and the gold. No feet touch the ground."""
    h, new, rig, body = load(name); o = body[0]; out = []; scale = None
    for i, t in enumerate(h["pose"] + h["full"]):
        put(rig, h["clip"], t); dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg); me.transform(o.matrix_world); z = [v.co.z for v in me.vertices]
        if scale is None: scale = h["tall"] / (max(z) - min(z))
        hip = rig.matrix_world @ rig.pose.bones["mixamorig:Hips"].head; bob = .02 * math.sin(i * math.pi / 2)
        me.transform(Matrix.Translation((0, 0, .1 + bob)) @ Matrix.Scale(scale, 4) @ Matrix.Translation((-hip.x, -hip.y, -min(z)))); me.attributes.new("tone", 'FLOAT', 'POINT').data.foreach_set("value", [1.] * len(me.vertices))
        N = Model(); Q = lambda w, d, z=.02: Vector((d * math.cos(w), d * math.sin(w), z))
        for k in range(36): cyl(N, Q(k * math.pi / 18, .24), Q((k + 1) * math.pi / 18, .24), .007, .007, "hex", 5)   # the spell that carries it
        for k in range(5): w = i * math.pi / 20; cyl(N, Q(w + k * .4 * math.pi, .235), Q(w + (k + 2) * .4 * math.pi, .235), .005, .005, "hex", 5)
        for k in range(8): w = k * math.pi / 4 + i * math.pi / 16; ball(N, (.232 * math.cos(w), .232 * math.sin(w), .03 + .025 * (k % 2)), .015, "hex", n=6)
        if i > 3:
            c = Vector((.36, -.08, .52 + bob)); s = random.Random(9)
            for k in range(30): d = Vector((s.gauss(0, 1), s.gauss(0, 1), s.gauss(0, .8))).normalized() * .095 * s.random() ** .4; w = c + d; v = Vector((s.uniform(-1, 1), s.uniform(-1, 1), s.uniform(-1, 1))).normalized(); cyl(N, w, w + v * .014, .036, .036, "leafgold", 9, s.uniform(.8, 1.4))
            for k in range(3): ball(N, c + Vector((s.uniform(-.05, .05), s.uniform(-.05, .05), s.uniform(-.03, .05))), .042, "nugget", 1.1, n=7)
            for k in range(9): w = k * .7 + i * .17; ball(N, c + Vector((.14 * math.cos(w), .14 * math.sin(w), .03 * math.sin(w * 2))), .011, "hex", n=6)
        gm = N.mesh("spell"); first = len(me.materials)
        for x in gm.materials: me.materials.append(x)
        for x in gm.polygons: x.material_index += first
        gm.uv_layers.new(name=me.uv_layers[0].name); bm = bmesh.new(); bm.from_mesh(me); bm.from_mesh(gm); bm.to_mesh(me); bm.free(); me.name = "%s%d" % (name, i)
        R = Posed(); R.me = me; out.append(R)
    for x in new: bpy.data.objects.remove(x)
    return out

def install():
    """Makes models.raven(frame) and so on, loaded when first asked for."""
    for name, h in HEROES.items():
        kept = []
        def one(f, name=name, kept=kept):
            if not kept: kept.extend(frames(name))
            return kept[f]
        setattr(m, name, one); m.TIP_LIGHT[name] = h["light"]
    crew = []
    def worker(i, full):
        if not crew: crew.extend(witch())
        return crew[i + 4 * full]
    m.witch = worker
install()
