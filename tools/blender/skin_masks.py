"""Skin masks for the game's body shader, on MakeHuman's UV layout.

    python3 tools/blender/skin_masks.py [OUT.png]      # with `pip install bpy`

Red: lips. Green: eyelids. Blue: finger and toe nails. Alpha: eyebrows.
Lips, lids and nails are MPFB's CC0 masks; the brows are drawn here on the
woman's head and rasterised into UV space, so every body (all share the
layout) gets them.
"""
import math
import os
import sys

import bpy  # noqa: F401  (first, for mathutils)
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import people  # noqa: E402

SIZE = 1024


def mpfb_mask(name):
    _, _, ls = people.mpfb()
    path = os.path.join(os.path.dirname(ls.get_mpfb_data("targets")), "textures", name)
    return np.asarray(Image.open(path).convert("L").resize((SIZE, SIZE), Image.LANCZOS), dtype=np.float32) / 255.0


def brow_weight(p, eyes):
    w = 0.0
    for e, s in eyes:
        dx = (p.x - e.x) * s
        if p.y > e.y + 0.012 or not -0.02 < dx < 0.032:
            continue
        # An arch over the eye, heavier towards the nose.
        centre = e.z + 0.021 + 0.006 * math.sin(math.pi * (dx + 0.02) / 0.052) - 0.004 * max(0.0, dx - 0.02) / 0.012
        half = 0.0042 - 0.0022 * max(0.0, (dx + 0.02) / 0.052)
        d = abs(p.z - centre) / half
        taper = people.smoothstep(-0.02, -0.014, dx) * people.smoothstep(0.032, 0.022, dx)
        w = max(w, people.smoothstep(1.25, 0.6, d) * taper)
    return w


def brows():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body = people.Body("woman", people.BODIES["woman"])
    eyes = [(body.joint("l-eye"), 1), (body.joint("r-eye"), -1)]
    me = body.mesh.data
    mw = body.mesh.matrix_world
    weight = [brow_weight(mw @ v.co, eyes) for v in me.vertices]
    uv = me.uv_layers.active.data
    img = np.zeros((SIZE, SIZE), dtype=np.float32)
    for poly in me.polygons:
        ws = [weight[me.loops[i].vertex_index] for i in poly.loop_indices]
        if max(ws) <= 0.0:
            continue
        pts = [(uv[i].uv.x * SIZE, (1.0 - uv[i].uv.y) * SIZE) for i in poly.loop_indices]
        for k in range(1, len(pts) - 1):
            tri = (pts[0], pts[k], pts[k + 1])
            tw = (ws[0], ws[k], ws[k + 1])
            xs = [t[0] for t in tri]
            ys = [t[1] for t in tri]
            (x0, y0), (x1, y1), (x2, y2) = tri
            den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
            if abs(den) < 1e-9:
                continue
            for py in range(int(min(ys)), int(max(ys)) + 2):
                for px in range(int(min(xs)), int(max(xs)) + 2):
                    cx, cy = px + 0.5, py + 0.5
                    a = ((y1 - y2) * (cx - x2) + (x2 - x1) * (cy - y2)) / den
                    b = ((y2 - y0) * (cx - x2) + (x0 - x2) * (cy - y2)) / den
                    c = 1 - a - b
                    if min(a, b, c) < -0.02 or not (0 <= px < SIZE and 0 <= py < SIZE):
                        continue
                    img[py, px] = max(img[py, px], a * tw[0] + b * tw[1] + c * tw[2])
    # Hair-like breakup along the brow.
    rng = np.random.default_rng(7)
    grain = rng.random((SIZE, SIZE)).astype(np.float32)
    return np.clip(img * (0.75 + 0.5 * grain), 0, 1)


def build(out):
    a = brows()
    r = mpfb_mask("mpfb_lips.jpg")
    g = mpfb_mask("mpfb_eyelids.jpg")
    b = np.maximum(mpfb_mask("mpfb_fingernails.jpg"), mpfb_mask("mpfb_toenails.jpg"))
    rgba = (np.stack([r, g, b, a], axis=-1) * 255).astype(np.uint8)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    Image.fromarray(rgba, "RGBA").save(out)
    return out


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    print(build(argv[0] if argv else os.path.join(people.ROOT, "textures", "people", "skin_masks.png")))
