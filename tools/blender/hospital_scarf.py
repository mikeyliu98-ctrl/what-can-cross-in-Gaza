"""Refit the existing woman's headscarf over the hospital uniform.
Rebuild from the repo root with blender -b --python tools/blender/hospital_scarf.py.
"""
import math
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(ROOT / "models/people/woman.glb"))
scarf = bpy.data.objects["hijab"]
rig = scarf.parent
mesh = scarf.data
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.000055)
# Relax the tight, uneven gathering above the brow and at the shoulders.
# Keep the original weight painting on the lower cloth as arms lift.
free = [v for v in bm.verts if not v.is_boundary]
for i in range(10):
    bmesh.ops.smooth_vert(bm, verts=free, factor=.52,
                          use_axis_x=True, use_axis_y=True, use_axis_z=True)
bm.normal_update()
for v in bm.verts:
    x,y,z = v.co
    if z>1.31:
        # Keep the cloth clear of the cheekbones. The outward direction
        # follows the skull, including the small gathered fold at the nape.
        offset = Vector((x,y+.033,z-1.42)).normalized()
        v.co += offset * (.004 + .002*math.cos(z*130+x*52))
    elif z>1.05:
        side = min(1., abs(x)/.135)
        up = 1.-min(1., abs(z-1.245)/.115)
        radial = Vector((x,y+.005,0)).normalized()
        folds = .005*math.sin(13*math.atan2(y,x)+4*x+z*13.)
        v.co += radial * (.006+folds+.009*side*up)
        v.co.z += .021*side*up
    if v.is_boundary and z>1.325:
        # Continuous oval for the finished hem. The hem is weighted to
        # the head instead of the neck to stay put when the wearer turns.
        t=math.atan2(x/.065,(z-1.43)/.091)
        u=math.cos(t)
        v.co=Vector((.064*math.sin(t),-.119-.011*u-.004*u*u,1.43+.088*u))
        w=v[bm.verts.layers.deform.active]
        w.clear()
        w[scarf.vertex_groups['head'].index]=1.
# Remove sharp splits imported along the cloth's UV seam.
for e in bm.edges:
    e.smooth=True
for f in bm.faces:
    f.smooth=True
bm.normal_update()
bm.to_mesh(mesh)
bm.free()
mesh.update()
if mesh.has_custom_normals:
    bpy.context.view_layer.objects.active=scarf
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
scarf.select_set(True)
bpy.context.view_layer.objects.active=scarf
# Original skeleton and all 53 binds retained, just the cloth exported.
out=ROOT / "models/hospital/scarf.glb"
bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB",
    export_animations=False, export_skins=True, use_selection=True,
    export_materials="NONE", export_vertex_color="ACTIVE",
    export_tangents=True, export_normals=True)
print(out, out.stat().st_size)
