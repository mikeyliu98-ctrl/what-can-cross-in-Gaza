"""Blender helpers for the game's fitted clothing.

Use 'blender -b --python tools/blender/hospital_scarf.py' or
'blender -b --python tools/blender/daypack.py' from the repository root.
All dimensions used by the pattern drafts are millimetres. Each accessory
keeps the existing CC0 MakeHuman bone order (see tools/blender/README.md).
"""
from pathlib import Path
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
from collections import defaultdict

ROOT = Path(__file__).resolve().parents[2]


def smooth(a, b, x):
    t = min(1., max(0., (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def spline(points, x):
    """Catmull-Rom interpolation through the pins in a pattern."""
    x = max(0., min(x, len(points) - 1))
    i = min(int(x), len(points) - 2)
    a, b = Vector(points[max(0, i - 1)]), Vector(points[i])
    c, d = Vector(points[i + 1]), Vector(points[min(len(points) - 1, i + 2)])
    t = x - i
    return .5 * (2 * b + ((c - a) + ((2*a - 5*b + 4*c - d) + (3*(b-c) + d-a) * t) * t) * t)


def wearer(body):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(ROOT / "models/people" / (body + ".glb")))
    return bpy.data.objects


class Surface:
    """Interpolate skin weights on each triangle, including at the UV seams."""
    def __init__(self, obj):
        obj.data.calc_loop_triangles()
        self.xyz = [v.co * 1000 for v in obj.data.vertices]
        self.tri = [tuple(f.vertices) for f in obj.data.loop_triangles]
        self.tree = BVHTree.FromPolygons(self.xyz, self.tri, all_triangles=True)
        self.weights = []
        for vertex in obj.data.vertices:
            self.weights.append({obj.vertex_groups[g.group].name: g.weight for g in vertex.groups})

    def bind(self, position):
        point, _, face, _ = self.tree.find_nearest(position)
        triangle = self.tri[face]
        mix = barycentric_transform(point, *(self.xyz[i] for i in triangle),
                                    Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)))
        weights = defaultdict(float)
        for i, t in zip(triangle, mix):
            for name, value in self.weights[i].items():
                weights[name] += value * max(0., t)
        return weights


class Cloth:
    """One skinned mesh and one material, including linings and trims."""
    def __init__(self):
        self.xyz, self.uv, self.rgba, self.weights, self.faces = [], [], [], [], []

    def stitch(self, point, uv, rgba, weights):
        self.xyz.append(point * .001)
        self.uv.append((uv[0], 1 - uv[1]))
        self.rgba.append(rgba)
        self.weights.append(weights)
        return len(self.xyz) - 1

    def export(self, old, target, seam=0):
        name = old.name
        rig = old.parent
        old.name = "pattern"
        data = bpy.data.meshes.new(name + "_fitted")
        # Weld the centre seam and preserve the unwelded per-loop UVs.
        def weld(i):
            return i - seam + 1 if seam and i % seam == seam - 1 else i
        data.from_pydata(self.xyz, [], [tuple(weld(k) for k in f) for f in self.faces])
        data.update()
        for f in data.polygons:
            f.use_smooth = True
        uv = data.uv_layers.new(name="UVMap")
        for f, source in zip(data.polygons, self.faces):
            for i, index in zip(f.loop_indices, source):
                uv.data[i].uv = self.uv[index]
        colors = data.color_attributes.new(name="Colour", type="FLOAT_COLOR", domain="POINT")
        for i, c in enumerate(self.rgba):
            colors.data[i].color = c
        obj = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(obj)
        obj.parent = rig
        obj.modifiers.new(name="Rig", type="ARMATURE").object = rig
        groups = {g.name: obj.vertex_groups.new(name=g.name) for g in old.vertex_groups}
        for i, weights in enumerate(self.weights):
            top = sorted(weights.items(), key=lambda p: -p[1])[:4]
            total = sum(v for _, v in top)
            for key, amount in top:
                if amount > 0.00001:
                    groups[key].add([i], amount / total, "REPLACE")
        bpy.ops.object.select_all(action="DESELECT")
        rig.select_set(True)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        out = ROOT / target
        bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB",
            export_animations=False, export_skins=True, use_selection=True,
            export_materials="NONE", export_vertex_color="ACTIVE",
            export_tangents=True, export_normals=True)
        print(out, len(self.xyz), "vertices", out.stat().st_size, "bytes")
