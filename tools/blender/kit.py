"""Gaza City building kit, modelled in Blender and exported as glTF.

Run with Blender 4.2 or later, or with the `bpy` module from PyPI:

    blender --background --python tools/blender/kit.py
    python3 tools/blender/kit.py          # with `pip install bpy`

The script writes models/kit/gaza_kit.glb. Every piece is a separate mesh
named `kit_<piece>`. Facade bays are 3.3 m wide and 3.1 m tall, the bay and
floor sizes the street generator in block.gd uses. Their origin is the
bottom centre of the outside wall face. In Blender the wall face lies on
y = 0 with the street towards -Y, which the glTF exporter turns into
Godot's convention of the street towards local +Z. Wall bodies are 0.25 m
deep so that window reveals have depth.

Materials are named for the surface they stand for, and the game swaps each
one for its own shader by name (see kit.gd):
plaster, concrete, stone, aluminium, glass, shutter, iron, rust, plastic,
tank_white, door, curtain, soot, dark.

The forms follow the reinforced-concrete blocks of flats that make up most
of Gaza City: rendered or stone-clad walls with an exposed slab line at
each floor, aluminium sliding windows with roller-shutter boxes, iron
grilles on lower floors, cantilevered balconies with solid concrete
parapets or steel rails, glazed-in balconies, shop fronts with rolling
steel shutters, roofs crowded with black plastic water tanks, solar water
heaters, satellite dishes and column stubs with rebar left for a future
floor. The wartime pieces show blown-out windows with soot, shell holes
with exposed rebar and balcony slabs hanging from their reinforcement.
"""
import math
import os
import random
import sys

import bpy  # first: the PyPI module provides bmesh and mathutils
import bmesh
from mathutils import Matrix, Vector, noise

W = 3.3      # bay width
H = 3.1      # floor height
T = 0.25     # wall thickness (towards +Y, inside the building)
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "models", "kit", "gaza_kit.glb")

COLOURS = {
    "plaster": (0.86, 0.82, 0.74, 1),
    "concrete": (0.62, 0.6, 0.56, 1),
    "stone": (0.82, 0.74, 0.6, 1),
    "aluminium": (0.78, 0.79, 0.78, 1),
    "glass": (0.16, 0.22, 0.24, 1),
    "shutter": (0.83, 0.8, 0.72, 1),
    "iron": (0.12, 0.13, 0.13, 1),
    "rust": (0.36, 0.2, 0.12, 1),
    "plastic": (0.06, 0.06, 0.07, 1),
    "tank_white": (0.86, 0.86, 0.83, 1),
    "door": (0.24, 0.36, 0.33, 1),
    "curtain": (0.72, 0.62, 0.5, 1),
    "soot": (0.04, 0.035, 0.03, 1),
    "dark": (0.03, 0.03, 0.03, 1),
}
MATERIALS = {}


def material(name):
    if name in MATERIALS:
        return MATERIALS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = COLOURS[name]
    rough = {"glass": 0.08, "aluminium": 0.35, "iron": 0.5, "plastic": 0.45,
             "tank_white": 0.5, "shutter": 0.55, "door": 0.5}.get(name, 0.9)
    bsdf.inputs["Roughness"].default_value = rough
    if name in ("aluminium", "iron", "rust"):
        bsdf.inputs["Metallic"].default_value = 0.6 if name == "aluminium" else 0.3
    if name == "soot":
        m.blend_method = "BLEND" if hasattr(m, "blend_method") else None
        bsdf.inputs["Alpha"].default_value = 0.85
    MATERIALS[name] = m
    return m


# --------------------------------------------------------------------------
# Mesh helpers. Parts are Blender objects with one material each; a piece
# is the merge of its parts.

def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def new_object(name, bm, mat):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material(mat))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def box(x0, x1, y0, y1, z0, z1, mat, bevel=0.012, segments=1):
    """An axis-aligned box from corner ranges, with rounded edges."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((x0 if v.co.x < 0 else x1, y0 if v.co.y < 0 else y1, z0 if v.co.z < 0 else z1))
    ob = new_object("part", bm, mat)
    if bevel > 0:
        smallest = min(abs(x1 - x0), abs(y1 - y0), abs(z1 - z0))
        mod = ob.modifiers.new("bevel", "BEVEL")
        mod.width = min(bevel, smallest * 0.3)
        mod.segments = segments
        mod.limit_method = "ANGLE"
        mod.harden_normals = False
    return ob


def cylinder(x, y, z, r, h, mat, sides=20, axis="Z", bevel=0.01, r2=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r,
                          radius2=r if r2 is None else r2, depth=h)
    if axis == "X":
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"))
    elif axis == "Y":
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "X"))
    bmesh.ops.translate(bm, verts=bm.verts, vec=(x, y, z))
    ob = new_object("part", bm, mat)
    if bevel > 0:
        mod = ob.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
    return ob


def rod(a, b, r, mat, sides=6):
    """A thin round bar between two points (rebar, railing bars, masts)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r, radius2=r, depth=d.length)
    rot = d.normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.transform(bm, verts=bm.verts, matrix=Matrix.Translation((a + b) / 2) @ rot)
    return new_object("part", bm, mat)


def bent_bar(points, r, mat, sides=5):
    return [rod(points[i], points[i + 1], r, mat, sides) for i in range(len(points) - 1)]


def cut(target, cutter, operation="DIFFERENCE"):
    mod = target.modifiers.new("bool", "BOOLEAN")
    mod.object = cutter
    mod.operation = operation
    mod.solver = "EXACT"
    # Apply now: the bevel on the target comes after the cut.
    bake_modifiers(target)
    bpy.data.objects.remove(cutter, do_unlink=True)
    return target


def bake_modifiers(ob):
    """Apply an object's modifiers by evaluating it, without operators."""
    if not ob.modifiers:
        return ob
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=dg)
    old = ob.data
    ob.modifiers.clear()
    ob.data = me
    if old.users == 0:
        bpy.data.meshes.remove(old)
    return ob


def bevel_after(ob, width=0.012, segments=2):
    mod = ob.modifiers.new("bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    return ob


def jagged(ob, amount, scale=3.0, seed=0, only_inside=None):
    """Displace vertices with noise for broken concrete edges."""
    bake_modifiers(ob)
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)
    off = Vector((seed * 7.1, seed * 3.3, seed * 1.7))
    for v in bm.verts:
        if only_inside and not only_inside(v.co):
            continue
        n = noise.noise_vector(v.co * scale + off)
        v.co += n * amount
    bm.to_mesh(me)
    bm.free()
    return ob


def merge(name, parts):
    """Join parts into one mesh object with a material slot per material."""
    for p in parts:
        bake_modifiers(p)
    bm = bmesh.new()
    mats = []
    for p in parts:
        me = p.data
        mat = me.materials[0]
        if mat.name not in [m.name for m in mats]:
            mats.append(mat)
        index = [m.name for m in mats].index(mat.name)
        temp = me.copy()
        temp.transform(p.matrix_world)
        start = len(bm.faces)
        bm.from_mesh(temp)
        bm.faces.ensure_lookup_table()
        for f in bm.faces[start:]:
            f.material_index = index
        bpy.data.meshes.remove(temp)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    world_uvs(me)
    for p in parts:
        data = p.data
        bpy.data.objects.remove(p, do_unlink=True)
        if data.users == 0:
            bpy.data.meshes.remove(data)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for poly in me.polygons:
        poly.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(40))
    return ob


def world_uvs(me):
    """Box-project UVs at one unit per metre so tiling textures line up."""
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for loop in f.loops:
            c = loop.vert.co
            if ax == 0:
                loop[uv].uv = (c.y * (1 if n.x > 0 else -1), c.z)
            elif ax == 1:
                loop[uv].uv = (c.x * (-1 if n.y > 0 else 1), c.z)
            else:
                loop[uv].uv = (c.x, c.y)
    bm.to_mesh(me)
    bm.free()


# --------------------------------------------------------------------------
# Facade parts

def wall(openings, wall_mat="plaster", w=W, h=H, band=True, broken=None):
    """A wall panel with rectangular openings (x0, x1, z0, z1).

    The exposed slab edge runs along the top of the floor as a slightly
    proud concrete band, as on most Gaza blocks of flats."""
    parts = []
    body = box(-w / 2, w / 2, 0, T, 0, h - (0.2 if band else 0), wall_mat, bevel=0)
    for (x0, x1, z0, z1) in openings:
        cutter = box(x0, x1, -0.5, T + 0.5, z0, z1, wall_mat, bevel=0)
        bake_modifiers(cutter)
        cut(body, cutter)
    if broken:
        broken(body)
    bevel_after(body, 0.01, 1)
    parts.append(body)
    if band:
        parts.append(box(-w / 2, w / 2, -0.035, T, h - 0.2, h, "concrete", bevel=0.01))
    return parts


def reveal_sill(x0, x1, z0, proud=0.06, mat="concrete"):
    """A projecting sill with a drip edge below a window."""
    return [box(x0 - 0.06, x1 + 0.06, -proud, 0.12, z0 - 0.05, z0, mat, bevel=0.012)]


def surround(x0, x1, z0, z1, width=0.12, proud=0.04, mat="concrete"):
    """A flat moulded frame around an opening."""
    return [
        box(x0 - width, x0, -proud, 0.02, z0 - width, z1 + width, mat),
        box(x1, x1 + width, -proud, 0.02, z0 - width, z1 + width, mat),
        box(x0, x1, -proud, 0.02, z1, z1 + width, mat),
        box(x0, x1, -proud - 0.03, 0.02, z0 - width, z0, mat),
    ]


def sliding_window(x0, x1, z0, z1, depth=0.14, curtain=True, open_side=None):
    """A two-leaf aluminium sliding window set back in the reveal."""
    parts = []
    f = 0.05
    y = depth
    # Outer frame.
    parts += [box(x0, x1, y, y + 0.06, z0, z0 + f, "aluminium", 0.006),
              box(x0, x1, y, y + 0.06, z1 - f, z1, "aluminium", 0.006),
              box(x0, x0 + f, y, y + 0.06, z0, z1, "aluminium", 0.006),
              box(x1 - f, x1, y, y + 0.06, z0, z1, "aluminium", 0.006)]
    mid = (x0 + x1) / 2
    for i, (a, b) in enumerate(((x0 + f, mid + 0.02), (mid - 0.02, x1 - f))):
        yy = y + (0.005 if i == 0 else 0.03)
        parts += [box(a, b, yy, yy + 0.025, z0 + f, z0 + f + 0.04, "aluminium", 0.004),
                  box(a, b, yy, yy + 0.025, z1 - f - 0.04, z1 - f, "aluminium", 0.004),
                  box(a, a + 0.04, yy, yy + 0.025, z0 + f, z1 - f, "aluminium", 0.004),
                  box(b - 0.04, b, yy, yy + 0.025, z0 + f, z1 - f, "aluminium", 0.004)]
        if open_side != i:
            parts.append(box(a + 0.04, b - 0.04, yy + 0.01, yy + 0.016, z0 + f + 0.04, z1 - f - 0.04, "glass", 0))
    if curtain:
        # A curtain hangs a little inside, so the window reads as a room.
        parts.append(box(x0 + 0.05, x0 + (x1 - x0) * 0.42, y + 0.2, y + 0.23, z0 + 0.05, z1 - 0.02, "curtain", 0.01))
    parts.append(room_dark(x0, x1, z0, z1, y + 0.6))
    return parts


def room_dark(x0, x1, z0, z1, y=0.75):
    """A dark backdrop that stands for the room behind an opening. It is
    wider than the opening so that oblique views never see past it."""
    return box(x0 - 0.5, x1 + 0.5, y, y + 0.02, max(0.0, z0 - 0.4), min(H - 0.2, z1 + 0.35), "dark", 0)


def roller_shutter(x0, x1, z0, z1, drop, y=0.02, mat="shutter", box_mat="shutter"):
    """A roller-shutter box over the opening and the curtain let down by
    `drop` (0 to 1). The slats are real grooves so they catch light."""
    parts = []
    parts.append(box(x0 - 0.03, x1 + 0.03, -0.17, y + 0.02, z1, z1 + 0.24, box_mat, 0.02, 3))
    if drop > 0.02:
        bottom = z1 - (z1 - z0) * drop
        slat = 0.055
        z = z1
        while z - slat > bottom - 1e-4:
            parts.append(box(x0 + 0.02, x1 - 0.02, -0.07, -0.045, z - slat, z - 0.004, mat, 0.006))
            z -= slat
        parts.append(box(x0 + 0.02, x1 - 0.02, -0.08, -0.04, z - 0.03, z, "aluminium", 0.006))
        # Side guides.
    for x in (x0 + 0.005, x1 - 0.035):
        parts.append(box(x, x + 0.03, -0.09, -0.03, z0, z1, "aluminium", 0.004))
    return parts


def grille(x0, x1, z0, z1, proud=0.11):
    parts = []
    n = max(3, int((x1 - x0) / 0.12))
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        parts.append(rod((x, -proud, z0), (x, -proud, z1), 0.008, "iron"))
    for z in (z0 + 0.03, (z0 + z1) / 2, z1 - 0.03):
        parts.append(box(x0 - 0.02, x1 + 0.02, -proud - 0.012, -proud + 0.012, z - 0.012, z + 0.012, "iron", 0.003))
    # Scrolled diamonds in the middle band, common on Gaza grilles.
    cx = (x0 + x1) / 2
    zc = (z0 + z1) / 2
    for i in range(-2, 3):
        x = cx + i * 0.24
        if x - 0.1 < x0 or x + 0.1 > x1:
            continue
        pts = [(x - 0.1, -proud, zc), (x, -proud, zc + 0.14), (x + 0.1, -proud, zc), (x, -proud, zc - 0.14), (x - 0.1, -proud, zc)]
        parts += bent_bar(pts, 0.007, "iron", 4)
    for x in (x0, x1):
        for z in (z0 + 0.1, z1 - 0.1):
            parts.append(box(x - 0.01, x + 0.01, -proud, 0.02, z - 0.01, z + 0.01, "iron", 0))
    return parts


def ac_unit(x, z, proud=0.02):
    """A split air-conditioner outdoor unit on brackets."""
    parts = [box(x - 0.4, x + 0.4, -0.3 - proud, -proud, z, z + 0.55, "tank_white", 0.02, 2)]
    parts.append(cylinder(x + 0.1, -0.305 - proud, z + 0.275, 0.2, 0.01, "dark", 20, axis="Y", bevel=0))
    for i in range(6):
        parts.append(box(x - 0.1, x + 0.3, -0.315 - proud, -0.305 - proud, z + 0.1 + i * 0.07, z + 0.11 + i * 0.07, "iron", 0))
    for dx in (-0.3, 0.3):
        parts.append(box(x + dx - 0.02, x + dx + 0.02, -0.34 - proud, 0.0, z - 0.04, z, "iron", 0.004))
    parts.append(rod((x - 0.35, -0.15 - proud, z + 0.45), (x - 0.5, -0.02, z + 0.9), 0.012, "tank_white", 5))
    return parts


# --------------------------------------------------------------------------
# Facade bays. Each returns a list of parts.

WIN = (-0.78, 0.78, 0.95, 2.3)


def bay_window(shutter=0.3, bars=False, ac=False, style="plaster", surround_frame=False):
    x0, x1, z0, z1 = WIN
    parts = wall([WIN], style)
    parts += reveal_sill(x0, x1, z0)
    if surround_frame:
        parts += surround(x0, x1, z0, z1)
    parts += sliding_window(x0, x1, z0, z1)
    parts += roller_shutter(x0, x1, z0, z1, shutter)
    if bars:
        parts += grille(x0, x1, z0 + 0.02, z1 - 0.02)
    if ac:
        parts += ac_unit(1.15, 0.3)
    return parts


def bay_plain(style="plaster"):
    """A blank stretch with a small bathroom window and a drain pipe."""
    o = (0.55, 1.05, 1.75, 2.25)
    parts = wall([o], style)
    parts += reveal_sill(o[0], o[1], o[2], 0.04)
    parts.append(box(o[0], o[1], 0.12, 0.14, o[2], o[3], "glass", 0))
    parts.append(room_dark(o[0], o[1], o[2], o[3], 0.4))
    parts += [box(o[0] + i * 0.1, o[0] + i * 0.1 + 0.07, -0.04, 0.12, o[2] + 0.02, o[3] - 0.02, "aluminium", 0.004) for i in range(5)]
    parts.append(cylinder(-1.35, -0.07, H / 2, 0.05, H, "concrete", 10))
    for z in (0.6, 1.8):
        parts.append(box(-1.42, -1.28, -0.11, 0.0, z, z + 0.04, "iron", 0))
    return parts


def bay_balcony(kind="parapet", style="plaster", shutter=0.0, enclosed=False):
    """A French window onto a cantilevered balcony slab."""
    d = (-0.8, 0.8, 0.02, 2.35)
    parts = wall([d], style)
    depth = 1.05
    parts.append(box(-W / 2 + 0.05, W / 2 - 0.05, -depth, 0.0, -0.18, 0.02, "concrete", 0.02, 2))
    parts.append(box(-W / 2 + 0.05, W / 2 - 0.05, -depth - 0.02, -depth + 0.06, -0.24, -0.16, "concrete", 0.012))
    parts += sliding_window(d[0], d[1], d[2], d[3], curtain=True)
    parts += roller_shutter(d[0], d[1], d[2], d[3], shutter)
    if kind == "parapet":
        # Solid rendered parapet with a coping and a pierced band.
        for (a, b) in ((-W / 2 + 0.05, W / 2 - 0.05),):
            front = box(a, b, -depth, -depth + 0.12, 0.02, 1.0, style, 0)
            for i in range(7):
                x = a + 0.35 + i * (b - a - 0.7) / 6
                hole = box(x - 0.06, x + 0.06, -depth - 0.2, -depth + 0.3, 0.55, 0.8, style, 0)
                bake_modifiers(hole)
                cut(front, hole)
            bevel_after(front, 0.01, 1)
            parts.append(front)
        for x in (-W / 2 + 0.05, W / 2 - 0.17):
            parts.append(box(x, x + 0.12, -depth, 0.0, 0.02, 1.0, style, 0.01))
        parts.append(box(-W / 2 + 0.02, W / 2 - 0.02, -depth - 0.04, -depth + 0.15, 1.0, 1.07, "concrete", 0.015))
    elif kind == "rail":
        parts += railing(-W / 2 + 0.08, W / 2 - 0.08, -depth + 0.05, 0.02, 1.0)
        for x in (-W / 2 + 0.08, W / 2 - 0.08):
            parts.append(box(x - 0.02, x + 0.02, -depth + 0.03, 0.0, 0.98, 1.02, "iron", 0.004))
            for i in range(1, 6):
                y = -depth + 0.05 + i * (depth - 0.05) / 6
                parts.append(rod((x, y, 0.02), (x, y, 1.0), 0.009, "iron", 5))
    if enclosed:
        # The balcony glazed in with aluminium, a common way to add a room.
        y = -depth + 0.06
        parts.append(box(-W / 2 + 0.05, W / 2 - 0.05, y - 0.05, y + 0.02, 2.55, 2.68, "aluminium", 0.006))
        n = 4
        for i in range(n + 1):
            x = -W / 2 + 0.07 + i * (W - 0.14) / n
            parts.append(box(x - 0.025, x + 0.025, y - 0.04, y + 0.02, 1.07, 2.55, "aluminium", 0.004))
        parts.append(box(-W / 2 + 0.09, W / 2 - 0.09, y - 0.02, y - 0.012, 1.07, 2.55, "glass", 0))
        parts.append(box(-W / 2 + 0.05, W / 2 - 0.05, y - 0.04, y + 0.02, 1.05, 1.1, "aluminium", 0.004))
        parts.append(box(-W / 2 + 0.05, W / 2 - 0.05, -depth - 0.08, 0.0, 2.68, 2.8, "concrete", 0.012))
    return parts


def railing(x0, x1, y, z0, z1, spacing=0.11):
    parts = [box(x0, x1, y - 0.025, y + 0.025, z1 - 0.025, z1 + 0.02, "iron", 0.006),
             box(x0, x1, y - 0.015, y + 0.015, z0 + 0.08, z0 + 0.11, "iron", 0.004)]
    n = int((x1 - x0) / spacing)
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        parts.append(rod((x, y, z0), (x, y, z1 - 0.02), 0.008, "iron", 5))
    return parts


def shallow_room(x0, x1, top, depth, walls="plaster", back="curtain"):
    """Side walls, ceiling, floor and back of the room behind a wide
    ground-floor opening, so the shell behind the facade never shows."""
    return [box(x0 - 0.05, x0, T, depth, 0.0, top, walls, 0),
            box(x1, x1 + 0.05, T, depth, 0.0, top, walls, 0),
            box(x0, x1, T, depth, top, top + 0.05, walls, 0),
            box(x0, x1, 0.0, depth, -0.02, 0.0, "concrete", 0),
            box(x0, x1, depth, depth + 0.02, 0.0, top, back, 0)]


def bay_shop(open_shop=True, style="plaster"):
    """Ground-floor shop with a rolling steel shutter and a sign band."""
    o = (-1.45, 1.45, 0.0, 2.65)
    parts = wall([o], style)
    parts.append(box(-W / 2, W / 2, -0.06, 0.02, 2.75, 3.25 - 0.35, "concrete", 0.01))
    parts.append(box(-1.5, 1.5, -0.25, 0.02, 2.65, 2.75, "shutter", 0.03, 3))
    for x in (-1.47, 1.43):
        parts.append(box(x, x + 0.04, -0.06, 0.0, 0.0, 2.65, "aluminium", 0.004))
    parts += shallow_room(-1.45, 1.45, 2.65, 2.4)
    if open_shop:
        parts.append(box(-1.45, 1.45, 0.0, 2.4, -0.01, 0.0, "concrete", 0))
        # The shutter rolled up leaves only the bottom bar showing.
        parts.append(box(-1.43, 1.43, -0.08, -0.03, 2.6, 2.65, "aluminium", 0.006))
        # Shelves inside.
        for z in (0.3, 0.9, 1.5):
            parts.append(box(-1.4, 1.4, 1.95, 2.4, z, z + 0.03, "concrete", 0))
            for i in range(8):
                x = -1.3 + i * 0.34
                tone = ("curtain", "tank_white", "door", "shutter")[(i + int(z * 10)) % 4]
                parts.append(box(x, x + 0.22, 2.05, 2.3, z + 0.03, z + 0.03 + 0.18 + 0.1 * ((i * 7) % 3), tone, 0.01))
    else:
        z = 2.65
        while z > 0.0:
            parts.append(box(-1.43, 1.43, -0.07, -0.04, max(0.0, z - 0.075), z - 0.004, "shutter", 0.008))
            z -= 0.075
        parts.append(box(-0.15, 0.15, -0.09, -0.06, 0.05, 0.1, "iron", 0.004))
    return parts


def bay_entrance(style="plaster"):
    """The entrance to a block of flats: a steel-and-glass door under a slab canopy."""
    o = (-0.75, 0.75, 0.0, 2.45)
    parts = wall([o], style)
    parts += surround(o[0], o[1], 0.0, o[3], 0.15, 0.05, "stone")
    parts.append(box(-1.25, 1.25, -0.85, 0.02, 2.62, 2.75, "concrete", 0.015))
    y = 0.12
    parts += [box(o[0], o[1], y, y + 0.06, o[3] - 0.08, o[3], "door", 0.006),
              box(o[0], o[0] + 0.08, y, y + 0.06, 0, o[3], "door", 0.006),
              box(o[1] - 0.08, o[1], y, y + 0.06, 0, o[3], "door", 0.006),
              box(-0.03, 0.03, y, y + 0.06, 0, o[3], "door", 0.006),
              box(o[0], o[1], y, y + 0.06, 0.0, 0.9, "door", 0.006),
              box(o[0], o[1], y + 0.02, y + 0.03, 0.9, o[3] - 0.08, "glass", 0)]
    for x in (-0.37, 0.37):
        for z in (1.1, 1.4, 1.7, 2.0):
            parts.append(box(x - 0.3, x + 0.3, y - 0.02, y, z, z + 0.02, "iron", 0))
    parts.append(box(-0.07, -0.05, y - 0.06, y, 1.0, 1.18, "aluminium", 0.004))
    parts += shallow_room(o[0], o[1], o[3], 1.6, "plaster", "dark")
    parts.append(box(o[0] - 0.2, o[1] + 0.2, -0.45, 0.0, -0.01, 0.12, "concrete", 0.01))
    return parts


def bay_ground_window(style="plaster"):
    x0, x1, z0, z1 = (-0.7, 0.7, 1.2, 2.35)
    parts = wall([(x0, x1, z0, z1)], style)
    parts += reveal_sill(x0, x1, z0)
    parts += sliding_window(x0, x1, z0, z1)
    parts += grille(x0, x1, z0 + 0.02, z1 - 0.02)
    # A rendered plinth along the street.
    parts.append(box(-W / 2, W / 2, -0.03, 0.02, 0.0, 0.55, "stone", 0.01))
    return parts


def corner_pier(style="plaster"):
    """A 0.4 m column strip that covers the joint at a building's corner."""
    return [box(-0.2, 0.2, -0.05, 0.35, 0, H - 0.2, style, 0.015),
            box(-0.22, 0.22, -0.07, 0.37, H - 0.2, H, "concrete", 0.012)]


def parapet():
    parts = [box(-W / 2, W / 2, 0.0, 0.18, 0.0, 0.95, "plaster", 0.01),
             box(-W / 2, W / 2, -0.04, 0.22, 0.95, 1.02, "concrete", 0.012)]
    return parts


# --------------------------------------------------------------------------
# Wartime bays

def scorch(x0, x1, z0, z1):
    """Soot licking up from an opening. A plane just proud of the wall; the
    game's shader fades it upward from its UVs."""
    bm = bmesh.new()
    z1 = min(z1, H - 0.21)
    verts = [bm.verts.new(v) for v in ((x0 - 0.2, -0.004, z0), (x1 + 0.2, -0.004, z0), (x1 + 0.5, -0.004, z1), (x0 - 0.5, -0.004, z1))]
    face = bm.faces.new(verts)
    # UV v runs 0 at the opening to 1 at the top: the shader fades it out.
    uv = bm.loops.layers.uv.verify()
    for loop, coord in zip(face.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop[uv].uv = coord
    ob = new_object("part", bm, "soot")
    return [ob]


def broken_edge(body, x0, x1, z0, z1, seed, amount=0.08):
    """Chew the wall around an opening so its edge reads as broken."""
    jagged(body, amount, 4.0, seed,
           only_inside=lambda c: x0 - 0.35 < c.x < x1 + 0.35 and z0 - 0.35 < c.z < z1 + 0.35 and c.y < 0.01)


def bay_window_blown(seed=1):
    """A window blown out by a blast: frame torn, glass gone, soot above, the
    shutter hanging from one side."""
    x0, x1, z0, z1 = WIN
    rnd = random.Random(seed)
    parts = wall([(x0, x1, z0, z1)], "plaster",
                 broken=lambda b: broken_edge(b, x0, x1, z0, z1, seed, 0.06))
    parts += reveal_sill(x0, x1, z0)
    parts.append(room_dark(x0, x1, z0, z1))
    # Fragments of frame left in the reveal.
    parts.append(box(x0, x0 + 0.05, 0.14, 0.2, z0, z1, "aluminium", 0.004))
    parts.append(box(x0, x1 * 0.4, 0.14, 0.2, z0, z0 + 0.05, "aluminium", 0.004))
    bar = box(x0 + 0.1, x1 - 0.3, 0.1, 0.16, z1 - 0.1, z1 - 0.05, "aluminium", 0.004)
    bar.rotation_euler = (0, math.radians(14), 0)
    parts.append(bar)
    # The shutter box hangs open with a few slats dangling at an angle.
    parts.append(box(x0 - 0.03, x1 + 0.03, -0.17, 0.04, z1, z1 + 0.24, "shutter", 0.02, 3))
    for i in range(5):
        s = box(x0 + 0.05, x1 - 0.05, -0.07, -0.045, -0.05, 0.0, "shutter", 0.008)
        s.location = (rnd.uniform(-0.15, 0.15), 0, z1 - 0.06 * i - 0.1)
        s.rotation_euler = (0, math.radians(rnd.uniform(18, 32) + i * 3), 0)
        parts.append(s)
    parts += scorch(x0, x1, z1, z1 + 1.6)
    # Nylon sheeting tacked over the opening.
    nylon = box(x0 + 0.05, x1 - 0.05, 0.25, 0.26, z0 + 0.05, z1 - 0.1, "tank_white", 0)
    nylon.rotation_euler = (0, math.radians(2), 0)
    parts.append(nylon)
    return parts


def bay_hole(seed=2):
    """A shell hole punched through the wall, with rebar across it."""
    rnd = random.Random(seed)
    cx, cz, r = 0.15, 1.45, 0.75
    parts = []
    body = box(-W / 2, W / 2, 0, T, 0, H - 0.2, "plaster", bevel=0)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * r, v.co.y * 0.8, v.co.z * r * 0.85)) + noise.noise_vector(v.co * 2.3 + Vector((seed, 0, 0))) * 0.22
        v.co += Vector((cx, T / 2, cz))
    hole = new_object("cutter", bm, "plaster")
    cut(body, hole)
    jagged(body, 0.05, 5.0, seed, only_inside=lambda c: (Vector((c.x - cx, 0, c.z - cz)).length < r + 0.4))
    parts.append(body)
    parts.append(box(-W / 2, W / 2, -0.035, T, H - 0.2, H, "concrete", 0.01))
    parts.append(room_dark(cx - r, cx + r, cz - r, cz + r))
    for i in range(4):
        z = cz - r * 0.6 + i * r * 0.4
        sag = rnd.uniform(0.03, 0.12)
        parts += bent_bar([(cx - r - 0.1, 0.12, z), (cx - 0.2, 0.12 - sag, z - sag), (cx + r * 0.3, 0.05 - sag * 1.5, z - sag * 2.5)], 0.007, "rust")
    for i in range(3):
        x = cx - r * 0.5 + i * r * 0.5
        parts += bent_bar([(x, 0.15, cz + r + 0.05), (x + 0.05, 0.08, cz + 0.1), (x + rnd.uniform(-0.2, 0.2), -0.1, cz - 0.3)], 0.007, "rust")
    parts += scorch(cx - r, cx + r, cz + r * 0.5, cz + r + 1.2)
    # Chunks of the wall on the ledge below.
    for i in range(6):
        c = box(-0.12, 0.12, -0.1, 0.1, 0, 0.1, "plaster", 0)
        jagged(c, 0.04, 6, seed + i)
        c.location = (cx + rnd.uniform(-0.6, 0.6), rnd.uniform(-0.15, 0.2), max(0.0, cz - r - 0.05))
        c.rotation_euler = (rnd.uniform(0, 3), rnd.uniform(0, 3), rnd.uniform(0, 3))
        parts.append(c)
    return parts


def bay_balcony_collapsed(seed=3):
    """The balcony slab has snapped at the wall and hangs from its rebar."""
    rnd = random.Random(seed)
    d = (-0.8, 0.8, 0.02, 2.35)
    parts = wall([d], "plaster", broken=lambda b: broken_edge(b, d[0], d[1], d[2], d[3], seed, 0.05))
    parts.append(room_dark(d[0], d[1], d[2], d[3]))
    slab = box(-W / 2 + 0.1, W / 2 - 0.1, -1.0, 0.0, -0.16, 0.0, "concrete", 0)
    jagged(slab, 0.04, 4, seed)
    # Hinge at the wall face, hanging downward and twisted a little.
    slab.data.transform(Matrix.Translation((0, 0, 0.0)))
    slab.rotation_euler = (math.radians(-58), math.radians(rnd.uniform(-8, 8)), 0)
    slab.location = (0, -0.02, 0.0)
    parts.append(slab)
    para = box(-W / 2 + 0.1, W / 2 - 0.1, -1.0, -0.88, 0.0, 0.9, "plaster", 0)
    jagged(para, 0.06, 3, seed + 3, only_inside=lambda c: c.z > 0.3)
    para.rotation_euler = slab.rotation_euler
    para.location = slab.location
    parts.append(para)
    for i in range(7):
        x = -1.3 + i * 0.43
        parts += bent_bar([(x, 0.05, -0.08), (x, -0.08, -0.1), (x + rnd.uniform(-0.05, 0.05), -0.15, -0.35)], 0.007, "rust")
    parts += scorch(d[0], d[1], d[3], d[3] + 0.8)
    return parts


def bay_shop_wrecked(seed=4):
    """A shop shutter buckled inward by blast pressure."""
    rnd = random.Random(seed)
    o = (-1.45, 1.45, 0.0, 2.65)
    parts = wall([o], "plaster", broken=lambda b: broken_edge(b, o[0], o[1], o[2], o[3], seed, 0.04))
    parts.append(box(-W / 2, W / 2, -0.06, 0.02, 2.75, 2.9, "concrete", 0.01))
    parts.append(box(-1.5, 1.5, -0.25, 0.02, 2.65, 2.75, "shutter", 0.03, 3))
    parts += shallow_room(-1.45, 1.45, 2.65, 2.4, "soot")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=24, y_segments=30, size=0.5)
    for v in bm.verts:
        u, w = v.co.x + 0.5, v.co.y + 0.5
        x = -1.43 + u * 2.86
        z = 0.15 + w * 2.45
        bulge = math.sin(u * math.pi) * math.sin(w * math.pi) * 0.55 + noise.noise(Vector((u * 4, w * 4, seed))) * 0.1
        groove = 0.012 * math.sin(w * 2.45 / 0.075 * math.tau)
        tear = 0.0
        if u > 0.62 and w < 0.4:
            tear = 0.6 * (u - 0.62) * (0.4 - w) * 6
        v.co = Vector((x, 0.0 + bulge + groove + tear, z + tear * 0.3))
    ob = new_object("part", bm, "shutter")
    sol = ob.modifiers.new("solid", "SOLIDIFY")
    sol.thickness = 0.015
    parts.append(ob)
    parts += scorch(-1.45, 1.45, 2.75, 3.1)
    return parts


# --------------------------------------------------------------------------
# Rooftop pieces

def water_tank(white=False, x=0.0, y=0.0, z=0.0):
    """A ribbed 1 m³ plastic tank with a screw lid."""
    mat = "tank_white" if white else "plastic"
    parts = [cylinder(x, y, z + 0.65, 0.55, 1.3, mat, 20, bevel=0.06)]
    for k in range(3):
        parts.append(cylinder(x, y, z + 0.3 + k * 0.35, 0.565, 0.06, mat, 20, bevel=0))
    parts.append(cylinder(x, y, z + 1.36, 0.42, 0.12, mat, 24, r2=0.3, bevel=0.02))
    parts.append(cylinder(x, y, z + 1.45, 0.2, 0.08, mat, 16, bevel=0.015))
    parts.append(rod((x + 0.5, y, z + 0.12), (x + 0.75, y, z + 0.12), 0.025, "concrete", 8))
    return parts


def tank_stand(n=3):
    """Tanks on a welded angle-iron stand, one per flat."""
    parts = []
    length = n * 1.2
    h = 0.6
    for x in (-length / 2, length / 2):
        for y in (-0.55, 0.55):
            parts.append(box(x - 0.025, x + 0.025, y - 0.025, y + 0.025, 0, h, "iron", 0.004))
    for y in (-0.55, 0.55):
        parts.append(box(-length / 2, length / 2, y - 0.025, y + 0.025, h - 0.05, h, "iron", 0.004))
    for i in range(n * 2 + 1):
        x = -length / 2 + i * length / (n * 2)
        parts.append(box(x - 0.02, x + 0.02, -0.55, 0.55, h - 0.04, h, "iron", 0.003))
    rnd = random.Random(n)
    for i in range(n):
        x = -length / 2 + 0.6 + i * 1.2
        parts += water_tank(rnd.random() < 0.25, x, 0, h)
        parts.append(rod((x, 0.5, h + 0.12), (x, 0.7, 0.05), 0.02, "tank_white", 6))
    parts.append(rod((-length / 2, 0.7, 0.05), (length / 2, 0.7, 0.05), 0.025, "tank_white", 6))
    return parts


def solar_heater():
    """Two flat collectors tilted to the south with a horizontal storage tank."""
    parts = []
    tilt = math.radians(32)
    for x in (-0.55, 0.55):
        frame = box(x - 0.52, x + 0.52, -1.0, 1.0, -0.04, 0.04, "aluminium", 0.008)
        glass = box(x - 0.48, x + 0.48, -0.96, 0.96, 0.03, 0.045, "glass", 0)
        for ob in (frame, glass):
            ob.rotation_euler = (-(math.pi / 2 - tilt), 0, 0)
            ob.location = (0, 0, 0.95)
        parts += [frame, glass]
        parts.append(rod((x, -0.48, 0.0), (x, -0.48, 0.45), 0.02, "aluminium", 6))
        parts.append(rod((x, 0.55, 0.0), (x, 0.55, 1.5), 0.02, "aluminium", 6))
        parts.append(rod((x, -0.48, 0.45), (x, 0.55, 1.5), 0.015, "aluminium", 6))
    parts.append(cylinder(0, 0.75, 1.78, 0.28, 2.0, "tank_white", 24, axis="X", bevel=0.05))
    for x in (-0.8, 0.8):
        parts.append(box(x - 0.03, x + 0.03, 0.55, 0.95, 0.0, 1.5, "aluminium", 0.005))
    return parts


def dish():
    parts = [rod((0, 0, 0), (0, 0, 0.9), 0.025, "iron", 8)]
    for x, y in ((-0.25, -0.25), (0.25, -0.25), (0, 0.3)):
        parts.append(rod((0, 0, 0.5), (x, y, 0.0), 0.012, "iron", 5))
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=8, radius=0.45)
    for v in list(bm.verts):
        if v.co.z > -0.1:
            bm.verts.remove(v)
    for v in bm.verts:
        v.co.z = v.co.z * 0.4
    ob = new_object("part", bm, "tank_white")
    sol = ob.modifiers.new("solid", "SOLIDIFY")
    sol.thickness = 0.01
    ob.rotation_euler = (math.radians(-58), 0, 0)
    ob.location = (0, -0.05, 1.05)
    parts.append(ob)
    parts.append(rod((0, -0.05, 1.05), (0, -0.55, 0.85), 0.01, "iron", 5))
    parts.append(box(-0.05, 0.05, -0.6, -0.5, 0.8, 0.9, "dark", 0.01))
    return parts


def rebar_stub(seed=5):
    """A column stub with starter bars left for the next floor."""
    rnd = random.Random(seed)
    tall = rnd.uniform(0.35, 0.9)
    parts = [box(-0.15, 0.15, -0.15, 0.15, 0, tall, "concrete", 0.01)]
    top = jagged(box(-0.15, 0.15, -0.15, 0.15, tall, tall + 0.06, "concrete", 0), 0.02, 8, seed)
    parts.append(top)
    for i in range(8):
        a = i / 8 * math.tau + math.pi / 8
        x, y = math.cos(a) * 0.11, math.sin(a) * 0.11
        h = tall + rnd.uniform(0.6, 1.2)
        bend = rnd.uniform(0, 0.25)
        parts += bent_bar([(x, y, tall - 0.05), (x, y, h - 0.25), (x + bend * math.cos(a), y + bend * math.sin(a), h)], 0.008, "rust")
    # A plastic bottle capping a bar, to keep rainwater out.
    parts.append(cylinder(0.11, 0.0, tall + 1.05, 0.03, 0.2, "door", 8, bevel=0.01))
    return parts


def stair_hut():
    """The stair tower that opens onto the roof."""
    parts = [box(-1.3, 1.3, -1.2, 1.2, 0, 2.45, "plaster", 0.015)]
    door = box(-0.45, 0.45, -1.3, -1.1, 0.0, 2.05, "plaster", 0)
    cut(parts[0], door)
    parts.append(box(-0.45, 0.45, -1.16, -1.12, 0, 2.05, "door", 0.006))
    for z in (0.5, 1.0, 1.5):
        parts.append(box(-0.4, 0.4, -1.18, -1.16, z, z + 0.04, "iron", 0))
    parts.append(box(-1.42, 1.42, -1.35, 1.32, 2.45, 2.6, "concrete", 0.02))
    parts.append(box(-0.6, 0.6, -1.6, -1.2, 2.2, 2.28, "concrete", 0.01))
    v = box(0.8, 1.1, 1.0, 1.4, 1.6, 1.9, "plaster", 0)
    cut(parts[0], v)
    parts.append(box(0.8, 1.1, 1.18, 1.2, 1.6, 1.9, "glass", 0))
    return parts


def ac_piece():
    return ac_unit(0, 0)


# --------------------------------------------------------------------------

PIECES = {
    # Upper floors, January 2023.
    "win_shutter": lambda: bay_window(0.3),
    "win_shutter_low": lambda: bay_window(0.78, ac=True),
    "win_grille": lambda: bay_window(0.1, bars=True),
    "win_framed": lambda: bay_window(0.0, surround_frame=True),
    "win_stone": lambda: bay_window(0.45, style="stone", surround_frame=True),
    "balcony_parapet": lambda: bay_balcony("parapet"),
    "balcony_rail": lambda: bay_balcony("rail", shutter=0.5),
    "balcony_enclosed": lambda: bay_balcony("parapet", enclosed=True),
    "balcony_stone": lambda: bay_balcony("rail", style="stone", shutter=0.2),
    "plain": lambda: bay_plain(),
    "plain_stone": lambda: bay_plain("stone"),
    # Street level.
    "shop_open": lambda: bay_shop(True),
    "shop_closed": lambda: bay_shop(False),
    "entrance": lambda: bay_entrance(),
    "ground_window": lambda: bay_ground_window(),
    # Building edges and roof.
    "pier": lambda: corner_pier(),
    "parapet": lambda: parapet(),
    "tanks_1": lambda: tank_stand(1),
    "tanks_3": lambda: tank_stand(3),
    "solar_heater": lambda: solar_heater(),
    "dish": lambda: dish(),
    "rebar": lambda: rebar_stub(),
    "stair_hut": lambda: stair_hut(),
    "ac": lambda: ac_piece(),
    # Wartime.
    "war_window": lambda: bay_window_blown(1),
    "war_window_b": lambda: bay_window_blown(7),
    "war_hole": lambda: bay_hole(2),
    "war_balcony": lambda: bay_balcony_collapsed(3),
    "war_shop": lambda: bay_shop_wrecked(4),
}


def build(names=None):
    clear_scene()
    made = []
    for name, fn in PIECES.items():
        if names and name not in names:
            continue
        ob = merge("kit_" + name, fn())
        made.append(ob)
    return made


def export(path=OUT):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    for o in bpy.data.objects:
        o.select_set(o.name.startswith("kit_"))
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_materials="EXPORT",
                              export_extras=False)


def report(objs):
    total = 0
    for o in objs:
        tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
        total += tris
        print("%-22s %6d tris  %s" % (o.name, tris, ",".join(m.name for m in o.data.materials)))
    print("total", total)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    objs = build(argv or None)
    # Lay the pieces out in a row so the .blend is easy to browse.
    for i, o in enumerate(objs):
        o.location.x = (i % 8) * 4.5
        o.location.y = (i // 8) * 5.0
    report(objs)
    for o in objs:
        o.location = (0, 0, 0)
    export()
    print("wrote", OUT)
