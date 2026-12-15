"""Optimise Poly Haven Potted Plant 02 in Blender 4.3 with Pillow installed.

From the game root:
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/blender/flora.py -- /tmp/flora-source

The source directory caches Poly Haven's checksummed glTF and 1K maps.
Only the small runtime files in models/flora are used by Godot.
"""
import math
import random
import hashlib
import json
from pathlib import Path
import sys
import urllib.request

import bpy
import bmesh
from PIL import Image, ImageChops

ASSET = "potted_plant_02"
OUT = Path(__file__).resolve().parents[2] / "models" / "flora"
CACHE = Path(sys.argv[sys.argv.index("--") + 1]).resolve()


def download(url):
    request = urllib.request.Request(
        url, headers={"User-Agent": "WhatCanCross/1.7 (Poly Haven asset converter)"}
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


def fetch():
    """Fetch public data only. Reuse an existing cache for offline builds."""
    CACHE.mkdir(parents=True, exist_ok=True)
    metadata = CACHE / "files.json"
    if not metadata.exists():
        url = f"https://api.polyhaven.com/files/{ASSET}"
        metadata.write_bytes(download(url))
    files = json.loads(metadata.read_text())
    scene = files["gltf"]["1k"]["gltf"]
    assets = dict(scene["include"])
    assets[f"{ASSET}.gltf"] = scene
    assets["alpha.jpg"] = files["leaves_alpha"]["1k"]["jpg"]
    for name, info in assets.items():
        dest = (CACHE / name).resolve()
        if not dest.is_relative_to(CACHE) or not info["url"].startswith("https://dl.polyhaven.org/"):
            raise ValueError(f"Unexpected asset path {name}")
        if not dest.exists():
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(download(info["url"]))
        if hashlib.md5(dest.read_bytes()).hexdigest() != info["md5"]:
            raise ValueError(f"Invalid source checksum for {name}")
    return CACHE / f"{ASSET}.gltf"


def textures(part, size):
    def load(channel):
        path = CACHE / "textures" / f"{ASSET}_{part}_{channel}_1k.jpg"
        return Image.open(path).convert("RGB")

    color = load("diff")
    if part == "leaves":
        # The supplied cutout covers blades. Their stems share the atlas
        # but are omitted from the mask. Keep the stalk texels opaque.
        mask = Image.open(CACHE / "alpha.jpg").convert("L")
        stems = color.getchannel("G").point(lambda x: 255 if x > 45 else 0)
        mask.paste(ImageChops.lighter(mask, stems).crop((786, 295, 1024, 1024)), (786, 295))
        color.putalpha(mask.point(lambda x: 255 if x >= 127 else 0))
    color.thumbnail((size, size), Image.Resampling.LANCZOS)
    color.save(OUT / f"{part}.webp", quality=91, method=6)
    # The tangent-space normal's positive Z is reconstructed by Godot.
    # Its blue channel stores roughness instead of another sampler.
    r, g, _ = load("nor_gl").split()
    normal = Image.merge("RGB", (r, g, load("rough").getchannel("G")))
    normal.thumbnail((size, size), Image.Resampling.LANCZOS)
    normal.save(OUT / f"{part}_nr.webp", quality=93, method=6)


def soil(obj, uv_name):
    """Replace thousands of disconnected pebbles with a continuous soil cap.

    A single aggressive decimation on all the loose stones leaves tiny,
    disconnected triangles floating above the pot. Fit a gently irregular
    cap just under the rim and reuse the original soil and gravel UV islands.
    """
    rng = random.Random(802)
    xyz = [(0., 0., .316)]
    uv = [(.715, .885)]
    faces = []
    count = 32
    for ring in range(1, 7):
        radius = .209 * ring / 6
        for i in range(count):
            angle = math.tau * i / count
            x, y = radius * math.cos(angle), radius * math.sin(angle)
            xyz.append((x, y, .316 + rng.uniform(-.002, .002)))
            uv.append((.715 + x * .44, .885 + y * .44))
            j = 1 + (ring - 1) * count + i
            k = 1 + (ring - 1) * count + (i + 1) % count
            faces.append((0, j, k) if ring == 1 else (j - count, j, k, k - count))
    for _ in range(55):
        angle = rng.random() * math.tau
        radius = math.sqrt(rng.random()) * .183
        x, y = radius * math.cos(angle), radius * math.sin(angle)
        size = rng.uniform(.004, .014)
        u, v = rng.choice([(.8, .59), (.66, .7), (.684, .518)])
        start = len(xyz)
        xyz.append((x, y, .316 + size * .72))
        uv.append((u, v))
        for i in range(6):
            a = math.tau * i / 6
            dx, dy = math.cos(a), math.sin(a)
            xyz.append((x + dx * size, y + dy * size * .78, .313))
            uv.append((u + dx * .014, v + dy * .014))
            faces.append((start, start + i + 1, start + (i + 1) % 6 + 1))
    obj.location = (0., 0., 0.)
    obj.data.clear_geometry()
    obj.data.from_pydata(xyz, [], faces)
    layer = obj.data.uv_layers.get(uv_name) or obj.data.uv_layers.new(name=uv_name)
    for loop in obj.data.loops:
        layer.data[loop.index].uv = uv[loop.vertex_index]


def plant():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(fetch()))
    parts = {obj.name.removeprefix(ASSET + "_"): obj for obj in bpy.context.scene.objects}
    soil(parts["dirt"], parts["pot"].data.uv_layers.active.name)
    for key, target in [("leaves", 4300), ("pot", 1550)]:
        obj = parts[key]
        bpy.context.view_layer.objects.active = obj
        # Weld the glTF seam duplicates while preserving UVs on loops.
        mesh = bmesh.new()
        mesh.from_mesh(obj.data)
        bmesh.ops.remove_doubles(mesh, verts=mesh.verts[:], dist=.000001)
        mesh.to_mesh(obj.data)
        mesh.free()
        modifier = obj.modifiers.new("Retain silhouette", "DECIMATE")
        modifier.ratio = min(1., target / len(obj.data.polygons))
        modifier.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        for face in obj.data.polygons:
            face.use_smooth = True

    # Bake translations into a single upright mesh with the pivot at
    # floor level. Keep two materials for separate opaque and cutout passes.
    bpy.context.view_layer.objects.active = parts["pot"]
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = "Arum"
    obj.data.name = "Arum"
    obj.data.validate(verbose=False)
    obj.data.update()
    for mat in obj.data.materials:
        mat.name = mat.name.removeprefix(ASSET + "_")
        mat.use_nodes = False
        mat.diffuse_color = (.3, .15, .09, 1.) if mat.name == "pot" else (.1, .2, .06, 1.)
    print("Arum triangles", len(obj.data.loop_triangles))
    bpy.ops.export_scene.gltf(filepath=str(OUT / "arum.glb"), export_format="GLB",
                              export_animations=False, export_image_format="NONE",
                              export_materials="EXPORT", export_yup=True)
    textures("leaves", 768)
    textures("pot", 512)


OUT.mkdir(parents=True, exist_ok=True)
plant()
