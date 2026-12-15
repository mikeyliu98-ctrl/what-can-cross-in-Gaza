"""Generate the hospital's low-poly orchard and cutout atlas.

Requires Blender 4.3 with NumPy, SciPy and Pillow. Use
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/blender/canopy.py -- /tmp/canopy-source
Input data is cached and verified against Poly Haven's checksums.
"""
import hashlib
import json
import math
from pathlib import Path
import random
import sys
import urllib.request

import bpy
import bmesh
from mathutils import Vector
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance
from scipy.cluster.vq import kmeans2
from scipy.spatial import cKDTree
from scipy.ndimage import find_objects, label

CACHE = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
OUT = Path(__file__).resolve().parents[2] / "models" / "orchard"
TREE = "island_tree_02"
CACHE.mkdir(parents=True, exist_ok=True)
OUT.mkdir(parents=True, exist_ok=True)
rng = random.Random(9846)


def original(asset, key):
    def get(url):
        request = urllib.request.Request(url, headers={"User-Agent": "WhatCanCross/1.8 (plant conversion)"})
        with urllib.request.urlopen(request, timeout=90) as response:
            return response.read()

    metadata = CACHE / (asset + ".json")
    if not metadata.exists():
        metadata.write_bytes(get("https://api.polyhaven.com/files/" + asset))
    files = json.loads(metadata.read_text())
    if key in ("gltf", "bin"):
        info = files["gltf"]["1k"]["gltf"]
        path = CACHE / f"{asset}.{key}"
        if key == "bin":
            info = info["include"][path.name]
    else:
        info = files[key]["1k"]["jpg"]
        path = CACHE / f"{asset}_{key}.jpg"
    if not info["url"].startswith("https://dl.polyhaven.org/"):
        raise ValueError(info["url"])
    if not path.exists():
        path.write_bytes(get(info["url"]))
    if hashlib.md5(path.read_bytes()).hexdigest() != info["md5"]:
        raise ValueError(f"Bad checksum on {path}")
    return path


def source(asset, ranks):
    leaves = "leaves_diff" if asset == TREE else "Diffuse"
    alpha = "leaves_alpha" if asset == TREE else "Alpha"
    page = Image.open(original(asset, leaves)).convert("RGBA")
    mask = Image.open(original(asset, alpha)).convert("L")
    # Select complete UV islands, keeping padding and nearby stems out.
    components = label(np.asarray(mask) > 127)[0]
    sizes = np.bincount(components.ravel())
    order = np.argsort(-sizes[1:]) + 1
    bounds = find_objects(components)
    result = []
    for rank in ranks:
        idx = order[rank]
        y, x = bounds[idx - 1]
        cut = page.crop((x.start, y.start, x.stop, y.stop))
        cut.putalpha(Image.fromarray((components[y, x] == idx).astype("uint8") * 255))
        result.append(cut)
    return result


def stamp(canvas, item, xy, w, h, angle, brightness=1.):
    pic = item.resize((round(w), round(h)), Image.Resampling.LANCZOS)
    pic = ImageEnhance.Brightness(pic).enhance(brightness)
    pic = pic.rotate(-math.degrees(angle), resample=Image.Resampling.BICUBIC, expand=True)
    mid = xy[0] + .42 * h * math.sin(angle), xy[1] - .42 * h * math.cos(angle)
    canvas.alpha_composite(pic, (round(mid[0] - pic.width / 2), round(mid[1] - pic.height / 2)))


def twig(pics, lobes, pairs, height, width):
    canvas = Image.new("RGBA", (512, 512))
    pen = ImageDraw.Draw(canvas)
    for i in range(lobes):
        slope = (i / (lobes - 1) - .5) * 1.22
        base = np.array([256., 505.])
        v = np.array([math.sin(slope), -math.cos(slope)])
        reach = (456 - .7 * height) * (1 - .5 * abs(slope))
        last = base
        for j in range(pairs):
            t = .14 + .85 * j / pairs
            p = base + v * reach * t + np.array([15 * math.sin(t * 5 + slope), 0])
            pen.line((tuple(last), tuple(p)), fill=(92, 81, 49), width=max(1, round(6 * (1 - t))))
            for s in (-1, 1):
                size = rng.uniform(.69, 1.18) * (1 - .22 * t)
                angle = slope + s * rng.uniform(.49, 1.05)
                stamp(canvas, rng.choice(pics), p, width * size, height * size,
                      angle, (.81 + .31 * t) * rng.uniform(.77, 1.33))
            last = p
        stamp(canvas, rng.choice(pics), last, width, height, slope, 1.13)
    return canvas


def sprays():
    olive = source("shrub_02", [1, 2, 3])
    broad = source(TREE, [0, 3, 5, 7])
    vine = source("shrub_01", [1, 2, 3, 7])
    grass = source("grass_bermuda_01", [0, 1, 6, 11])
    bloom = source("flower_gazania", [0])
    atlas = Image.new("RGBA", (2048, 1024))

    def tile(idx, image):
        # A few texels of clear border prevent colour bleeding in the mips.
        atlas.alpha_composite(image.resize((502, 502), Image.Resampling.LANCZOS),
                              (idx % 4 * 512 + 5, idx // 4 * 512 + 5))

    tile(0, twig(olive, 7, 7, 112, 22))
    tile(1, twig(broad, 6, 6, 109, 49))
    tile(2, twig(vine, 5, 4, 117, 84))
    ground = Image.new("RGBA", (512, 512))
    for j in range(14):
        angle = rng.uniform(-.42, .42)
        stamp(ground, rng.choice(grass), (248 + 265 * angle, 472), rng.uniform(147, 247),
              rng.uniform(232, 482), angle, rng.uniform(.89, 1.52))
    tile(3, ground)

    palm = Image.new("RGBA", (512, 512))
    pen = ImageDraw.Draw(palm)
    pen.line((256, 511, 256, 11), fill=(154, 145, 75), width=5)
    for i in range(30):
        t = i / 30
        for side in (-1, 1):
            angle = side * rng.uniform(.98, 1.29)
            length = min(247, 535 * (1 - t)) * (.68 + .47 * math.sin(t * math.pi))
            stamp(palm, rng.choice(olive), (256, 503 - t * 460), rng.uniform(17, 29), length,
                  angle, rng.uniform(.91, 1.47))
    tile(4, palm)
    tile(5, bloom[0])
    fallen = Image.new("RGBA", (512, 512))
    stamp(fallen, broad[2], (256, 450), 321, 459, 0)
    tile(6, fallen)
    tile(7, twig(broad + olive, 5, 6, 97, 33))
    atlas.save(OUT / "sprays.webp", quality=86, method=5)


def trunk():
    # Keep the trunk scan and use the distribution of the 625,401 original
    # foliage vertices to position a much smaller set of bent sprays.
    doc = json.loads(original(TREE, "gltf").read_text())
    data = original(TREE, "bin")
    views = doc["bufferViews"]
    def vertices(n):
        positions = np.fromfile(data, np.float32, count=views[n]["byteLength"] // 4,
                                offset=views[n]["byteOffset"]).reshape(-1, 3)
        return positions[:, (0, 2, 1)] * np.array([1., -1., 1.])

    bark = vertices(0)
    centers, _ = kmeans2(vertices(4)[::31], 49, minit="++", iter=15, seed=1987)
    high = bark[bark[:, 2] > 1.38]
    _, nearest = cKDTree(high).query(centers)
    doc["meshes"][0]["primitives"] = doc["meshes"][0]["primitives"][:1]
    doc["materials"] = [{"name": "Bark"}]
    for key in ("textures", "images", "samplers"):
        doc.pop(key, None)
    export = CACHE / "trunk.gltf"
    export.write_text(json.dumps(doc))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(export))
    obj = bpy.context.active_object
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.00001)
    bm.to_mesh(obj.data)
    bm.free()
    mod = obj.modifiers.new("Retain knotted silhouette", "DECIMATE")
    mod.ratio = 3450 / len(obj.data.polygons)
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True

    sticks = Mesh()
    leaves = Mesh()
    fruits = Mesh()
    for i, center in enumerate(centers):
        a, b = Vector(high[nearest[i]]), Vector(center)
        direction = (b - a).normalized()
        mid = a.lerp(b, .57) + Vector((rng.uniform(-.06,.06), rng.uniform(-.06,.06), .056))
        sticks.bough(a - direction * .057, mid, .033, .018)
        sticks.bough(mid - direction * .022, b, .021, .006)
        for j in range(7):
            angle = j * 2.4 + i
            shoot = Vector((math.cos(angle), math.sin(angle), rng.uniform(-.86, 1.4))).normalized()
            sideways = shoot.cross(Vector((0,0,1))).normalized()
            length = rng.uniform(.52, .87)
            leaves.spray(b, shoot * length, sideways * length * .53, rng.uniform(.02, .16))
        if i % 4 == 1 and center[2] < 2.6:
            point = b + Vector((0, 0, -.25))
            fruits.bough(b, point, .008, .003)
            fruits.orange(point)
    uv_name = obj.data.uv_layers.active.name
    sticks.create("Twigs", obj.data.materials[0], uv_name)
    leaves.create("Leaves", bpy.data.materials.new("Leaves"), uv_name)
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.join()
    obj.name = "Orchard"
    obj.data.name = "Orchard"
    obj.data.validate()
    obj.data.update()
    fruits.create("Citrus", bpy.data.materials.new("Citrus"), uv_name)
    bpy.ops.export_scene.gltf(filepath=str(OUT / "tree.glb"), export_format="GLB",
                              export_animations=False, export_image_format="NONE",
                              export_materials="EXPORT", export_yup=True)
    for key, name, size in [("Diffuse", "bark", 768), ("nor_gl", "bark_nr", 512)]:
        image = Image.open(original(TREE, key))
        image.thumbnail((size, size), Image.Resampling.LANCZOS)
        image.save(OUT / (name + ".webp"), quality=86, method=5)


class Mesh:
    def __init__(self):
        self.xyz = []
        self.uv = []
        self.faces = []

    def create(self, name, material, uv_name):
        data = bpy.data.meshes.new(name)
        data.from_pydata(self.xyz, [], self.faces)
        layer = data.uv_layers.new(name=uv_name)
        for loop in data.loops:
            layer.data[loop.index].uv = self.uv[loop.vertex_index]
        for face in data.polygons:
            face.use_smooth = True
        data.materials.append(material)
        obj = bpy.data.objects.new(name, data)
        bpy.context.scene.collection.objects.link(obj)
        return obj

    def bough(self, a, b, radius, tip):
        axis = (b - a).normalized()
        s = axis.orthogonal().normalized()
        t = axis.cross(s)
        offset = len(self.xyz)
        for j in range(6):
            angle = j * math.tau / 5
            dir = s * math.cos(angle) + t * math.sin(angle)
            self.xyz.extend((a + dir * radius, b + dir * tip))
            self.uv.extend(((.059 + .009*j, .13), (.059 + .009*j, .68)))
            n = offset + 2 * j
            if j:
                self.faces.append((n-2, n, n+1, n-1))

    def spray(self, a, stem, side, droop):
        offset = len(self.xyz)
        for i in range(3):
            t = i * .5
            p = a + stem * t + Vector((0., 0., droop * math.sin(t * math.pi)))
            self.xyz.extend((p - side, p + side))
            self.uv.extend(((0., t), (1., t)))
            n = offset + 2*i
            if i:
                self.faces.append((n-2, n-1, n+1, n))

    def orange(self, p):
        offset = len(self.xyz)
        size = rng.uniform(.049, .062)
        for i in range(5):
            phi = i * math.pi / 4
            for j in range(8):
                r = size * max(.08, math.sin(phi))
                self.xyz.append(p + Vector((r * math.sin(j*math.pi/4), r * math.cos(j*math.pi/4),
                                            size * (math.cos(phi) - 1))))
                self.uv.append((.5, i / 4))
                n = offset + i*8 + j
                m = offset + i*8 + (j+1) % 8
                if i:
                    self.faces.append((n-8, m-8, m, n))


trunk()
sprays()
