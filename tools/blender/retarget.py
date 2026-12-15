"""Retarget motion-capture actions between two humanoid armatures in Blender.

The source here is Quaternius's Universal Animation Library (CC0, a Rigify
deform skeleton) and the target is MPFB's `game_engine` rig, which uses the
Unreal-style bone names the game's characters are exported with.

Method: the target is first posed so every mapped bone points the way the
source bone points in its rest pose (T-pose against A-pose). That pose is the
reference. For each frame the change of each source bone from its rest, in
armature space, is applied to the target's reference, parents first. The
pelvis also takes the source's translation, scaled by the ratio of hip
heights, so steps and sits keep their weight.
"""
import bpy
from mathutils import Matrix, Vector

UAL_TO_GAME = {
    "DEF-hips": "pelvis",
    "DEF-spine.001": "spine_01",
    "DEF-spine.002": "spine_02",
    "DEF-spine.003": "spine_03",
    "DEF-neck": "neck_01",
    "DEF-head": "head",
}
for side, s in (("L", "l"), ("R", "r")):
    UAL_TO_GAME.update({
        f"DEF-shoulder.{side}": f"clavicle_{s}",
        f"DEF-upper_arm.{side}": f"upperarm_{s}",
        f"DEF-forearm.{side}": f"lowerarm_{s}",
        f"DEF-hand.{side}": f"hand_{s}",
        f"DEF-thigh.{side}": f"thigh_{s}",
        f"DEF-shin.{side}": f"calf_{s}",
        f"DEF-foot.{side}": f"foot_{s}",
        f"DEF-toe.{side}": f"ball_{s}",
    })
    for finger in ("index", "middle", "ring", "pinky"):
        for k in (1, 2, 3):
            UAL_TO_GAME[f"DEF-f_{finger}.0{k}.{side}"] = f"{finger}_0{k}_{s}"
    for k in (1, 2, 3):
        UAL_TO_GAME[f"DEF-thumb.0{k}.{side}"] = f"thumb_0{k}_{s}"


def ordered(arm):
    """Bones parents first."""
    out = []

    def walk(b):
        out.append(b)
        for c in b.children:
            walk(c)
    for b in arm.data.bones:
        if b.parent is None:
            walk(b)
    return out


def rot(m):
    return m.to_3x3().normalized()


class Retargeter:
    def __init__(self, source, target, mapping=UAL_TO_GAME, root_source="DEF-hips", root_target="pelvis"):
        self.src = source
        self.dst = target
        self.map = {k: v for k, v in mapping.items() if k in source.data.bones and v in target.data.bones}
        self.inv = {v: k for k, v in self.map.items()}
        self.order = ordered(target)
        self.root_s = root_source
        self.root_t = root_target
        sw = source.matrix_world
        tw = target.matrix_world
        # Everything below works in the target's armature space.
        self.s2t = tw.inverted() @ sw
        self.s_rest = {n: rot(self.s2t @ source.data.bones[n].matrix_local) for n in self.map}
        self.s_hip = (self.s2t @ source.data.bones[root_source].head_local.to_4d()).to_3d()
        self.t_hip = target.data.bones[root_target].head_local.copy()
        self.scale = self.t_hip.z / max(1e-6, self.s_hip.z)
        self.reference = self.matched_rest()

    def matched_rest(self):
        """Target armature-space rotations that point each mapped bone along
        its source's rest direction, keeping the target's roll."""
        ref = {}
        for b in self.order:
            rest = rot(b.matrix_local)
            if b.name in self.inv:
                sname = self.inv[b.name]
                sb = self.src.data.bones[sname]
                sdir = (rot(self.s2t) @ (sb.tail_local - sb.head_local)).normalized()
                tdir = (b.tail_local - b.head_local).normalized()
                # Hands, feet and fingers follow their own direction; the
                # spine and pelvis keep the target's posture.
                if b.name in ("pelvis",):
                    ref[b.name] = rest
                    continue
                delta = tdir.rotation_difference(sdir).to_matrix()
                ref[b.name] = delta @ rest
            else:
                ref[b.name] = rest
        return ref

    def pose_frame(self):
        """Pose the target from the source's current evaluated pose."""
        src_pose = {}
        for sname in self.map:
            pb = self.src.pose.bones[sname]
            src_pose[sname] = self.s2t @ pb.matrix
        arm_space = {}
        for b in self.order:
            name = b.name
            pb = self.dst.pose.bones[name]
            if name in self.inv:
                sname = self.inv[name]
                d = rot(src_pose[sname]) @ self.s_rest[sname].inverted()
                r = d @ self.reference[name]
            else:
                parent_rest = rot(b.parent.matrix_local) if b.parent else Matrix.Identity(3)
                parent_now = arm_space[b.parent.name].to_3x3() if b.parent else Matrix.Identity(3)
                r = parent_now @ parent_rest.inverted() @ rot(b.matrix_local)
            # Head position follows from the parent unless this is the root.
            if b.parent is None:
                head = b.head_local.copy()
            elif name == self.root_t and self.root_s in self.map:
                shead = src_pose[self.root_s].to_translation()
                offset = (shead - self.s_hip) * self.scale
                head = self.t_hip + offset
            else:
                prest = b.parent.matrix_local
                local_head = prest.inverted() @ b.head_local
                parent = arm_space[b.parent.name]
                head = parent @ local_head
            m = Matrix.Translation(head) @ r.to_4x4()
            arm_space[name] = m
            pb.matrix_basis = self.local_basis(b, m, arm_space)
        return arm_space

    def local_basis(self, b, m, arm_space):
        rest = b.matrix_local
        if b.parent:
            parent_pose = arm_space[b.parent.name]
            parent_rest = b.parent.matrix_local
            local_rest = parent_rest.inverted() @ rest
            return local_rest.inverted() @ parent_pose.inverted() @ m
        return rest.inverted() @ m

    def bake(self, action_name, source_action, frames=None, step=1):
        """Bake one source action onto a new target action."""
        scene = bpy.context.scene
        self.src.animation_data_create()
        self.src.animation_data.action = source_action
        if hasattr(self.src.animation_data, "action_slot") and source_action.slots:
            self.src.animation_data.action_slot = source_action.slots[0]
        f0, f1 = (int(source_action.frame_range[0]), int(source_action.frame_range[1])) if frames is None else frames
        self.dst.animation_data_create()
        act = bpy.data.actions.new(action_name)
        act.use_fake_user = True
        self.dst.animation_data.action = act
        for f in range(f0, f1 + 1, step):
            scene.frame_set(f)
            self.pose_frame()
            for b in self.order:
                pb = self.dst.pose.bones[b.name]
                pb.rotation_mode = "QUATERNION"
                pb.keyframe_insert("rotation_quaternion", frame=f - f0)
                if b.name == self.root_t:
                    pb.keyframe_insert("location", frame=f - f0)
        return act
