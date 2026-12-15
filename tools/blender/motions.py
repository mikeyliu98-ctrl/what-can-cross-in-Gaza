"""Motion clips for the game's people, written to models/people/motions.glb.

    python3 tools/blender/motions.py [OUTDIR]      # with `pip install bpy`

Locomotion, idles, talking and sitting are motion capture from Quaternius's
Universal Animation Library (CC0), retargeted onto MPFB's `game_engine`
skeleton (retarget.py). The everyday work the game shows and the library
lacks (stirring a pot, sweeping, reading the paper, sitting with the knees
drawn up, leaning on a counter, reaching to a shelf, carrying a jerrycan or a
flour sack) is keyed here on top of those captures: hands are placed with a
two-bone IK solve and the spine and head are bent by hand, so the breathing
and weight shifts of the capture underneath stay alive.

Clips are exported with rotation tracks for every bone and a position track
for the pelvis only. The game scales that track to each body's hip height
(Skeleton3D.motion_scale), so one library drives every body. Ground speeds
of the walking clips go to motions.json so the game can match cadence to
speed without the feet sliding.
"""
import json
import math
import os
import sys

import bpy  # first: provides mathutils for the PyPI module
from mathutils import Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import people  # noqa: E402
import retarget  # noqa: E402

FPS = 30

# Game name: (library clip, loops)
CLIPS = {
    "idle": ("Idle_Loop", True),
    "talk": ("Idle_Talking_Loop", True),
    "walk": ("Walk_Loop", True),
    "walk_calm": ("Walk_Formal_Loop", True),
    "jog": ("Jog_Fwd_Loop", True),
    "sprint": ("Sprint_Loop", True),
    "sit": ("Sitting_Idle_Loop", True),
    "sit_talk": ("Sitting_Talking_Loop", True),
    "sit_down": ("Sitting_Enter", False),
    "stand_up": ("Sitting_Exit", False),
    "kneel_work": ("Fixing_Kneeling", True),
    "crouch": ("Crouch_Idle_Loop", True),
    "reach": ("Interact", False),
    "pick_up": ("PickUp_Table", False),
    "push": ("Push_Loop", True),
    "drive": ("Driving_Loop", True),
}
WALKS = ("walk", "walk_calm", "jog", "sprint")


class Pose:
    """An armature-space pose that can be edited bone by bone (children
    follow their parents) and then written back to the pose bones."""

    def __init__(self, rig):
        self.rig = rig
        self.order = retarget.ordered(rig)
        self.m = {pb.name: pb.matrix.copy() for pb in rig.pose.bones}
        self.kids = {b.name: [c.name for c in b.children_recursive] for b in rig.data.bones}

    def head(self, n):
        return self.m[n].to_translation()

    def rotate(self, n, rot, pivot=None):
        p = self.head(n) if pivot is None else pivot
        r = Matrix.Translation(p) @ rot.to_4x4() @ Matrix.Translation(-p)
        for k in [n] + self.kids[n]:
            self.m[k] = r @ self.m[k]

    def turn(self, n, axis, angle):
        """Rotate a bone and what hangs from it about an armature axis."""
        self.rotate(n, Matrix.Rotation(angle, 3, Vector(axis)))

    def aim(self, n, towards, child, weight=1.0):
        """Point the bone's head-to-child-head line along `towards`."""
        cur = (self.head(child) - self.head(n)).normalized()
        q = cur.rotation_difference(Vector(towards).normalized())
        if weight < 1.0:
            q = Quaternion().slerp(q, weight)
        self.rotate(n, q.to_matrix())

    def ik(self, upper, lower, end, target, pole, weight=1.0):
        """Two-bone IK: put `end`'s head at `target`, the middle joint bent
        towards `pole`."""
        s = self.head(upper)
        a = (self.head(lower) - s).length
        b = (self.head(end) - self.head(lower)).length
        target = self.head(end).lerp(Vector(target), weight)
        d = target - s
        dist = max(abs(a - b) * 1.001, min(d.length, (a + b) * 0.999))
        dn = d.normalized()
        pv = Vector(pole) - s
        pn = (pv - dn * pv.dot(dn))
        pn = pn.normalized() if pn.length > 1e-6 else dn.orthogonal().normalized()
        ca = (a * a + dist * dist - b * b) / (2 * a * dist)
        sa = math.sqrt(max(0.0, 1 - ca * ca))
        elbow = s + dn * a * ca + pn * a * sa
        self.aim(upper, elbow - s, lower)
        self.aim(lower, s + dn * dist - elbow, end)

    def keep_rotation(self, n, saved):
        """Turn a bone back to an armature-space orientation it had."""
        cur = self.m[n].to_3x3().normalized()
        self.rotate(n, saved.to_3x3().normalized() @ cur.inverted())

    def lift(self, n, offset):
        r = Matrix.Translation(Vector(offset))
        for k in [n] + self.kids[n]:
            self.m[k] = r @ self.m[k]

    def write(self, frame):
        rig = self.rig
        for b in self.order:
            pb = rig.pose.bones[b.name]
            pb.rotation_mode = "QUATERNION"
            rest = b.matrix_local
            if b.parent:
                local_rest = b.parent.matrix_local.inverted() @ rest
                basis = local_rest.inverted() @ self.m[b.parent.name].inverted() @ self.m[b.name]
            else:
                basis = rest.inverted() @ self.m[b.name]
            pb.matrix_basis = basis
        bpy.context.view_layer.update()
        for b in self.order:
            pb = rig.pose.bones[b.name]
            pb.keyframe_insert("rotation_quaternion", frame=frame)
            if b.name == "pelvis":
                pb.keyframe_insert("location", frame=frame)


def sample(rig, action, t):
    """Evaluate `action` on the rig at a fraction of its length."""
    rig.animation_data.action = action
    if hasattr(rig.animation_data, "action_slot") and action.slots:
        rig.animation_data.action_slot = action.slots[0]
    f0, f1 = action.frame_range
    bpy.context.scene.frame_set(int(round(f0 + (f1 - f0) * t)))
    return Pose(rig)


def keyed(rig, name, base, frames, edit):
    """A new clip: each frame starts from `base` at the same phase and is
    edited by `edit(pose, t)`."""
    poses = []
    for f in range(frames + 1):
        t = f / frames
        p = sample(rig, base, t % 1.0)
        edit(p, t)
        poses.append(p)
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data.action = act
    for f, p in enumerate(poses):
        p.write(f)
    return act


def smooth(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


# Blender's MakeHuman faces -Y; +X is the body's left.
FWD, LEFT, UP = Vector((0, -1, 0)), Vector((1, 0, 0)), Vector((0, 0, 1))


def bend_spine(p, forward=0.0, side=0.0, twist=0.0):
    """Spread a bend over the three spine bones."""
    for n in ("spine_01", "spine_02", "spine_03"):
        if forward:
            p.turn(n, LEFT, -forward / 3)
        if side:
            p.turn(n, FWD, side / 3)
        if twist:
            p.turn(n, UP, twist / 3)


def look(p, pitch=0.0, yaw=0.0):
    p.turn("neck_01", LEFT, -pitch * 0.4)
    p.turn("head", LEFT, -pitch * 0.6)
    if yaw:
        p.turn("neck_01", UP, yaw * 0.4)
        p.turn("head", UP, yaw * 0.6)


def at(p, x, y, z, base="pelvis"):
    """A point in the body's frame, from the pelvis on the floor plan."""
    h = p.head(base)
    return Vector((h.x + x, h.y - y, z))


def plant_feet(p, t):
    """The library's idles stand with the feet wide and one far behind the
    other; put them under the hips, one a little ahead, flat as they were."""
    pel = p.head("pelvis")
    for s, n, ahead in ((1, "l", 0.05), (-1, "r", -0.03)):
        foot = p.m["foot_" + n].copy()
        ball = p.m["ball_" + n].copy()
        target = Vector((pel.x + 0.115 * s, pel.y - ahead, p.head("foot_" + n).z))
        p.ik("thigh_" + n, "calf_" + n, "foot_" + n, target, Vector((pel.x + 0.15 * s, pel.y - 0.8, pel.z - 0.4)))
        p.keep_rotation("foot_" + n, foot)
        p.keep_rotation("ball_" + n, ball)


def pitch_to(p, n, point, z):
    """Pitch bone `n` about its head, straight up or down, so that `point`
    (which hangs from it) rises to height `z`."""
    pivot = p.head(n)
    r = point - pivot
    flat = Vector((r.x, r.y, 0.0))
    dz = max(-r.length * 0.99, min(r.length * 0.99, z - pivot.z))
    want = flat.normalized() * math.sqrt(max(r.length ** 2 - dz * dz, 0.0)) + Vector((0, 0, dz))
    p.rotate(n, r.rotation_difference(want).to_matrix())


def grounder(rig):
    """An edit that keeps both feet out of the floor. A foot near the floor
    lies flat (only its heading kept from the clip), the toes follow the
    foot without the library's roll, and the ankle, the ball and the toe
    tips never go below where they rest standing, so a lifting foot rolls
    over its toes."""
    bones = rig.data.bones
    rest = {}
    for n in "lr":
        foot, ball = bones["foot_" + n], bones["ball_" + n]
        rest[n] = {"ankle": foot.head_local.z, "ball": ball.head_local.z, "toe": ball.tail_local.z,
                   "length": ball.length, "foot": foot.matrix_local.to_3x3(),
                   "toes": foot.matrix_local.to_3x3().inverted() @ ball.matrix_local.to_3x3()}

    def heading(m):
        d = m.col[1].copy()
        d.z = 0.0
        return d.normalized()

    def ground(p, t):
        for n, r in rest.items():
            foot, ball = "foot_" + n, "ball_" + n
            if p.head(foot).z < r["ankle"]:
                target = p.head(foot).copy()
                target.z = r["ankle"]
                p.ik("thigh_" + n, "calf_" + n, foot, target, p.head("calf_" + n) + FWD * 0.5)
            cur = p.m[foot].to_3x3().normalized()
            flat = heading(r["foot"]).rotation_difference(heading(cur)).to_matrix() @ r["foot"]
            w = smooth((r["ankle"] + 0.04 - p.head(foot).z) / 0.03)
            if w > 0:
                p.keep_rotation(foot, cur.to_quaternion().slerp(flat.to_quaternion(), w).to_matrix())
            if p.head(ball).z < r["ball"]:
                pitch_to(p, foot, p.head(ball), r["ball"])
            p.keep_rotation(ball, p.m[foot].to_3x3().normalized() @ r["toes"])
            tip = p.m[ball] @ Vector((0, r["length"], 0))
            if tip.z < r["toe"]:
                pitch_to(p, ball, tip, r["toe"])
    return ground


def rekey(rig, act, edit):
    """The same clip again, every frame edited by `edit(pose, t)`."""
    f0, f1 = act.frame_range
    frames = max(1, int(round(f1 - f0)))
    poses = []
    for f in range(frames + 1):
        p = sample(rig, act, f / frames)
        edit(p, f / frames)
        poses.append(p)
    name = act.name
    new = bpy.data.actions.new(name + "_rekeyed")
    new.use_fake_user = True
    rig.animation_data.action = new
    for f, p in enumerate(poses):
        p.write(f)
    bpy.data.actions.remove(act)
    new.name = name
    return new


def grounded(rig, lib):
    """Every clip again with the feet kept out of the floor."""
    edit = grounder(rig)
    return {name: rekey(rig, act, edit) for name, act in lib.items()}


# Clips whose body should be carried upright, as people stand and walk; the
# library's versions slouch, with the upper chest pitched well forward and
# the head hanging. The chores that look down keep their own bend.
UPRIGHT = ("idle", "talk", "walk", "walk_calm", "sit", "sit_talk")


def pitch(p, v):
    """How far `v` leans forward of straight up, in the body's own frame."""
    left = p.head("thigh_l") - p.head("thigh_r")
    left.z = 0.0
    fwd = left.normalized().cross(UP)
    return math.atan2(v.dot(fwd), v.dot(UP)), fwd


def lean_by(p, v, angle, bones):
    """Turn the bones (each by its share of the turn; the shares add up to
    one, since a turned bone carries those above it) so that `v`,
    which they carry, leans `angle` further forward."""
    a, fwd = pitch(p, v)
    side = v - fwd * v.dot(fwd) - UP * v.dot(UP)
    reach = math.hypot(v.dot(fwd), v.dot(UP))
    want = side + fwd * reach * math.sin(a + angle) + UP * reach * math.cos(a + angle)
    q = v.rotation_difference(want)
    for name, share in bones:
        p.rotate(name, Quaternion().slerp(q, share).to_matrix())


def chest(p):
    return p.head("neck_01") - p.head("spine_03")


def crown(p):
    return p.m["head"].col[1].to_3d()


def stand_tall(rig, act):
    """Straighten a slouching clip by a constant amount, so its own
    breathing, sway and nods are kept: the upper chest is brought back to
    within 5 degrees of its rest lean, then the head is turned to look
    about 4 degrees below level."""
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    rest = Pose(rig)
    chest_rest = pitch(rest, chest(rest))[0]
    head_rest = pitch(rest, crown(rest))[0]
    f0, f1 = act.frame_range
    frames = max(1, int(round(f1 - f0)))
    leans, heads = [], []
    for f in range(0, frames + 1, 3):
        p = sample(rig, act, f / frames)
        leans.append(pitch(p, chest(p))[0])
        heads.append(pitch(p, crown(p))[0])
    back = max(0.0, sum(leans) / len(leans) - (chest_rest + math.radians(5)))
    # Straightening the chest tips the head back with it; bring it level.
    lift = sum(heads) / len(heads) - back - (head_rest + math.radians(4))
    spine = (("spine_01", 1 / 3), ("spine_02", 1 / 3), ("spine_03", 1 / 3))
    neck = (("neck_01", 0.4), ("head", 0.6))

    def straighten(p, t):
        if back:
            lean_by(p, chest(p), -back, spine)
        if abs(lift) > 1e-4:
            lean_by(p, crown(p), -lift, neck)
    print(act.name, "straightened by", round(math.degrees(back), 1), "head raised by", round(math.degrees(lift), 1))
    return rekey(rig, act, straighten)


def custom_clips(rig, lib):
    for name in ("idle", "talk"):
        src = lib[name]
        f0, f1 = src.frame_range
        lib[name] = keyed(rig, name + "_planted", src, int(f1 - f0), plant_feet)
        bpy.data.actions.remove(src)
        lib[name].name = name
    idle, sit = lib["idle"], lib["sit"]
    clips = {}
    hip = rig.data.bones["pelvis"].head_local.z

    def cook(p, t):
        bend_spine(p, forward=0.16)
        look(p, pitch=0.42, yaw=-0.08)
        a = t * math.tau * 2
        stir = at(p, -0.1 + 0.055 * math.cos(a), 0.44 + 0.045 * math.sin(a), hip + 0.08)
        p.ik("upperarm_r", "lowerarm_r", "hand_r", stir, at(p, -0.6, -0.2, hip + 0.25))
        p.ik("upperarm_l", "lowerarm_l", "hand_l", at(p, 0.15, 0.4, hip + 0.06), at(p, 0.6, -0.2, hip + 0.25))
    clips["cook"] = keyed(rig, "cook", idle, 60, cook)

    def sweep(p, t):
        s = math.sin(t * math.tau)
        bend_spine(p, forward=0.3, twist=0.22 * s)
        look(p, pitch=0.5, yaw=-0.2 * s)
        foot = at(p, -0.05 + 0.32 * s, 0.62, 0.02)
        top = at(p, 0.1 + 0.06 * s, 0.24, hip + 0.28)
        p.ik("upperarm_l", "lowerarm_l", "hand_l", top, at(p, 0.6, 0.0, hip + 0.1))
        p.ik("upperarm_r", "lowerarm_r", "hand_r", top.lerp(foot, 0.42), at(p, -0.6, 0.1, hip))
    clips["sweep"] = keyed(rig, "sweep", idle, 48, sweep)

    def lean(p, t):
        bend_spine(p, forward=0.22)
        look(p, pitch=0.12)
        for s, n in ((1, "l"), (-1, "r")):
            p.ik("upperarm_" + n, "lowerarm_" + n, "hand_" + n, at(p, 0.22 * s, 0.42, hip + 0.02), at(p, 0.7 * s, -0.3, hip + 0.3))
    clips["lean"] = keyed(rig, "lean", idle, 60, lean)

    def browse(p, t):
        w = smooth((math.sin(t * math.tau) - 0.3) / 0.6)
        look(p, pitch=-0.18 * w + 0.05 * (1 - w), yaw=-0.25 * w)
        p.ik("upperarm_r", "lowerarm_r", "hand_r", at(p, -0.22, 0.48, hip + 0.62), at(p, -0.7, 0.2, hip + 0.2), weight=w)
    clips["browse"] = keyed(rig, "browse", idle, 150, browse)

    def read(p, t):
        breath = 0.01 * math.sin(t * math.tau)
        bend_spine(p, forward=0.12)
        look(p, pitch=0.55 + breath)
        chest = p.head("spine_03")
        for s, n in ((1, "l"), (-1, "r")):
            hand = Vector((chest.x + 0.13 * s, chest.y - 0.3, chest.z - 0.12 + breath))
            p.ik("upperarm_" + n, "lowerarm_" + n, "hand_" + n, hand, Vector((chest.x + 0.6 * s, chest.y + 0.1, chest.z - 0.45)))
    clips["read"] = keyed(rig, "read", sit, 60, read)

    def hug(p, t):
        breath = 0.006 * math.sin(t * math.tau)
        # Down onto the floor or a mattress, leaning on the knees.
        p.lift("pelvis", (0, 0.05, 0.13 - p.head("pelvis").z))
        bend_spine(p, forward=0.42 + breath)
        look(p, pitch=0.12)
        for s, n in ((1, "l"), (-1, "r")):
            p.ik("thigh_" + n, "calf_" + n, "foot_" + n, at(p, 0.12 * s, 0.36, 0.09), at(p, 0.2 * s, 0.9, 1.2))
        knee = (p.head("calf_l") + p.head("calf_r")) / 2
        for s, n in ((1, "l"), (-1, "r")):
            hand = Vector((knee.x - 0.04 * s, knee.y - 0.08, knee.z - 0.12))
            p.ik("upperarm_" + n, "lowerarm_" + n, "hand_" + n, hand, Vector((knee.x + 0.7 * s, knee.y + 0.3, knee.z)))
    clips["hug"] = keyed(rig, "hug", sit, 80, hug)

    # Loads, layered over the walk in the game on the arms and spine only.
    def can(p, t):
        bend_spine(p, side=0.1)
        p.turn("clavicle_r", FWD, 0.08)
        p.ik("upperarm_r", "lowerarm_r", "hand_r", at(p, -0.27, 0.02, hip - 0.25), at(p, -0.8, 0.0, hip + 0.3))
    clips["carry_can"] = keyed(rig, "carry_can", idle, 2, can)

    def sack(p, t):
        bend_spine(p, forward=-0.1)
        look(p, pitch=-0.05)
        chest = p.head("spine_03")
        for s, n in ((1, "l"), (-1, "r")):
            p.ik("upperarm_" + n, "lowerarm_" + n, "hand_" + n, Vector((chest.x + 0.15 * s, chest.y - 0.3, chest.z - 0.06)), Vector((chest.x + 0.8 * s, chest.y + 0.2, chest.z - 0.3)))
    clips["carry_sack"] = keyed(rig, "carry_sack", idle, 2, sack)
    return clips


# Share of the cycle each foot is on the ground: about 55% walking, 42%
# jogging and 32% sprinting.
DUTY = {"walk": 0.55, "walk_calm": 0.55, "jog": 0.42, "sprint": 0.32}


def ground_speed(rig, action, duty):
    """Metres per second. In place, a planted foot slides back at the
    ground speed for its share of the cycle, so its fore-and-aft range over
    that time gives the speed."""
    rig.animation_data.action = action
    if hasattr(rig.animation_data, "action_slot") and action.slots:
        rig.animation_data.action_slot = action.slots[0]
    f0, f1 = map(int, action.frame_range)
    ys = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        ys.append((rig.matrix_world @ rig.pose.bones["ball_l"].head).y)
    return (max(ys) - min(ys)) / (duty * (f1 - f0) / FPS)


def build(out):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    body = people.Body("man", people.BODIES["man"])
    rig = body.rig
    rig.animation_data_create()
    # Baking only needs the skeleton; skip skinning the body every frame.
    body.mesh.hide_viewport = True
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=people.UAL)
    src = [o for o in set(bpy.data.objects) - before if o.type == "ARMATURE"][0]
    for o in set(bpy.data.objects) - before:
        if o.type != "ARMATURE":
            bpy.data.objects.remove(o)
    src.location.x = 2.0
    library = {a.name: a for a in bpy.data.actions}
    rt = retarget.Retargeter(src, rig)
    lib = {}
    for name, (clip, _) in CLIPS.items():
        lib[name] = rt.bake(name, library[clip])
    for name in UPRIGHT:
        lib[name] = stand_tall(rig, lib[name])
    lib.update(custom_clips(rig, lib))
    lib = grounded(rig, lib)
    info = {"hip_height": rig.data.bones["pelvis"].head_local.z, "fps": FPS, "clips": {}}
    for name, act in lib.items():
        f0, f1 = act.frame_range
        info["clips"][name] = {"length": (f1 - f0) / FPS, "loop": CLIPS.get(name, (None, True))[1]}
    for name in WALKS:
        info["clips"][name]["speed"] = round(ground_speed(rig, lib[name], DUTY[name]), 3)
    # Only the game's clips go out, on a small skinned carrier mesh.
    for a in list(bpy.data.actions):
        if a.name not in lib:
            bpy.data.actions.remove(a)
    bpy.data.objects.remove(src)
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o != body.mesh:
            bpy.data.objects.remove(o)
    body.mesh.hide_viewport = False
    dec = body.mesh.modifiers.new("lo", "DECIMATE")
    dec.ratio = 0.03
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    os.makedirs(out, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    body.mesh.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(out, "motions.glb"), export_format="GLB", use_selection=True,
        export_apply=True, export_animations=True, export_animation_mode="ACTIONS",
        export_force_sampling=True, export_frame_range=False, export_morph=False,
        export_materials="NONE", export_optimize_animation_size=True, export_def_bones=False,
        export_reset_pose_bones=True, export_rest_position_armature=True)
    with open(os.path.join(out, "motions.json"), "w") as f:
        json.dump(info, f, indent=1, sort_keys=True)
    return info


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    print(json.dumps(build(argv[0] if argv else people.OUT), indent=1))
