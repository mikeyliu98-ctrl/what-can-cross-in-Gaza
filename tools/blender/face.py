"""Bake local facial occlusion into the shared head UVs of the five rigs.

Run from the project root using blender -b -t 2 -P tools/blender/face.py.
Only the head geometry contributes. No sculpt, skeleton or source mesh is saved.
"""
import math
import os
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath("models/people/man.glb"))
body = bpy.data.objects["body"]
mesh = body.data
bvh = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
w, h = 384, 448
field = np.ones((h, w), np.float32)
uv = mesh.uv_layers.active.data
visibility = {}
hemisphere = []
for k in range(72):
    r = math.sqrt((k + 0.5) / 72)
    a = k * math.pi * (3 - math.sqrt(5))
    hemisphere.append(Vector((r * math.cos(a), r * math.sin(a), math.sqrt(1 - r*r))))


def sample(index):
    if index not in visibility:
        v = mesh.vertices[index]
        origin = v.co + v.normal * 0.0007
        turn = Vector((0, 0, 1)).rotation_difference(v.normal)
        hits = 0.
        for ray in hemisphere:
            _, _, _, distance = bvh.ray_cast(origin, turn @ ray, .066)
            if distance is not None:
                hits += (1. - distance / .066) ** 2
        visibility[index] = 1. - hits / len(hemisphere)
    return visibility[index]


for face in mesh.loop_triangles:
    if min(mesh.vertices[i].co.z for i in face.vertices) < 1.39:
        continue
    pts = np.array([((uv[i].uv.x*4096 - 2944)/3, (uv[i].uv.y*4096 - 1312)/3)
                    for i in face.loops])
    x0, y0 = np.maximum(pts.min(axis=0).astype(int), 0)
    x1, y1 = np.minimum(pts.max(axis=0).astype(int)+1, (w, h))
    if x0>=x1 or y0>=y1:
        continue
    (ax, ay), (bx, by), (cx, cy) = pts
    area = (by-cy)*(ax-cx) + (cx-bx)*(ay-cy)
    if abs(area)<1.e-7:
        continue
    y, x = np.mgrid[y0:y1, x0:x1] + .5
    u = ((by-cy)*(x-cx) + (cx-bx)*(y-cy)) / area
    v = ((cy-ay)*(x-cx) + (ax-cx)*(y-cy)) / area
    valid = (u>=-.015) & (v>=-.015) & (u+v<=1.015)
    a,b,c = (sample(i) for i in face.vertices)
    field[y0:y1, x0:x1][valid] = (u*a+v*b+(1-u-v)*c)[valid]

img = bpy.data.images.new("Head cavity", width=w, height=h)
img.colorspace_settings.name = 'Non-Color'
img.pixels.foreach_set(np.stack([field]*3 + [np.ones_like(field)], axis=-1).ravel())
img.filepath_raw = os.path.abspath("textures/people/face_ao.png")
img.file_format = "PNG"
img.save()
print("Baked",len(visibility),"head vertices")
