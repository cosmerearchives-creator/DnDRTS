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
    "leira": dict(file="leira.glb", tall=.97, walk="Walking", cast="Attack", at=(.13, .27, .42, .58), stand=.0, hand="mixamorig:RightHand", light="holy", blade=1.45),
    "skirmisher": dict(file="skirmisher.glb", tall=.72, walk="Walking", cast="Double_Combo_Attack", at=(.16, .26, .38, .52), stand=.0, hand="mixamorig:RightHand", blade=1.35),
    "bombardier": dict(file="bombardier.glb", tall=.74, walk="Walking", cast="Charged_Upward_Slash", at=(.16, .33, .46, .62), stand=.0, hand="mixamorig:RightHand", bomb=(7, 8)),
    # No clips of its own and bones with numbers for names: it borrows from the skirmisher, mirrored, because its axe is in the left hand.
    "kobold": dict(file="kobold.glb", lend="skirmisher.glb", tall=.8, walk="Walking", cast="Double_Combo_Attack", at=(.16, .26, .38, .52), stand=.0, hips="Bone_000", hand="Bone_024", blade=1.3),
    # Four kicks. The moments follow from the foot that reaches out the farthest.
    "terazora": dict(file="terazora.glb", tall=.95, walk="Walking", kicks=("Roundhouse_Kick", "Double_kick_forward", "Sweeping_Kick", "Lunge_Spin_Kick"), stand=.0)}
# The same bones under a mixamo rig. Left and right change places.
NUMBERED = {"Bone_000": "Hips", "Bone_001": "Spine", "Bone_006": "Spine2", "Bone_028": "Head", "Bone_023": "LeftShoulder", "Bone_022": "LeftArm", "Bone_021": "LeftForeArm", "Bone_020": "LeftHand", "Bone_027": "RightShoulder", "Bone_026": "RightArm", "Bone_025": "RightForeArm", "Bone_024": "RightHand",
    "Bone_010": "LeftUpLeg", "Bone_009": "LeftLeg", "Bone_008": "LeftFoot", "Bone_014": "RightUpLeg", "Bone_013": "RightLeg", "Bone_012": "RightFoot"}
TAIL = ("Bone_018", "Bone_017", "Bone_016", "Bone_015")
# Those who fetch gold: four frames of drifting along, then four with a load. pose: the moments of the clip for each.
WORKERS = {"witch": dict(file="witch.glb", tall=.8, clip="mage_soell_cast", pose=(0, .03, .06, .03), full=(.40, .42, .44, .42))}
MAT.update(hex=glow("hex", "8a3cff", 1.6))
MAT.update(bombiron=material("bombiron", "17181c", .35, .8, 14, .3, .4, moss=False), fuse=glow("fuse", "ffb030", 9))
MAT["hex"].cycles.emission_sampling = 'NONE'

class Posed(m.Model):
    """A finished mesh that the sheet can lay out like any other model."""

def bring(file):
    old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "build", "models", file))
    new = [o for o in bpy.data.objects if o not in old]; return new, next(o for o in new if o.type == 'ARMATURE'), [o for o in new if o.type == 'MESH' and o.find_armature()]
def load(name): h = HEROES.get(name) or WORKERS[name]; return (h, *bring(h["file"]))

def longer(rig, body, h):
    """Makes the weapon in the hand longer, so it can be made out from high above."""
    b = rig.data.bones[h["hand"]]; o = body[0]; to = o.matrix_world.inverted() @ rig.matrix_world; c = to @ b.head_local; g = {x.index for x in o.vertex_groups if x.name in [h["hand"]] + [k.name for k in b.children_recursive]};   # the weapon may have a bone of its own
    unit = (to @ b.tail_local - c).length
    far = [v for v in o.data.vertices if v.groups and max(v.groups, key=lambda x: x.weight).group in g]; print("weapon", len(far), round(unit, 3), round(max((v.co - c).length for v in far), 3))
    end = max((v.co - c).length for v in far); start, span = (1.8 * unit, 1.5 * unit) if end > 3 * unit else (.4 * end, .4 * end)   # a short one begins right at the hand
    for v in far: d = (v.co - c).length; k = min(1, max(0, (d - start) / span)); v.co = c + (v.co - c) * (1 + (h["blade"] - 1) * k)

def put(rig, clip, t):
    """Puts the rig in a clip at t, 0 to 1."""
    act = next(a for a in bpy.data.actions if a.name == clip or a.name.startswith(clip + "_" + rig.name) or a.name.split(".")[0] == clip)
    ad = rig.animation_data or rig.animation_data_create()
    for tr in ad.nla_tracks: tr.mute = True
    ad.action = act
    if hasattr(ad, "action_slot") and len(act.slots): ad.action_slot = act.slots[0]
    a, b = act.frame_range; f = a + (b - a) * t; bpy.context.scene.frame_set(int(f), subframe=f % 1)

def copy(rig, src, t):
    """Gives a rig with numbered bones the pose another one is in, seen in a mirror."""
    F = Matrix.Diagonal((-1, 1, 1)); sw = src.matrix_world.to_3x3().normalized(); dw = rig.matrix_world.to_3x3().normalized(); B = rig.data.bones; S = src.data.bones; pre = "mixamorig:"; update = bpy.context.view_layer.update
    span = lambda o, a, b: (o.matrix_world @ o.data.bones[a].head_local - o.matrix_world @ o.data.bones[b].head_local).length; ratio = span(rig, "Bone_010", "Bone_008") / span(src, pre + "LeftUpLeg", pre + "LeftFoot")
    for p in rig.pose.bones: p.matrix_basis = Matrix()
    update()
    for b in B:
        if b.name not in NUMBERED: continue
        k = pre + NUMBERED[b.name]; sp = src.pose.bones[k]; d = F @ (sw @ sp.matrix.to_3x3().normalized() @ (sw @ S[k].matrix_local.to_3x3()).inverted()) @ F; fit = Matrix.Identity(3)
        if k.endswith(("Arm", "Leg")): fit = (dw @ (b.tail_local - b.head_local)).normalized().rotation_difference(F @ (sw @ (S[k].tail_local - S[k].head_local)).normalized()).to_matrix()   # the two do not rest with their limbs at the same angle
        p = rig.pose.bones[b.name]; at = p.head.copy()
        if b.name == "Bone_000": at = rig.matrix_world.inverted() @ (rig.matrix_world @ b.head_local + Vector((0, 0, ((src.matrix_world @ sp.head).z - (src.matrix_world @ S[k].head_local).z) * ratio)))
        p.matrix = Matrix.Translation(at) @ (dw.inverted() @ d @ fit @ dw @ b.matrix_local.to_3x3()).to_4x4(); update()
    for j, n in enumerate(TAIL): p = rig.pose.bones[n]; at = p.head.copy(); p.matrix = Matrix.Translation(at) @ (dw.inverted() @ Matrix.Rotation(.24 * math.sin(t * 2 * math.pi - j * .9), 3, "Z") @ Matrix.Rotation(-.1 * math.cos(t * 4 * math.pi - j), 3, "X") @ dw @ p.matrix.to_3x3().normalized()).to_4x4(); update()

def merge(me, N, name):
    """Adds things made here to a mesh that came from a file."""
    gm = N.mesh("extra"); first = len(me.materials)
    for x in gm.materials: me.materials.append(x)
    for x in gm.polygons: x.material_index += first
    gm.uv_layers.new(name=me.uv_layers[0].name); bm = bmesh.new(); bm.from_mesh(me); bm.from_mesh(gm); bm.to_mesh(me); bm.free(); me.name = name
def bomb(c, r=.075):
    N = Model(); c = Vector(c); ball(N, c, r, "bombiron", 1.2, n=14); cyl(N, c + Vector((0, 0, r * .8)), c + Vector((0, 0, r * 1.25)), r * .34, r * .34, "bombiron", 8, 1.6); p = c + Vector((0, 0, r * 1.2)); q = p + Vector((.02, 0, .04)); cyl(N, p, q, .008, .007, "straw", 5); ball(N, q, .024, "fuse", n=7); return N

def frames(name):
    """The 11 frames. For someone with several kicks, the four attack frames of each further one follow."""
    h, new, rig, body = load(name); out = []; hips = h.get("hips", "mixamorig:Hips"); W = rig.matrix_world
    if h.get("blade"): longer(rig, body, h)
    lender = None
    if h.get("lend"): more, lender, _ = bring(h["lend"]); new += more
    def go(clip, t):
        put(lender or rig, clip, t)
        if lender: copy(rig, lender, t)
    def way(end): a = W @ rig.pose.bones[hips].head; b = W @ rig.pose.bones[end].tail; return Vector((b.x - a.x, b.y - a.y))
    def turn(end): d = way(end); return -math.pi / 2 - math.atan2(d.y, d.x)   # how far the clip has to turn to aim ahead, which is -y
    moments = [(h["walk"], h["stand"], 0, h.get("hand"))] + [(h["walk"], i / 6, 0, h.get("hand")) for i in range(6)]
    for clip in h.get("kicks", ()):
        act = next(a for a in bpy.data.actions if a.name.startswith(clip)); secs = (act.frame_range[1] - act.frame_range[0]) / bpy.context.scene.render.fps; best = (0, 0, "")
        for k in range(8, 46):
            go(clip, k / 50)
            for foot in ("mixamorig:LeftFoot", "mixamorig:RightFoot"): z = (W @ rig.pose.bones[foot].tail).z; best = max(best, (way(foot).length * (1 if z > .12 else .8), k / 50, foot))
        _, t, foot = best; go(clip, t); aim = turn(foot); print("KICK", clip, foot, round(t, 2), round(secs, 2)); moments += [(clip, min(1, max(0, t + d / secs)), aim, foot) for d in (-.34, -.15, 0, .24)]
    if "cast" in h: go(h["cast"], h["at"][2]); aim = turn(h["hand"]); moments += [(h["cast"], t, aim, h["hand"]) for t in h["at"]]
    scale = None
    for i, (clip, t, aim, end) in enumerate(moments):
        go(clip, t); dg = bpy.context.evaluated_depsgraph_get()
        for o in body: me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg); me.transform(o.matrix_world)
        z = [v.co.z for v in me.vertices]
        if scale is None: scale = h["tall"] / (max(z) - min(z))
        hip = W @ rig.pose.bones[hips].head
        # over its own feet, whatever the clip does with the place it stands on
        fix = Matrix.Rotation(aim, 4, "Z") @ Matrix.Scale(scale, 4) @ Matrix.Translation((-hip.x, -hip.y, -min(z))); me.transform(fix); me.name = "%s%d" % (name, i)
        P = Posed(); P.me = me; tip = fix @ (W @ rig.pose.bones[end].tail) if end else Vector((0, 0, .5))
        if i in h.get("bomb", ()): me.attributes.new("tone", 'FLOAT', 'POINT').data.foreach_set("value", [1.] * len(me.vertices)); merge(me, bomb(tip + Vector((0, 0, .05))), me.name)
        if i < 11: P.marks = {"tip": tip}
        out.append(P)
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
        merge(me, N, "%s%d" % (name, i))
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
        setattr(m, name, one)
        if "light" in h: m.TIP_LIGHT[name] = h["light"]
    crew = []
    def worker(i, full):
        if not crew: crew.extend(witch())
        return crew[i + 4 * full]
    m.witch = worker
install()
