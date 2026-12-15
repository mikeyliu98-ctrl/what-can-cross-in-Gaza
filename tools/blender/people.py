"""Rigged Gaza residents, built in Blender and exported as glTF.

    python3 tools/blender/people.py [OUTDIR] [body ...]      # with `pip install bpy`

Needs MPFB 2 installed as a Blender extension (`bl_ext.user_default.mpfb`,
https://github.com/makehumancommunity/mpfb2; its bodies, targets, rigs and
weights are CC0) and the CC0 Universal Animation Library glTF by Quaternius
(see tools/blender/README.md for the download).

Each body is a MakeHuman mesh shaped by MPFB's macro targets, rigged with the
53-bone `game_engine` skeleton and its weights. Clothes, the hijab, caps,
hair and beards are modelled here on MakeHuman's fitting helpers (tights,
skirt and hair shells) and on the head itself, then skinned from the body.
Faces carry blend shapes for speech, blinking and a smile. Every garment is
its own mesh so the game can dress one body many ways. A vertex colour on
the body marks the skin each garment covers, so the game can hide it and
nothing pokes through.

The motion clips are retargeted from the Universal Animation Library onto the
same skeleton (retarget.py) and the poses the game needs that the library
lacks (cooking, reading, sweeping, hugging the knees, carrying water and
flour) are keyed here. They are written once to models/people/motions.glb.
"""
import math
import os
import random
import sys

import bpy  # first: provides bmesh and mathutils for the PyPI module
import bmesh
from mathutils import Matrix, Vector, bvhtree, noise

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import retarget  # noqa: E402

MPFB = "bl_ext.user_default.mpfb"
UAL = os.environ.get("UAL_GLTF", "/tmp/dl/ual/glTF/AnimationLibrary_Godot_Standard.gltf")
OUT = os.path.join(ROOT, "models", "people")


def mpfb():
    if MPFB not in bpy.context.preferences.addons:
        bpy.ops.preferences.addon_enable(module=MPFB)
    import importlib
    hs = importlib.import_module(MPFB + ".services.humanservice").HumanService
    ts = importlib.import_module(MPFB + ".services.targetservice").TargetService
    ls = importlib.import_module(MPFB + ".services.locationservice").LocationService
    return hs, ts, ls


# Bodies. Gaza's population is young; the game shows adults of working age
# and older neighbours. MakeHuman's "race" blend only steers proportions and
# face shape; skin colour is set by the game from the player's tone choice.
BODIES = {
    "woman": dict(gender=0.0, age=0.5, muscle=0.5, weight=0.55, height=0.42, proportions=0.6),
    "man": dict(gender=1.0, age=0.52, muscle=0.58, weight=0.52, height=0.52, proportions=0.6),
    "nonbinary": dict(gender=0.5, age=0.47, muscle=0.5, weight=0.45, height=0.47, proportions=0.62),
    "elder_woman": dict(gender=0.0, age=0.88, muscle=0.4, weight=0.68, height=0.36, proportions=0.5),
    "elder_man": dict(gender=1.0, age=0.9, muscle=0.42, weight=0.56, height=0.45, proportions=0.5),
}
RACE = {"asian": 0.1, "caucasian": 0.78, "african": 0.12}

# What each body can wear. The game picks among these by variant.
WARDROBE = {
    "woman": ["hijab", "hair_long", "cap", "shirt", "jacket", "sweater", "jilbab", "thobe", "trousers", "shoes", "boots", "vest", "pack"],
    "man": ["hair_short", "beard", "cap", "shirt", "jacket", "sweater", "trousers", "shoes", "boots", "vest", "pack", "kufiya"],
    "nonbinary": ["hair_short", "hijab", "cap", "shirt", "jacket", "sweater", "trousers", "shoes", "boots", "vest", "pack"],
    "elder_woman": ["hijab", "jilbab", "thobe", "trousers", "shoes"],
    "elder_man": ["hair_short", "cap", "beard", "kufiya", "jacket", "sweater", "shirt", "trousers", "shoes", "jalabiya"],
}

MATERIAL_COLOURS = {
    "skin": (0.62, 0.42, 0.3, 1),
    "eye": (0.9, 0.88, 0.85, 1),
    "teeth": (0.85, 0.82, 0.74, 1),
    "lashes": (0.03, 0.025, 0.02, 1),
    "hair": (0.05, 0.035, 0.03, 1),
    "cloth": (0.5, 0.5, 0.5, 1),
    "leather": (0.12, 0.09, 0.07, 1),
    "sole": (0.08, 0.08, 0.08, 1),
    "wfp": (0.0, 0.47, 0.74, 1),
    "navy": (0.07, 0.28, 0.47, 1),
    "reflective": (0.82, 0.82, 0.78, 1),
    "embroidery": (0.65, 0.1, 0.1, 1),
    "agal": (0.02, 0.02, 0.02, 1),
    "pack": (0.05, 0.06, 0.07, 1),
    "pack_strap": (0.03, 0.03, 0.035, 1),
}


def material(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    base = name.split(".")[0]
    b.inputs["Base Color"].default_value = MATERIAL_COLOURS.get(base, MATERIAL_COLOURS["cloth"])
    b.inputs["Roughness"].default_value = 0.85 if base not in ("eye", "teeth") else 0.2
    return m


# --------------------------------------------------------------------------
# Body

class Body:
    def __init__(self, name, spec):
        self.name = name
        hs, ts, ls = mpfb()
        self.hs, self.ts, self.ls = hs, ts, ls
        macro = dict(spec)
        macro.update(cupsize=0.5, firmness=0.5, race=dict(RACE))
        self.mesh = hs.create_human(macro_detail_dict=macro)
        self.mesh.name = name
        # Freeze the macro shape so expression shape keys sit on top of it.
        ts.bake_targets(self.mesh)
        self.rig = hs.add_builtin_rig(self.mesh, "game_engine")
        self.rig.name = "Armature"
        self.rig.data.name = name + "_skeleton"
        for m in list(self.mesh.modifiers):
            if m.type == "MASK":
                self.mesh.modifiers.remove(m)
        self.bones = {b.name: (self.rig.matrix_world @ b.head_local, self.rig.matrix_world @ b.tail_local) for b in self.rig.data.bones}
        self.group_index = {g.name: g.index for g in self.mesh.vertex_groups}

    def head(self, bone):
        return self.bones[bone][0]

    def joint(self, name):
        """Centre of one of MakeHuman's joint helper cubes."""
        if not hasattr(self, "_joints"):
            self._joints = {}
            mw = self.mesh.matrix_world
            sums = {}
            for v in self.mesh.data.vertices:
                for g in v.groups:
                    n = self.mesh.vertex_groups[g.group].name
                    if n.startswith("joint-"):
                        acc = sums.setdefault(n, [Vector(), 0])
                        acc[0] += mw @ v.co
                        acc[1] += 1
            self._joints = {k: a / n for k, (a, n) in sums.items()}
        return self._joints["joint-" + name]

    def tail(self, bone):
        return self.bones[bone][1]

    def add_expressions(self):
        """Blend shapes for lip sync, blinks and a smile, from MakeHuman's
        expression units."""
        root = os.path.join(self.ls.get_mpfb_data("targets"), "expression", "units", "caucasian")
        self.mesh.shape_key_add(name="Basis", from_mix=False)
        for key, files in {
            "mouth_open": ["mouth-open"],
            "blink": ["eye-left-closure", "eye-right-closure"],
            "smile": ["mouth-corner-puller"],
        }.items():
            sks = [self.ts.load_target(self.mesh, os.path.join(root, f + ".target.gz"), weight=0.0, name=key + "_" + f) for f in files]
            if len(sks) > 1:
                # Merge both eyes into one key.
                for sk in sks:
                    sk.value = 1.0
                merged = self.mesh.shape_key_add(name=key, from_mix=True)
                for sk in sks:
                    self.mesh.shape_key_remove(sk)
                merged.value = 0.0
            else:
                sks[0].name = key
                sks[0].value = 0.0

    def extract(self, group, keep=None, name=None, mat="cloth"):
        """Copy the faces of a helper or body group into a new object, with
        the rig weights the base mesh carries for those vertices."""
        me = self.mesh.data.copy()
        ob = bpy.data.objects.new(name or group, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.matrix_world = self.mesh.matrix_world.copy()
        if me.shape_keys:
            ob.shape_key_clear()
        bm = bmesh.new()
        bm.from_mesh(me)
        dl = bm.verts.layers.deform.active
        gi = self.group_index[group]
        mw = ob.matrix_world
        drop = []
        for v in bm.verts:
            if gi not in v[dl] or (keep and not keep(mw @ v.co)):
                drop.append(v)
        bmesh.ops.delete(bm, geom=drop, context="VERTS")
        bm.to_mesh(me)
        bm.free()
        me.materials.clear()
        me.materials.append(material(mat))
        for poly in me.polygons:
            poly.material_index = 0
        # Only deform weights travel with the copy.
        deform = set(self.rig.data.bones.keys())
        for g in list(ob.vertex_groups):
            if g.name not in deform:
                ob.vertex_groups.remove(g)
        ob.parent = self.rig
        ob.matrix_parent_inverse = self.rig.matrix_world.inverted()
        mod = ob.modifiers.new("Armature", "ARMATURE")
        mod.object = self.rig
        return ob


def offset(ob, distance, smooth=0):
    """Push a shell out along its normals."""
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * (distance(v.co) if callable(distance) else distance)
    for _ in range(smooth):
        bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(me)
    bm.free()


SOLID = False  # cloth is single-sided; the game's shader draws both faces


def finish(ob, thickness=0.004, subdiv=1, crease=False):
    """Give cloth a smooth surface (and a turned hem when SOLID)."""
    if thickness and SOLID:
        sol = ob.modifiers.new("hem", "SOLIDIFY")
        sol.thickness = thickness
        sol.offset = -1
        sol.use_rim = True
    if subdiv:
        sub = ob.modifiers.new("smooth", "SUBSURF")
        sub.levels = subdiv
        sub.render_levels = subdiv
    # Put the armature last so the export skins the finished surface.
    arm = ob.modifiers.get("Armature")
    if arm:
        while ob.modifiers[-1] != arm:
            bpy.context.view_layer.objects.active = ob
            with bpy.context.temp_override(object=ob):
                bpy.ops.object.modifier_move_down(modifier=arm.name)
    apply_except_armature(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def apply_except_armature(ob):
    keep = [m for m in ob.modifiers if m.type == "ARMATURE"]
    for m in keep:
        m.show_viewport = False
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    for m in list(ob.modifiers):
        if m.type != "ARMATURE":
            ob.modifiers.remove(m)
    for m in keep:
        m.show_viewport = True
    old = ob.data
    ob.data = me
    if old.users == 0:
        bpy.data.meshes.remove(old)


def transfer_weights(ob, body, smooth=0):
    """Skin a modelled piece from the nearest body surface."""
    for g in list(ob.vertex_groups):
        ob.vertex_groups.remove(g)
    for name in body.rig.data.bones.keys():
        if name in body.mesh.vertex_groups:
            ob.vertex_groups.new(name=name)
    mod = ob.modifiers.new("weights", "DATA_TRANSFER")
    mod.object = body.mesh
    mod.use_vert_data = True
    mod.data_types_verts = {"VGROUP_WEIGHTS"}
    mod.vert_mapping = "POLYINTERP_NEAREST"
    mod.layers_vgroup_select_src = "ALL"
    mod.layers_vgroup_select_dst = "NAME"
    # Move it ahead of the armature and apply it.
    bpy.context.view_layer.objects.active = ob
    with bpy.context.temp_override(object=ob):
        while ob.modifiers[0] != mod:
            bpy.ops.object.modifier_move_up(modifier=mod.name)
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if smooth:
        with bpy.context.temp_override(object=ob, active_object=ob):
            ob.vertex_groups.active_index = 0
            bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
            bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.5, repeat=smooth)
            bpy.ops.object.vertex_group_normalize_all(lock_active=False)
            bpy.ops.object.mode_set(mode="OBJECT")
    if not ob.modifiers.get("Armature"):
        mod = ob.modifiers.new("Armature", "ARMATURE")
        mod.object = body.rig
    ob.parent = body.rig
    ob.matrix_parent_inverse = body.rig.matrix_world.inverted()


def new_mesh_object(name, bm, mat):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material(mat))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


# --------------------------------------------------------------------------
# Garments. Each takes the Body and returns one object named for its slot.

def landmarks(body):
    z = lambda b: body.head(b).z
    return dict(
        neck=z("neck_01"),
        head=z("head"),
        chest=z("spine_03"),
        waist=z("spine_01"),
        pelvis=z("pelvis"),
        knee=z("calf_l"),
        ankle=z("foot_l"),
        wrist=z("hand_l"),
        shoulder=z("upperarm_l"),
        hand_x=abs(body.head("hand_l").x),
        top=max((body.mesh.matrix_world @ v.co).z for v in body.mesh.data.vertices[:13380]),
    )


def bisect(ob, co, no):
    """Cut a shell with a plane and drop what lies on the normal's side,
    leaving a clean hem along the cut."""
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    inv = ob.matrix_world.inverted()
    co_l = inv @ Vector(co)
    no_l = (inv.to_3x3() @ Vector(no)).normalized()
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-5, plane_co=co_l, plane_no=no_l, clear_outer=True)
    bm.to_mesh(me)
    bm.free()


def relax(ob, iterations, keep_volume=True, below=None):
    """Smooth away body detail for loose garments (Laplacian, volume kept),
    optionally only below a height."""
    mod = ob.modifiers.new("relax", "LAPLACIANSMOOTH")
    if below is not None:
        g = ob.vertex_groups.new(name="_relax")
        mw = ob.matrix_world
        g.add([v.index for v in ob.data.vertices if (mw @ v.co).z < below], 1.0, "REPLACE")
        mod.vertex_group = g.name
    mod.iterations = iterations
    mod.lambda_factor = 1.2
    mod.use_volume_preserve = keep_volume
    mod.use_normalized = True
    mod.lambda_border = 0.0
    arm = ob.modifiers.get("Armature")
    if arm:
        arm.show_viewport = False
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    ob.modifiers.remove(mod)
    if arm:
        arm.show_viewport = True
    if below is not None:
        ob.vertex_groups.remove(ob.vertex_groups["_relax"])
    old = ob.data
    ob.data = me
    if old.users == 0:
        bpy.data.meshes.remove(old)


def arm_cut(body, ob, frac):
    """Cut both sleeves at a fraction of the arm: 0 at the shoulder joint,
    1 at the elbow, 2 at the wrist. Only the arm's own faces are cut, so a
    plane through the shoulder does not slice into the trunk."""
    names = {g.index: g.name for g in ob.vertex_groups}
    for s in ("l", "r"):
        if frac <= 1.0:
            a, b = body.head("upperarm_" + s), body.head("lowerarm_" + s)
            t = frac
        else:
            a, b = body.head("lowerarm_" + s), body.head("hand_" + s)
            t = frac - 1.0
        d = (b - a).normalized()
        me = ob.data
        bm = bmesh.new()
        bm.from_mesh(me)
        dl = bm.verts.layers.deform.active
        arm = ("upperarm_" + s, "lowerarm_" + s, "hand_" + s)

        def armw(v):
            return sum(w for k, w in v[dl].items() if names.get(k, "").startswith(arm))
        faces = [f for f in bm.faces if all(armw(v) > 0.25 for v in f.verts)]
        geom = list({v for f in faces for v in f.verts}) + list({e for f in faces for e in f.edges}) + faces
        inv = ob.matrix_world.inverted()
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-5, plane_co=inv @ (a + (b - a) * t),
                               plane_no=(inv.to_3x3() @ d).normalized(), clear_outer=True)
        # Anything left hanging off the arm past the cut goes too.
        plane = inv @ (a + (b - a) * t)
        nl = (inv.to_3x3() @ d).normalized()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if any(armw(v) > 0.1 and (v.co - plane).dot(nl) > 0.002 for v in f.verts)], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(me)
        bm.free()


class Layers:
    """The garments already on a body. Heights are taken along the skin's
    normal: the outermost surface beneath a point is found by casting back
    towards the skin from outside."""
    REACH = 0.1

    def __init__(self, body, others):
        self.skin = body_bvh(body)
        self.trees = []
        for o in others:
            bm = bmesh.new()
            bm.from_mesh(o.data)
            bm.transform(o.matrix_world)
            self.trees.append(bvhtree.BVHTree.FromBMesh(bm))
            bm.free()

    def push(self, c, gap):
        """`c` moved out along the skin normal to `gap` above the layers."""
        if not self.trees:
            return c
        loc, n, i, d = self.skin.find_nearest(c, 0.2)
        if loc is None:
            return c
        n = n.normalized()
        h = (c - loc).dot(n)
        need = -1.0
        for t in self.trees:
            hit = t.ray_cast(loc + n * self.REACH, -n, self.REACH)
            if hit[0] is not None:
                need = max(need, self.REACH - hit[3] + gap)
        return c + n * (need - h) if h < need else c


def smooth_boundary(ob, iterations=6):
    """Even out ragged cut edges: each edge vertex moves towards the middle
    of its neighbours along the edge."""
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    edge = [v for v in bm.verts if v.is_boundary]
    for _ in range(iterations):
        moves = {}
        for v in edge:
            nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
            if len(nb) == 2:
                moves[v] = v.co * 0.5 + (nb[0].co + nb[1].co) * 0.25
        for v, co in moves.items():
            v.co = co
    bm.to_mesh(me)
    bm.free()


def armhole(body, ob, inset, depth):
    """A sleeveless armhole: a vertical cut a little inside each shoulder,
    down to `depth` below the shoulder joint."""
    for s, n in ((1, "l"), (-1, "r")):
        sh = body.head("upperarm_" + n)
        me = ob.data
        bm = bmesh.new()
        bm.from_mesh(me)
        mw = ob.matrix_world
        faces = [f for f in bm.faces if all((mw @ v.co).z > sh.z - depth for v in f.verts)]
        geom = list({v for f in faces for v in f.verts}) + list({e for f in faces for e in f.edges}) + faces
        inv = mw.inverted()
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-5, plane_co=inv @ Vector((sh.x - s * inset, 0, 0)),
                               plane_no=(inv.to_3x3() @ Vector((s, 0, 0))).normalized(), clear_outer=True)
        # The rest of the sleeve, below the cut, goes too.
        dl = bm.verts.layers.deform.active
        names = {g.index: g.name for g in ob.vertex_groups}
        armw = lambda v: sum(w for k, w in v[dl].items() if names.get(k, "").startswith(("upperarm_" + n, "lowerarm_" + n, "hand_" + n)))
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(armw(v) > 0.4 for v in f.verts)], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(me)
        bm.free()


def vneck(body, ob, depth):
    """A V at the front of the neckline: cut along both arms of the V, then
    drop the cloth between them."""
    neck = body.head("neck_01")
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    mw = ob.matrix_world
    inv = mw.inverted()
    apex = Vector((neck.x, neck.y, neck.z - depth))
    front = lambda co: (mw @ co).y < neck.y - 0.02
    for s in (1, -1):
        faces = [f for f in bm.faces if all(front(v.co) for v in f.verts)]
        geom = list({v for f in faces for v in f.verts}) + list({e for f in faces for e in f.edges}) + faces
        no = Vector((-s * 0.75, 0.0, 0.66)).normalized()
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-5, plane_co=inv @ apex, plane_no=(inv.to_3x3() @ no).normalized())

    def inside(f):
        c = mw @ f.calc_center_median()
        return front(f.calc_center_median()) and c.z - apex.z > 1.14 * abs(c.x - apex.x)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if inside(f)], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(me)
    bm.free()


def push_outside(ob, others, gap, body):
    """Keep a garment outside the ones it is worn over."""
    layers = Layers(body, others)
    if not layers.trees:
        return
    mw = ob.matrix_world
    inv = mw.inverted()
    for v in ob.data.vertices:
        v.co = inv @ layers.push(mw @ v.co, gap)


def torso_points(body):
    """Skin points of the trunk and legs (not the arms or hands), for the
    hull a loose garment hangs from."""
    if getattr(body, "_torso", None) is None:
        arm = {i for n, i in body.group_index.items() if n.startswith(("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky"))}
        gi = body.group_index["body"]
        mw = body.mesh.matrix_world
        pts = []
        for v in body.mesh.data.vertices:
            gs = {g.group: g.weight for g in v.groups}
            if gi in gs and sum(w for k, w in gs.items() if k in arm) < 0.05:
                pts.append(mw @ v.co)
        body._torso = pts
    return body._torso


def crotch(body):
    cx = body.head("pelvis").x
    return min(p.z for p in torso_points(body) if abs(p.x - cx) < 0.012 and 0.4 < p.z < body.head("pelvis").z)


def loft_down(ob, body, z_from, z_to, gap, flare=0.0):
    """Replace a shell below `z_from` by cloth hanging straight down to
    `z_to` over the hull of the hips and legs, as a shirt tail or a long
    dress falls, instead of following the crotch and each leg."""
    bisect(ob, (0, 0, z_from), (0, 0, -1))
    cx, cy = body.head("pelvis").x, body.head("pelvis").y
    pts = torso_points(body)
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    mw = ob.matrix_world
    inv = mw.inverted()
    loop = [v for v in bm.verts if v.is_boundary and abs((mw @ v.co).z - z_from) < 0.01]
    if len(loop) < 8:
        bm.free()
        return

    def ang(v):
        w = mw @ v.co
        return math.atan2(w.x - cx, -(w.y - cy))
    loop.sort(key=ang)
    angles = [ang(v) for v in loop]
    rings = max(2, math.ceil((z_from - z_to) / 0.035))

    def support(z, th):
        sel = [p for p in pts if abs(p.z - z) < 0.025]
        sa, ca = math.sin(th), -math.cos(th)
        return max(((p.x - cx) * sa + (p.y - cy) * ca) for p in sel) if sel else 0.0
    prev = loop
    reach = [max(0.0, (mw @ v.co - Vector((cx, cy, 0))).to_2d().length) for v in loop]
    for k in range(1, rings + 1):
        t = k / rings
        z = z_from - (z_from - z_to) * t
        ring = []
        for j, th in enumerate(angles):
            r = support(z, th) + gap
            reach[j] = max(reach[j], r)
            # Ease the first rings out of the shell's own shape.
            rr = reach[j] + flare * t * t * (1.0 if abs(th) > 0.6 else 0.7)
            w = Vector((cx + math.sin(th) * rr, cy - math.cos(th) * rr, z))
            ring.append(bm.verts.new(inv @ w))
        n = len(ring)
        for j in range(n):
            j2 = (j + 1) % n
            try:
                bm.faces.new((prev[j], prev[j2], ring[j2], ring[j]))
            except ValueError:
                pass
        prev = ring
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()


def garment_top(body, name, gap, low, sleeve=2.0, mat="cloth", thickness=0.004, loose=0, flare=0.0, collar=0.0):
    """A top from the tights helper. Above the crotch it follows the body;
    a hem lower than that hangs straight from the hips."""
    split = crotch(body) + 0.075
    ob = body.extract("helper-tights", lambda c: c.z > min(low, split) - 0.1, name, mat)
    bisect(ob, (0, 0, max(low, split) if low < split else low), (0, 0, -1))
    # A neckline at the base of the neck, lower at the front.
    neck = body.head("neck_01")
    bisect(ob, (0, neck.y, neck.z - 0.028 + collar), (0, -0.4, 1))
    if sleeve < 0:
        armhole(body, ob, -sleeve, 0.2)
        vneck(body, ob, 0.16)
    elif sleeve < 1.98:
        arm_cut(body, ob, sleeve)
    smooth_boundary(ob)
    if loose:
        relax(ob, loose)
    offset(ob, gap)
    shrink_outside(ob, body, gap * 0.85)
    if low < split:
        loft_down(ob, body, split - 0.005, low, gap * 1.4, flare)
        # Blend the join between the fitted top and the hanging cloth.
        relax(ob, 6, below=split + 0.08)
        shrink_outside(ob, body, gap * 0.85)
        ob = finish(ob, thickness)
        transfer_weights(ob, body, smooth=4)
        soften_skirt(ob, body)
        return ob
    return finish(ob, thickness)


def garment_legs(body, name, gap, mat="cloth"):
    L = landmarks(body)
    ob = body.extract("helper-tights", lambda c: L["ankle"] - 0.02 < c.z < L["waist"] + 0.1, name, mat)
    bisect(ob, (0, 0, L["waist"] + 0.03), (0, 0, 1))
    bisect(ob, (0, 0, L["ankle"] + 0.05), (0, 0, -1))
    knee = L["knee"]
    # A little looser below the knee so trousers hang rather than cling.
    relax(ob, 3)
    offset(ob, lambda c: gap + 0.01 * max(0.0, min(1.0, (knee - c.z) / 0.3)))
    shrink_outside(ob, body, gap * 0.85)
    # A level hem, falling onto the shoe.
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    for v in bm.verts:
        if v.is_boundary and v.co.z < L["knee"]:
            v.co.z = min(v.co.z, L["ankle"] + 0.04)
    bm.to_mesh(ob.data)
    bm.free()
    return finish(ob, 0.004)


def garment_feet(body, name, boots=False):
    L = landmarks(body)
    cut = L["ankle"] + (0.11 if boots else 0.045)
    ob = body.extract("helper-tights", lambda c: c.z < cut + 0.05, name, "leather")
    bisect(ob, (0, 0, cut), (0, 0, 1))
    relax(ob, 2)
    offset(ob, 0.007)
    shrink_outside(ob, body, 0.006)
    for v in ob.data.vertices:
        if v.co.z < 0.02:
            v.co.z = -0.006
    ob = finish(ob, 0.006)
    shrink_outside(ob, body, 0.004)
    return ob


def garment_long(body, name, gap, mat="cloth", flare=0.08, hem=None):
    """A long coat or dress hanging from the shoulders to the ankle."""
    L = landmarks(body)
    hem = L["ankle"] + 0.03 if hem is None else hem
    return garment_top(body, name, gap, hem, 2.0, mat, loose=3, flare=flare)


def soften_skirt(ob, body):
    """Share the hem's weights between both legs and the pelvis, so a long
    garment swings with the stride instead of splitting between the legs."""
    groups = {g.name: g for g in ob.vertex_groups}
    L = landmarks(body)
    for v in ob.data.vertices:
        z = v.co.z
        t = max(0.0, min(1.0, (L["pelvis"] - z) / max(0.1, L["pelvis"] - L["ankle"])))
        w = {groups[ob.vertex_groups[g.group].name].name: g.weight for g in v.groups}
        legs = {k: val for k, val in w.items() if k.startswith(("thigh_", "calf_", "foot_", "ball_"))}
        total_leg = sum(legs.values())
        if total_leg <= 0:
            continue
        # Halfway down, half the leg weight moves to the pelvis; the rest is
        # split evenly between left and right.
        to_pelvis = total_leg * (0.25 + 0.35 * t)
        rest = total_leg - to_pelvis
        for k in legs:
            groups[k].remove([v.index])
        side = {"thigh": 0.0, "calf": 0.0}
        for k, val in legs.items():
            part = k.split("_")[0]
            if part in side:
                side[part] += val
        s = sum(side.values()) or 1.0
        for part, val in side.items():
            share = rest * val / s
            if share > 0:
                groups[part + "_l"].add([v.index], share / 2, "ADD")
                groups[part + "_r"].add([v.index], share / 2, "ADD")
        groups["pelvis"].add([v.index], to_pelvis, "ADD")


def join(target, others):
    for o in others:
        o.data.materials.clear() if False else None
    with bpy.context.temp_override(active_object=target, selected_editable_objects=[target] + others,
                                   object=target, selected_objects=[target] + others):
        bpy.ops.object.join()
    return target


def head_frame(body):
    neck = body.head("head")
    top = body.tail("head")
    verts = [body.mesh.matrix_world @ v.co for v in body.mesh.data.vertices[:13380]]
    headv = [c for c in verts if c.z > neck.z - 0.04]
    cx = sum(c.x for c in headv) / len(headv)
    cy = sum(c.y for c in headv) / len(headv)
    zmax = max(c.z for c in headv)
    xs = [c.x for c in headv]
    ys = [c.y for c in headv]
    eye_l, eye_r = body.joint("l-eye"), body.joint("r-eye")
    eye = (eye_l + eye_r) / 2
    mouth = body.joint("mouth")
    chin = body.joint("jaw").z - 0.008
    return dict(neck=neck, top=top, centre=Vector((cx, cy, (neck.z + zmax) / 2)), zmax=zmax,
                width=max(xs) - min(xs), front=min(ys), back=max(ys), verts=verts,
                eye=eye, eye_sep=(eye_l - eye_r).length, mouth=mouth, chin=chin,
                brow=eye.z + 0.028, hairline=eye.z + 0.072)


def body_bvh(body):
    """The skin alone (no helpers), as it stands in the rest pose."""
    if getattr(body, "_bvh", None) is None:
        bm = bmesh.new()
        bm.from_mesh(body.mesh.data)
        dl = bm.verts.layers.deform.active
        gi = body.group_index["body"]
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if gi not in v[dl]], context="VERTS")
        bm.transform(body.mesh.matrix_world)
        body._bvh = bvhtree.BVHTree.FromBMesh(bm)
        bm.free()
    return body._bvh


def shrink_outside(ob, body, gap):
    """Push any vertex inside the body back out to `gap` from the skin."""
    tree = body_bvh(body)
    mw = ob.matrix_world
    inv = mw.inverted()
    for v in ob.data.vertices:
        c = mw @ v.co
        loc, n, i, d = tree.find_nearest(c)
        if loc is None:
            continue
        side = (c - loc).dot(n)
        if side < gap:
            v.co = inv @ (loc + n * gap)


def hood(body, name, gap=0.01, mat="cloth", over=()):
    """A hijab wrapped close round the head and pinned under the chin,
    falling over the shoulders and upper chest. Rows run from the crown to
    the hem: the upper rows are wrapped onto the skull, the lower rows run
    straight from there to the hem and rest on whatever skin is beneath."""
    H = head_frame(body)
    c = H["centre"]
    L = landmarks(body)
    tree = body_bvh(body)
    chin = H["chin"] - 0.012
    face_top = H["hairline"] - 0.004
    face_mid = (chin + face_top) / 2
    face_h = (face_top - chin) / 2
    face_w = H["eye_sep"] * 0.5 + 0.036
    shoulder_w = abs(body.head("upperarm_l").x) + 0.045
    neck_y = body.head("neck_01").y
    dome_rows, cape_rows, segs = 26, 16, 64
    bm = bmesh.new()
    grid = []
    for i in range(dome_rows + 1):
        t = i / dome_rows
        el = math.pi / 2 - t * math.radians(128)
        row = []
        for j in range(segs):
            a = j / segs * math.tau
            sa, ca = math.sin(a), math.cos(a)
            d = Vector((sa * math.cos(el), -ca * math.cos(el), math.sin(el))).normalized()
            hit = tree.ray_cast(c + d * 0.4, -d, 0.45)
            if hit[0] is not None:
                p = hit[0] + hit[1].normalized() * gap
            else:
                p = c + d * 0.1
            # Volume over gathered hair at the back of the crown.
            back = max(0.0, ca) * max(0.0, math.sin(el + 0.5))
            p += Vector((0, 0.8, 0.25)).normalized() * 0.022 * back
            row.append(p)
        grid.append(row)
    last = grid[-1]
    for i in range(1, cape_rows + 1):
        u = i / cape_rows
        row = []
        for j in range(segs):
            a = j / segs * math.tau
            sa, ca = math.sin(a), math.cos(a)
            hem_z = L["shoulder"] - 0.05 - 0.12 * abs(ca) ** 1.3
            hem = Vector((c.x + sa * shoulder_w, neck_y - ca * (0.13 if ca > 0 else 0.15) + 0.01, hem_z))
            # Ease out of the head shape into a cone to the hem.
            k = u * u * (3 - 2 * u)
            p = last[j].lerp(hem, k)
            # Lower down the cloth rests on the shoulders and chest.
            loc, n, _, dist = tree.find_nearest(p)
            if loc is not None and dist < 0.06:
                rest = loc + n.normalized() * (gap + 0.006)
                p = p.lerp(rest, 0.6 * min(1.0, u * 1.4) * (1 - dist / 0.06))
            row.append(p)
        grid.append(row)
    facing = bm.verts.layers.float.new("facing")
    rowl = bm.verts.layers.float.new("row")
    coll = bm.verts.layers.int.new("col")
    verts = [[bm.verts.new(p) for p in row] for row in grid]
    for i, row in enumerate(verts):
        for j, v in enumerate(row):
            v[facing] = math.cos(j / segs * math.tau)
            v[rowl] = i / (len(verts) - 1)
            v[coll] = j
    for i in range(len(verts) - 1):
        for j in range(segs):
            bm.faces.new((verts[i][j], verts[i][(j + 1) % segs], verts[i + 1][(j + 1) % segs], verts[i + 1][j]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)

    def ell(v):
        return ((v.co.x - c.x) / face_w) ** 2 + ((v.co.z - face_mid) / face_h) ** 2

    def front(v):
        return v[facing] > 0.3
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if any(front(v) and ell(v) < 1.0 for v in f.verts)], context="FACES")
    # Pull the opening's edge onto a clean oval round the face.
    for v in bm.verts:
        if v.is_boundary and front(v) and ell(v) < 2.2:
            k = 1.0 / math.sqrt(max(1e-6, ell(v)))
            v.co.x = c.x + (v.co.x - c.x) * k
            v.co.z = face_mid + (v.co.z - face_mid) * k
            hit = tree.ray_cast(Vector((v.co.x, c.y - 0.3, v.co.z)), Vector((0, 1, 0)), 0.5)
            if hit[0] is not None:
                v.co.y = hit[0].y - gap
    for _ in range(7):
        bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if not v.is_boundary], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    # Drape the cape over whatever is worn beneath: push out, smooth, repeat.
    layers = Layers(body, over)
    cape = [v for v in bm.verts if v.co.z < L["neck"]]
    axis = body.head("neck_01")
    columns = {}
    for v in cape:
        columns.setdefault(v[coll], []).append(v)
    for c_ in columns.values():
        c_.sort(key=lambda v: v[rowl])

    def hang():
        # Cloth falls from the bust and shoulders; it does not tuck back in
        # beneath them, so going down a column it never comes closer to the
        # body's axis.
        for c_ in columns.values():
            reach = 0.0
            for v in c_:
                if v.co.z > L["shoulder"]:
                    continue
                d = Vector((v.co.x - axis.x, v.co.y - axis.y, 0))
                r = d.length
                if r < reach and r > 1e-6:
                    v.co += d.normalized() * (reach - r)
                reach = max(reach, d.length)
    for _ in range(6):
        for v in cape:
            v.co = layers.push(v.co, gap + 0.004)
        hang()
        bmesh.ops.smooth_vert(bm, verts=[v for v in cape if not v.is_boundary], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    hang()
    for v in cape:
        v.co = layers.push(v.co, gap + 0.004)
    ob = new_mesh_object(name, bm, mat)
    shrink_outside(ob, body, gap)
    ob = finish(ob, 0.003, 1)
    shrink_outside(ob, body, gap * 0.8)
    transfer_weights(ob, body, smooth=4)
    return ob


def cap(body, name):
    """A six-panel cap: a crown fitted over the skull (ray-cast onto it, a
    little off the hair) down to a band above the brow and ears, with a
    curved peak at the front. It rides on the head bone alone."""
    H = head_frame(body)
    c = H["centre"]
    tree = body_bvh(body)
    eye = H["eye"].z
    segs, rows = 48, 12
    cx = c.x
    cy = (H["front"] + H["back"]) / 2
    edge = [(0.0, H["brow"] + 0.016), (0.9, eye + 0.04), (1.6, eye + 0.05), (2.3, eye + 0.03), (math.pi, eye + 0.0)]
    grid = []
    for j in range(segs):
        a = j / segs * math.tau
        az = abs(math.atan2(math.sin(a), -math.cos(a) * -1)) if False else abs(((a + math.pi) % math.tau) - math.pi)
        z_edge = lerp_table(edge, az)
        line = []
        for k in range(61):
            el = math.radians(90 - k * 2)
            d = Vector((math.sin(a) * math.cos(el), -math.cos(a) * math.cos(el), math.sin(el)))
            hit = tree.ray_cast(c + d * 0.4, -d, 0.45)
            p = (hit[0] + hit[1].normalized() * 0.011) if hit[0] is not None else c + d * 0.1
            if line and p.z < z_edge:
                q = line[-1]
                t = (q.z - z_edge) / max(1e-6, q.z - p.z)
                line.append(q.lerp(p, t))
                break
            line.append(p)
        # Resample from the crown to the edge by length.
        lens = [0.0]
        for q0, q1 in zip(line, line[1:]):
            lens.append(lens[-1] + (q1 - q0).length)
        col = []
        for r in range(rows + 1):
            target = lens[-1] * r / rows
            i = max(0, min(len(line) - 2, next((i for i in range(len(lens) - 1) if lens[i + 1] >= target), len(lens) - 2)))
            t = (target - lens[i]) / max(1e-6, lens[i + 1] - lens[i])
            col.append(line[i].lerp(line[i + 1], t))
        grid.append(col)
    bm = bmesh.new()
    top = bm.verts.new(sum((g[0] for g in grid), Vector()) / segs)
    verts = [[bm.verts.new(p) for p in col[1:]] for col in grid]
    for j in range(segs):
        j2 = (j + 1) % segs
        bm.faces.new((top, verts[j][0], verts[j2][0]))
        for r in range(rows - 1):
            bm.faces.new((verts[j][r], verts[j][r + 1], verts[j2][r + 1], verts[j2][r]))
    # The peak: out from the front of the band, curving down at its sides.
    front = [j for j in range(segs) if math.cos(j / segs * math.tau) > 0.35]
    front.sort(key=lambda j: ((j / segs * math.tau + math.pi) % math.tau))
    rim = []
    for j in front:
        a = j / segs * math.tau
        base = verts[j][-1].co
        out = Vector((base.x - cx, base.y - cy, 0)).normalized()
        reach = 0.07 * (math.cos(a) - 0.35) / 0.65 + 0.01
        rim.append((verts[j][-1], bm.verts.new(base + out * reach + Vector((0, 0, -0.014 - 0.01 * (1 - math.cos(a)))))))
    for (i0, o0), (i1, o1) in zip(rim, rim[1:]):
        bm.faces.new((i0, i1, o1, o0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_mesh_object(name, bm, "cloth")
    ob = finish(ob, 0.0, 1)
    ob.vertex_groups.new(name="head").add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    ob.parent = body.rig
    ob.matrix_parent_inverse = body.rig.matrix_world.inverted()
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = body.rig
    return ob


def tube(points, radius, name, mat, closed=False, segs=8):
    """A round cord along a polyline (straps, the agal)."""
    bm = bmesh.new()
    rings = []
    n = len(points)
    for i, p in enumerate(points):
        a = points[(i - 1) % n] if (closed or i > 0) else p
        b = points[(i + 1) % n] if (closed or i < n - 1) else p
        t = (Vector(b) - Vector(a)).normalized()
        u = t.orthogonal().normalized()
        w = t.cross(u)
        rings.append([bm.verts.new(Vector(p) + (u * math.cos(k / segs * math.tau) + w * math.sin(k / segs * math.tau)) * radius) for k in range(segs)])
    for i in range(n if closed else n - 1):
        r0, r1 = rings[i], rings[(i + 1) % n]
        # Pair each vertex with the nearest in the next ring to avoid twists.
        off = min(range(segs), key=lambda o: (r0[0].co - r1[o].co).length)
        for k in range(segs):
            bm.faces.new((r0[k], r0[(k + 1) % segs], r1[(k + 1 + off) % segs], r1[(k + off) % segs]))
    if not closed:
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_mesh_object(name, bm, mat)


def agal(body, name, over):
    """The black double cord that holds a kufiya on the head."""
    H = head_frame(body)
    c = H["centre"]
    tree = body_bvh(body)
    layers = Layers(body, over)
    rings = []
    for lift in (0.0, 0.011):
        pts = []
        for j in range(48):
            a = j / 48 * math.tau
            # Tilted: higher at the front over the brow, lower at the back.
            z = H["hairline"] + 0.012 + lift - 0.025 * (1 - math.cos(a)) / 2
            d = Vector((math.sin(a), -math.cos(a), 0))
            hit = tree.ray_cast(Vector((c.x, c.y, z)) + d * 0.3, -d, 0.3)
            p = hit[0] if hit[0] is not None else Vector((c.x, c.y, z)) + d * 0.09
            pts.append(layers.push(p, 0.007))
        rings.append(tube(pts, 0.0055, name + str(len(rings)), "agal", closed=True, segs=8))
    join(rings[0], rings[1:])
    ob = rings[0]
    ob.name = name
    ob = finish(ob, 0.0, 1)
    transfer_weights(ob, body)
    for g in list(ob.vertex_groups):
        if g.name != "head":
            ob.vertex_groups.remove(g)
    ob.vertex_groups["head"].add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    return ob


def backpack(body, name, over):
    """A small daypack on the upper back with two shoulder straps."""
    L = landmarks(body)
    layers = Layers(body, over)
    tree = body_bvh(body)
    spine = body.head("spine_03")
    w, h, d = 0.15, 0.2, 0.065
    zc = L["chest"] - 0.02
    # Where the back is at the pack's centre.
    hit = tree.ray_cast(Vector((0, spine.y + 0.4, zc)), Vector((0, -1, 0)), 0.5)
    back_y = layers.push(hit[0], 0.004).y if hit[0] is not None else spine.y + 0.12
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(w * 2, d * 2, h * 2), verts=bm.verts)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.035, segments=4, affect="EDGES", profile=0.6)
    for v in bm.verts:
        # Rounder at the back, slimmer at the top, flat against the wearer.
        v.co.y = max(v.co.y, -d * 0.82) + d
        v.co.x *= 1.0 - 0.12 * max(0.0, v.co.z / h)
        v.co.y *= 1.0 - 0.25 * max(0.0, v.co.z / h)
    bmesh.ops.translate(bm, verts=bm.verts, vec=(0, back_y - 0.002, zc))
    ob = new_mesh_object(name, bm, "pack")
    ob = finish(ob, 0.0, 1)
    parts = [ob]
    for side in (1, -1):
        clav = body.head("upperarm_l" if side > 0 else "upperarm_r")
        x0 = side * w * 0.55
        raw = [Vector((x0, back_y + 0.01, zc + h * 0.85)),
               Vector((side * 0.075, back_y - 0.03, L["shoulder"] + 0.06)),
               Vector((side * (abs(clav.x) - 0.06), spine.y, L["shoulder"] + 0.075)),
               Vector((side * (abs(clav.x) - 0.05), spine.y - 0.12, L["shoulder"])),
               Vector((side * (abs(clav.x) - 0.035), spine.y - 0.14, L["chest"])),
               Vector((side * (abs(clav.x) - 0.02), spine.y - 0.08, L["chest"] - 0.11)),
               Vector((side * (abs(clav.x) - 0.03), spine.y, L["chest"] - 0.14)),
               Vector((side * w * 0.8, back_y + 0.01, zc - h * 0.8))]
        pts = []
        for p in raw:
            loc, n, i, dist = tree.find_nearest(p, 0.3)
            q = loc + n.normalized() * 0.01 if loc is not None else p
            if p.y < back_y - 0.005:
                q = layers.push(q, 0.006)
            else:
                q = p
            pts.append(q)
        # Resample the strap along a smooth curve.
        fine = []
        for i in range(len(pts) - 1):
            p0, p1 = pts[max(0, i - 1)], pts[i]
            p2, p3 = pts[i + 1], pts[min(len(pts) - 1, i + 2)]
            for k in range(6):
                t = k / 6
                fine.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
        fine.append(pts[-1])
        strap = tube(fine, 0.012, name + "_strap", "pack_strap", segs=6)
        # Flatten the cord into webbing lying on the clothes.
        for v in strap.data.vertices:
            loc, n, i, dist = tree.find_nearest(v.co, 0.2)
            if loc is not None:
                n = n.normalized()
                h_ = (v.co - loc).dot(n)
                v.co = v.co - n * h_ * 0.8
        push_outside(strap, over, 0.003, body)
        parts.append(strap)
    join(ob, parts[1:])
    ob.name = name
    transfer_weights(ob, body, smooth=2)
    return ob


def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def lerp_table(table, x):
    if x <= table[0][0]:
        return table[0][1]
    for (x0, y0), (x1, y1) in zip(table, table[1:]):
        if x <= x1:
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    return table[-1][1]


def hair_fields(body):
    """Smooth hair and beard density on the head, as functions of position.
    Lines are laid out by the angle round the skull (0 straight ahead, pi at
    the back) so they follow the face whatever the mesh resolution; the
    game's hair shader turns density into strands with an alpha cut, so the
    edges thin out like real hair instead of ending on a mesh edge."""
    H = head_frame(body)
    cx = H["centre"].x
    cy = (H["front"] + H["back"]) / 2
    eye, hairline, chin = H["eye"].z, H["hairline"], H["chin"]
    nape = H["neck"].z - 0.03
    # The joint helpers put the lips about two fifths of the way from the
    # chin up to the eyes.
    lips = chin + 0.4 * (eye - chin)
    scalp_line = [(0.0, hairline), (0.45, hairline + 0.004), (0.75, hairline - 0.006),
                  (1.15, eye + 0.03), (1.38, eye - 0.022), (1.52, eye - 0.022),
                  (1.66, eye + 0.032), (1.95, eye + 0.03), (2.2, nape + 0.022), (math.pi, nape)]
    beard_top = [(0.0, lips + 0.019), (0.22, lips + 0.014), (0.42, lips + 0.004),
                 (0.7, lips + 0.028), (1.1, eye - 0.036), (1.45, eye - 0.02)]
    beard_low = [(0.0, chin - 0.032), (0.8, chin - 0.02), (1.4, lips - 0.015)]

    def angle(p):
        return abs(math.atan2(p.x - cx, -(p.y - cy)))

    def scalp(p, pad=0.0):
        zb = lerp_table(scalp_line, angle(p))
        return smoothstep(zb - 0.006 - pad, zb + 0.008, p.z)

    def beard(p, pad=0.0):
        a = angle(p)
        if a > 1.62 + pad * 10:
            return 0.0
        top, low = lerp_table(beard_top, a), lerp_table(beard_low, a)
        d = smoothstep(low - 0.004 - pad, low + 0.006, p.z) * smoothstep(top + 0.006 + pad, top - 0.004, p.z)
        d *= smoothstep(1.62 + pad * 10, 1.48, a)
        lip = ((p.x - cx) / 0.027) ** 2 + ((p.z - lips) / 0.0085) ** 2
        return d * smoothstep(0.75, 1.15, lip + pad * 40)
    return scalp, beard


def shell(body, name, field, length, mat="hair"):
    """A hair shell over the skin where `field` is above zero. Its density
    goes to a vertex colour and also sets the shell's height, so hair is
    thick in the middle and thins to nothing at the hairline."""
    ob = body.extract("body", lambda p: field(p, 0.012) > 0.0, name, mat)
    ob = finish(ob, 0.0, 1)
    me = ob.data
    mw = ob.matrix_world
    dens = [field(mw @ v.co) for v in me.vertices]
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    bm.verts.ensure_lookup_table()
    for v in bm.verts:
        v.co += v.normal * (0.0012 + length * dens[v.index])
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if max(dens[v.index] for v in f.verts) < 0.03], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    layer = bm.verts.layers.float_color.new("density")
    for v in bm.verts:
        d = field(mw @ v.co)
        v[layer] = (d, d, d, 1.0)
    bm.to_mesh(me)
    bm.free()
    return ob


def scalp_hair(body, name, length=0.008, beard=False):
    """Short hair cropped close to the head, or a trimmed beard."""
    scalp, chin = hair_fields(body)
    return shell(body, name, chin if beard else scalp, length)


def long_hair(body, name):
    ob = body.extract("helper-hair", None, name, "hair")
    offset(ob, -0.004)
    ob = finish(ob, 0.003, 1)
    cap_part = scalp_hair(body, name + "_cap", 0.005)
    join(ob, [cap_part])
    return ob


def eyes(body):
    """Replace MakeHuman's low helper eyes with eyeballs for the eye shader."""
    parts = []
    for side in ("l", "r"):
        helper = body.extract(f"helper-{side}-eye", None, "eye_" + side, "eye")
        vs = [helper.matrix_world @ v.co for v in helper.data.vertices]
        centre = sum(vs, Vector()) / len(vs)
        radius = max((v - centre).length for v in vs)
        bpy.data.objects.remove(helper)
        bm = bmesh.new()
        bm.loops.layers.uv.new("UVMap")
        bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=16, radius=radius * 0.98, calc_uvs=True)
        # Turn so the UV seam is at the back and the pole looks forward.
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "X"))
        bmesh.ops.translate(bm, verts=bm.verts, vec=centre)
        ob = new_mesh_object("eye_" + side, bm, "eye")
        ob.vertex_groups.new(name="head").add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
        ob.parent = body.rig
        mod = ob.modifiers.new("Armature", "ARMATURE")
        mod.object = body.rig
        for p in ob.data.polygons:
            p.use_smooth = True
        parts.append(ob)
    join(parts[0], parts[1:])
    parts[0].name = "eyes"
    return parts[0]


def mouth(body):
    teeth = body.extract("helper-upper-teeth", None, "teeth", "teeth")
    lower = body.extract("helper-lower-teeth", None, "teeth_low", "teeth")
    tongue = body.extract("helper-tongue", None, "tongue", "teeth")
    lashes = [body.extract(f"helper-{s}-eyelashes-{k}", None, f"lash{s}{k}", "lashes") for s in "lr" for k in (1, 2)]
    join(teeth, [lower, tongue])
    join(lashes[0], lashes[1:])
    lashes[0].name = "lashes"
    return [teeth, lashes[0]]


def strip_helpers(body):
    """Keep only the skin; the helpers became garments, eyes and teeth."""
    me = body.mesh.data
    bm = bmesh.new()
    bm.from_mesh(me)
    dl = bm.verts.layers.deform.active
    gi = body.group_index["body"]
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if gi not in v[dl]], context="VERTS")
    bm.to_mesh(me)
    bm.free()
    deform = set(body.rig.data.bones.keys())
    for g in list(body.mesh.vertex_groups):
        if g.name not in deform:
            body.mesh.vertex_groups.remove(g)
    me.materials.clear()
    me.materials.append(material("skin"))
    for p in me.polygons:
        p.material_index = 0
        p.use_smooth = True


def coverage(body, garments):
    """Mark the skin under each kind of garment in a vertex colour, so the
    game's body shader can drop what the clothes hide: red under tops,
    green under trousers and long dresses, blue under the hijab or hair,
    alpha under shoes."""
    me = body.mesh.data
    attr = me.color_attributes.get("cover") or me.color_attributes.new("cover", "BYTE_COLOR", "POINT")
    channels = {"top": 0, "legs": 1, "head": 2, "feet": 3}
    values = [[0.0, 0.0, 0.0, 0.0] for _ in me.vertices]
    dg = bpy.context.evaluated_depsgraph_get()
    mw = body.mesh.matrix_world
    neighbours = [[] for _ in me.vertices]
    for e in me.edges:
        a, b = e.vertices
        neighbours[a].append(b)
        neighbours[b].append(a)
    for kind, obs in garments.items():
        ch = channels[kind]
        if not obs:
            continue
        hits = [0] * len(me.vertices)
        for ob in obs:
            tree = bvhtree.BVHTree.FromObject(ob, dg)
            inv = ob.matrix_world.inverted()
            for i, v in enumerate(me.vertices):
                p = inv @ (mw @ v.co)
                n = (inv.to_3x3() @ (mw.to_3x3() @ v.normal)).normalized()
                # Covered if the cloth lies just outside the skin, or the
                # skin has pushed a few millimetres through it.
                if tree.ray_cast(p + n * 0.001, n, 0.06)[0] is not None or tree.ray_cast(p, -n, 0.012)[0] is not None:
                    hits[i] += 1
        # Hidden only where every garment of the kind covers the skin, so
        # any one of them can be worn alone without leaving a hole.
        covered = [hits[i] == len(obs) for i in range(len(me.vertices))]
        # Fill pinholes where a ray slipped through: a vertex most of whose
        # neighbours are covered is covered too.
        for _ in range(2):
            nxt = list(covered)
            for i, nb in enumerate(neighbours):
                if not covered[i] and nb and sum(covered[k] for k in nb) >= 0.7 * len(nb):
                    nxt[i] = True
            covered = nxt
        for i in range(len(me.vertices)):
            values[i][ch] = 1.0 if covered[i] else 0.0
    for i, val in enumerate(values):
        attr.data[i].color = val


def build_body(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if MPFB not in bpy.context.preferences.addons:
        bpy.ops.preferences.addon_enable(module=MPFB)
    body = Body(name, BODIES[name])
    L = landmarks(body)
    wear = WARDROBE[name]
    made = {}
    covers = {"top": [], "legs": [], "head": [], "feet": []}

    def keep(slot, ob, kinds):
        ob.name = slot
        made[slot] = ob
        for k in kinds:
            covers[k].append(ob)
    # Inner layers first; each outer layer is kept outside those beneath.
    if "trousers" in wear:
        # Only trousers hide the legs; long dresses hang clear of them.
        keep("trousers", garment_legs(body, "trousers", 0.006), ["legs"])
    if "shoes" in wear:
        keep("shoes", garment_feet(body, "shoes"), ["feet"])
    if "boots" in wear:
        keep("boots", garment_feet(body, "boots", True), ["feet"])
    under = [made[k] for k in ("trousers",) if k in made]
    tops = []
    for slot, args, kw in (
        ("shirt", (0.005, L["pelvis"] - 0.05), dict(loose=1)),
        ("sweater", (0.01, L["pelvis"] - 0.08, 1.94), dict(loose=2)),
        ("jacket", (0.017, L["pelvis"] - 0.12, 1.95), dict(thickness=0.006, loose=3, collar=0.012)),
        ("vest", (0.024, L["pelvis"] - 0.04, -0.035), dict(mat="navy", thickness=0.008, loose=3)),
    ):
        if slot in wear:
            ob = garment_top(body, slot, *args, **kw)
            push_outside(ob, under + tops, 0.004, body)
            keep(slot, ob, ["top"] if slot != "vest" else [])
            tops.append(ob)
    for slot, gap, flare in (("jilbab", 0.014, 0.06), ("thobe", 0.01, 0.1), ("jalabiya", 0.012, 0.07)):
        if slot in wear:
            ob = garment_long(body, slot, gap, flare=flare)
            push_outside(ob, under, 0.004, body)
            keep(slot, ob, ["top"])
            tops.append(ob)
    garments = under + tops
    if "pack" in wear:
        keep("pack", backpack(body, "pack", tops), [])
    if "hijab" in wear:
        # The hijab drapes over what it is worn with: the long coat or thobe
        # (or, for the nonbinary body, any top); the crew's version sits
        # close over the uniform shirt and vest.
        long = [t for t in tops if t.name in ("jilbab", "thobe", "jalabiya")]
        over = tops if name == "nonbinary" else (long or tops)
        ob = hood(body, "hijab", over=over)
        if any(t.name == "vest" for t in tops):
            crew = hood(body, "hijab_crew", over=[t for t in tops if t.name in ("shirt", "vest")])
            keep("hijab_crew", crew, ["head"])
        keep("hijab", ob, ["head"])
    if "kufiya" in wear:
        keep("kufiya", hood(body, "kufiya", 0.01, over=tops), ["head"])
        keep("agal", agal(body, "agal", [made["kufiya"]]), [])
    if "cap" in wear:
        keep("cap", cap(body, "cap"), [])
    if "hair_short" in wear:
        keep("hair_short", scalp_hair(body, "hair_short", 0.007), [])
    if "hair_long" in wear:
        keep("hair_long", long_hair(body, "hair_long"), [])
    if "beard" in wear:
        keep("beard", scalp_hair(body, "beard", 0.004, beard=True), [])
    made["eyes"] = eyes(body)
    for ob in mouth(body):
        made[ob.name] = ob
    strip_helpers(body)
    body.add_expressions()
    coverage(body, covers)
    body.mesh.name = "body"
    return body, made


# --------------------------------------------------------------------------
# Export

def set_color(ob, name, values, domain="POINT"):
    me = ob.data
    attr = me.color_attributes.get(name) or me.color_attributes.new(name, "BYTE_COLOR", domain)
    for i, val in enumerate(values):
        attr.data[i].color = val
    me.color_attributes.active_color = attr
    me.color_attributes.render_color_index = list(me.color_attributes).index(attr)


def surface_maps(body, ob, slot):
    """UVs in metres round the body (and round each arm) for the fabric
    weave, and a mask: red where a dress is embroidered or a vest has its
    reflective band, green along hems and the kufiya's border."""
    me = ob.data
    mw = ob.matrix_world
    L = landmarks(body)
    pel = body.head("pelvis")
    names = {g.index: g.name for g in ob.vertex_groups}
    axes = {s: (body.head("upperarm_" + s), body.head("hand_" + s)) for s in "lr"}
    zs = [(mw @ v.co).z for v in me.vertices]
    hem, top = min(zs), max(zs)
    uvs, masks = [], []
    for v in me.vertices:
        c = mw @ v.co
        w = {}
        for g in v.groups:
            n = names.get(g.group, "")
            w[n] = w.get(n, 0.0) + g.weight
        arm = {s: sum(val for k, val in w.items() if k.startswith(("upperarm_" + s, "lowerarm_" + s, "hand_" + s))) for s in "lr"}
        side = max(arm, key=arm.get)
        red = green = 0.0
        ang = math.atan2(c.x - pel.x, -(c.y - pel.y))
        if arm[side] > 0.5 and slot not in ("hijab", "hijab_crew", "kufiya"):
            a, b = axes[side]
            d = b - a
            length = d.length
            d.normalize()
            along = (c - a).dot(d)
            r = (c - a) - d * along
            ref = (Vector((0, 0, 1)) - d * d.z).normalized()
            u = math.atan2(r.dot(d.cross(ref)), r.dot(ref)) * 0.05
            uvs.append((u + (2.0 if side == "l" else 3.0), along))
            cuff = smoothstep(0.84, 0.9, along / length)
            if slot == "thobe":
                red = cuff
            green = cuff
        else:
            uvs.append((ang * 0.16, c.z))
            if slot == "thobe":
                chest = abs(ang) < 0.5 and L["chest"] - 0.06 < c.z < L["neck"] - 0.035
                sides = abs(abs(ang) - math.pi / 2) < 0.12 and c.z < L["pelvis"] - 0.05
                band = c.z < hem + 0.16
                red = 1.0 if (chest or sides or band) else 0.0
            if slot == "vest":
                red = 1.0 if abs(c.z - (L["chest"] - 0.09)) < 0.017 else 0.0
            if slot in ("jilbab", "thobe", "jalabiya", "shirt", "sweater", "jacket", "vest", "trousers"):
                green = smoothstep(hem + 0.04, hem, c.z)
        masks.append([red, green, 0.0, 1.0])
    uv = me.uv_layers.get("UVMap") or (me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name="UVMap"))
    span = math.pi * 0.16
    for poly in me.polygons:
        us = [uvs[me.loops[i].vertex_index][0] for i in poly.loop_indices]
        wrap = max(us) - min(us) > span and max(us) < 1.0
        for i in poly.loop_indices:
            u, v_ = uvs[me.loops[i].vertex_index]
            if wrap and u < 0:
                u += 2 * span
            uv.data[i].uv = (u, v_)
    if slot in ("hijab", "hijab_crew", "kufiya") and "row" in me.attributes:
        rows = me.attributes["row"].data
        for i, m in enumerate(masks):
            m[1] = smoothstep(0.8, 0.95, rows[i].value)
    return masks


# Worn over any outfit, so they shade whatever lies beneath them.
OVER = ("hijab", "hijab_crew", "kufiya", "agal", "hair_short", "hair_long", "beard", "pack", "vest")


def vertex_ao(made, samples=14, reach=0.12):
    """Ambient occlusion per vertex. Each garment is shaded by the body, its
    own folds and what is worn over every outfit (head cloths, hair, the
    pack and vest); other garments are alternatives that are never worn
    together with it, so they cast nothing on it."""
    golden = math.pi * (3 - math.sqrt(5))
    dirs = []
    for k in range(samples):
        z = 1 - (k + 0.5) / samples
        r = math.sqrt(1 - z * z)
        dirs.append(Vector((math.cos(golden * k) * r, math.sin(golden * k) * r, z)))
    out = {}
    for slot, o in made.items():
        occluders = {id(x): x for x in [made["body"], o] + [made[k] for k in OVER if k in made and k != slot]}
        verts, polys = [], []
        for x in occluders.values():
            mw = x.matrix_world
            base = len(verts)
            verts.extend(mw @ v.co for v in x.data.vertices)
            polys.extend([base + i for i in p.vertices] for p in x.data.polygons)
        tree = bvhtree.BVHTree.FromPolygons(verts, polys)
        mw = o.matrix_world
        rot = mw.to_3x3()
        res = []
        for v in o.data.vertices:
            n = (rot @ v.normal).normalized()
            basis = n.to_track_quat("Z", "Y").to_matrix()
            p = mw @ v.co + n * 0.003
            hits = 0
            for d in dirs:
                if tree.ray_cast(p, basis @ d, reach)[0] is not None:
                    hits += 1
            res.append(1.0 - 0.8 * hits / samples)
        out[o.name] = res
    return out


def lo_copy(ob, ratio):
    """A decimated copy for crowds far away."""
    lo = ob.copy()
    lo.data = ob.data.copy()
    lo.name = ob.name + "_lo"
    bpy.context.scene.collection.objects.link(lo)
    if lo.data.shape_keys:
        lo.shape_key_clear()
    mod = lo.modifiers.new("lo", "DECIMATE")
    mod.ratio = ratio
    apply_except_armature(lo)
    return lo


KIND = {"body": "skin", "eyes": "eye", "teeth": "teeth", "lashes": "lashes",
        "hair_short": "hair", "hair_long": "hair", "beard": "hair", "agal": "agal",
        "shoes": "leather", "boots": "leather", "pack": "pack"}


def export_body(name, out):
    body, made = build_body(name)
    made["body"] = body.mesh
    ao = vertex_ao({k: o for k, o in made.items() if k not in ("eyes", "teeth", "lashes")})
    for slot, ob in made.items():
        if slot in ("body", "eyes", "teeth", "lashes") or KIND.get(slot) == "hair":
            continue
        masks = surface_maps(body, ob, slot)
        for m, a in zip(masks, ao[ob.name]):
            m[3] = a
        set_color(ob, "mask", masks)
    for slot, ob in made.items():
        if KIND.get(slot) == "hair":
            set_color(ob, "density", [tuple(c.color) for c in ob.data.color_attributes["density"].data])
    set_color(body.mesh, "cover", [tuple(c.color) for c in body.mesh.data.color_attributes["cover"].data])
    # Materials named for the game's shaders.
    for slot, ob in made.items():
        ob.data.name = slot
        ob.data.materials.clear()
        ob.data.materials.append(material(KIND.get(slot, "cloth")))
    for slot, ob in list(made.items()):
        if slot in ("eyes", "teeth", "lashes", "agal"):
            continue
        made[slot + "_lo"] = lo_copy(ob, 0.25 if KIND.get(slot) == "hair" else 0.1)
    os.makedirs(out, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    body.rig.select_set(True)
    for ob in made.values():
        ob.select_set(True)
    bpy.context.view_layer.objects.active = body.rig
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True, export_animations=False,
        export_skins=True, export_morph=True, export_morph_normal=False, export_vertex_color="ACTIVE",
        export_all_vertex_colors=False, export_materials="EXPORT", export_image_format="NONE",
        export_yup=True, export_def_bones=False, export_rest_position_armature=True)
    return path, sorted(made)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out = argv[0] if argv else OUT
    names = argv[1:] or list(BODIES)
    for n in names:
        print(export_body(n, out))
