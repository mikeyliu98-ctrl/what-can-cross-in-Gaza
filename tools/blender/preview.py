"""Render preview shots of the building kit with Cycles.

    python3 tools/blender/preview.py OUTDIR [street|war|pieces]

Assembles a short street of kit buildings the same way the game does (bays
along each wall, floor by floor, shops at street level, parapets and roof
equipment) and renders it in morning light.
"""
import math
import os
import random
import sys

import bpy  # noqa: F401  (first, for bmesh and mathutils)
from mathutils import Euler, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402

TONES = [(0.86, 0.78, 0.64), (0.9, 0.84, 0.72), (0.74, 0.7, 0.62), (0.88, 0.76, 0.64), (0.72, 0.74, 0.7), (0.92, 0.88, 0.8)]


def library():
    objs = kit.build()
    lib = {}
    for o in objs:
        lib[o.name[4:]] = o
        o.hide_render = True
        o.hide_viewport = True
    return lib


def place(lib, name, loc, yaw=0.0, sx=1.0, tone=None):
    src = lib[name]
    ob = bpy.data.objects.new(name, src.data)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = Euler((0, 0, yaw))
    ob.scale = (sx, 1, 1)
    if tone is not None:
        ob.color = (*tone, 1)
    return ob


def tinted_materials():
    """Let each building carry its own render colour through the object
    colour, as MultiMesh instance colours do in the game."""
    for name in ("plaster", "stone"):
        m = kit.MATERIALS.get(name)
        if not m:
            continue
        nt = m.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        info = nt.nodes.new("ShaderNodeObjectInfo")
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 3.0
        noise.inputs["Detail"].default_value = 8.0
        ramp = nt.nodes.new("ShaderNodeMapRange")
        ramp.inputs["To Min"].default_value = 0.82
        ramp.inputs["To Max"].default_value = 1.05
        nt.links.new(noise.outputs["Fac"], ramp.inputs["Value"])
        mul = nt.nodes.new("ShaderNodeMix")
        mul.data_type = "RGBA"
        mul.blend_type = "MULTIPLY"
        mul.inputs["Factor"].default_value = 1.0
        base = (0.95, 0.93, 0.9, 1) if name == "plaster" else (0.95, 0.85, 0.7, 1)
        mul.inputs["A"].default_value = base
        nt.links.new(info.outputs["Color"], mul.inputs["B"])
        nt.links.new(mul.outputs["Result"], mix.inputs["A"])
        nt.links.new(ramp.outputs["Result"], mix.inputs["B"])
        nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.15
        n2 = nt.nodes.new("ShaderNodeTexNoise")
        n2.inputs["Scale"].default_value = 40.0
        nt.links.new(n2.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])


def soot_preview():
    """Fade the soot planes upward as the game's kit_soot shader does."""
    m = kit.MATERIALS.get("soot")
    if not m:
        return
    nt = m.node_tree
    out = nt.nodes["Material Output"]
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tex.outputs["UV"], sep.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeMapRange")
    ramp.inputs["From Min"].default_value = 0.0
    ramp.inputs["From Max"].default_value = 1.0
    ramp.inputs["To Min"].default_value = 0.85
    ramp.inputs["To Max"].default_value = 0.0
    nt.links.new(sep.outputs["Y"], ramp.inputs["Value"])
    clear = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(ramp.outputs["Result"], mix.inputs["Fac"])
    nt.links.new(clear.outputs[0], mix.inputs[1])
    nt.links.new(bsdf.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])


UPPER = ["win_shutter", "win_shutter_low", "win_grille", "win_framed", "balcony_parapet", "balcony_rail", "balcony_enclosed", "plain"]
UPPER_STONE = ["win_stone", "balcony_stone", "plain_stone", "win_stone"]
GROUND = ["shop_open", "shop_closed", "shop_open", "ground_window"]


def building(lib, origin, width_bays, floors, rnd, war=False, stone=False, depth_bays=3):
    """A rectangular block: front facade facing -Y, side walls, roof."""
    tone = rnd.choice(TONES)
    ox, oy = origin
    walls = [  # start, direction, bays, outward yaw
        (Vector((ox, oy, 0)), Vector((1, 0, 0)), width_bays, 0.0),
        (Vector((ox + width_bays * kit.W, oy, 0)), Vector((0, 1, 0)), depth_bays, math.pi / 2),
        (Vector((ox + width_bays * kit.W, oy + depth_bays * kit.W, 0)), Vector((-1, 0, 0)), width_bays, math.pi),
        (Vector((ox, oy + depth_bays * kit.W, 0)), Vector((0, -1, 0)), depth_bays, -math.pi / 2),
    ]
    pattern = rnd.sample(UPPER_STONE if stone else UPPER, 3)
    for wi, (start, d, bays, yaw) in enumerate(walls):
        entry = bays // 2
        for f in range(floors):
            for b in range(bays):
                p = start + d * kit.W * (b + 0.5) + Vector((0, 0, f * kit.H))
                if f == 0:
                    name = "entrance" if (wi == 0 and b == entry) else (GROUND[(b + wi) % 4] if wi == 0 else "ground_window")
                else:
                    name = pattern[(b + (f % 2)) % 3] if wi == 0 else ("plain_stone" if stone else "plain") if b % 2 else pattern[0]
                if war:
                    roll = rnd.random()
                    if f == 0 and name.startswith("shop") and roll < 0.6:
                        name = "war_shop"
                    elif f > 0 and roll < 0.45:
                        name = rnd.choice(["war_window", "war_window_b", "war_hole", "war_balcony"] if name.startswith("balcony") else ["war_window", "war_window_b", "war_hole"])
                place(lib, name, p, yaw, tone=tone)
            corner = start + Vector((0, 0, f * kit.H))
            place(lib, "pier", corner, yaw + math.pi / 4, tone=tone)
        for b in range(bays):
            p = start + d * kit.W * (b + 0.5) + Vector((0, 0, floors * kit.H))
            place(lib, "parapet", p, yaw, tone=tone)
    # Roof slab.
    bpy.ops.mesh.primitive_cube_add(size=1)
    roof = bpy.context.active_object
    roof.scale = (width_bays * kit.W, depth_bays * kit.W, 0.2)
    roof.location = (ox + width_bays * kit.W / 2, oy + depth_bays * kit.W / 2, floors * kit.H - 0.1)
    roof.data.materials.append(kit.material("concrete"))
    top = floors * kit.H
    cx, cy = ox + width_bays * kit.W / 2, oy + depth_bays * kit.W / 2
    place(lib, "tanks_3", (cx - 1.5, cy + 2.0, top), 0.0)
    place(lib, "tanks_1", (cx + 2.8, cy - 1.8, top), math.pi / 2)
    place(lib, "solar_heater", (cx + 2.2, cy + 2.6, top), 0.0)
    if rnd.random() < 0.7:
        place(lib, "dish", (cx - 3.5, cy - 1.0, top), rnd.uniform(-1, 1))
    place(lib, "stair_hut", (cx - 2.5, cy - 1.0, top), 0.0, tone=tone)
    if rnd.random() < 0.6 or war:
        for (x, y) in ((ox + 0.4, oy + 0.4), (ox + width_bays * kit.W - 0.4, oy + 0.4)):
            place(lib, "rebar", (x, y, top), rnd.uniform(0, 3))


def street_ground(length=60):
    bpy.ops.mesh.primitive_plane_add(size=1)
    road = bpy.context.active_object
    road.scale = (length * 2, 60, 1)
    road.location = (length / 2, -15, -0.15)
    m = bpy.data.materials.new("asphalt")
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.24, 0.23, 0.22, 1)
    b.inputs["Roughness"].default_value = 0.95
    road.data.materials.append(m)
    bpy.ops.mesh.primitive_cube_add(size=1)
    walk = bpy.context.active_object
    walk.scale = (length * 2, 3.2, 0.15)
    walk.location = (length / 2, -1.6, -0.075)
    m2 = bpy.data.materials.new("pavement")
    m2.use_nodes = True
    b2 = m2.node_tree.nodes["Principled BSDF"]
    b2.inputs["Base Color"].default_value = (0.55, 0.52, 0.47, 1)
    b2.inputs["Roughness"].default_value = 0.9
    walk.data.materials.append(m2)


def lighting(time="morning"):
    scene = bpy.context.scene
    world = bpy.data.worlds.new("sky")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes["Background"]
    sky = nt.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = "NISHITA"
    except TypeError:
        pass
    sky.sun_elevation = math.radians(28 if time == "morning" else 9)
    sky.sun_rotation = math.radians(115)
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.35
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 4.2
    sun.angle = math.radians(0.8)
    sun.color = (1.0, 0.93, 0.82)
    so = bpy.data.objects.new("sun", sun)
    scene.collection.objects.link(so)
    so.rotation_euler = Euler((math.radians(62), 0, math.radians(-30)))


def camera(loc, target, lens=26):
    cam = bpy.data.cameras.new("cam")
    cam.lens = lens
    co = bpy.data.objects.new("cam", cam)
    bpy.context.scene.collection.objects.link(co)
    co.location = loc
    co.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = co
    return co


def render(path, samples=48, res=(1280, 800)):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except TypeError:
        pass
    scene.view_settings.exposure = -1.6
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def street_scene(war=False):
    lib = library()
    tinted_materials()
    soot_preview()
    rnd = random.Random(11 if not war else 12)
    x = 0.0
    for i, (bays, floors, stone) in enumerate(((4, 5, False), (3, 4, True), (5, 6, False), (3, 3, False), (4, 7, True))):
        building(lib, (x, 0.0), bays, floors, rnd, war=war, stone=stone)
        x += bays * kit.W + 0.05
    street_ground(x)
    lighting()
    camera((x * 0.18, -16.0, 1.7), (x * 0.55, 4.0, 7.5), lens=22)


def pieces_scene():
    lib = library()
    tinted_materials()
    soot_preview()
    names = ["win_shutter", "win_grille", "balcony_parapet", "balcony_rail", "balcony_enclosed", "win_stone",
             "shop_open", "shop_closed", "entrance", "ground_window", "plain", "balcony_stone",
             "war_window", "war_hole", "war_balcony", "war_shop", "tanks_3", "solar_heater", "rebar", "dish"]
    for i, n in enumerate(names):
        col, row = i % 6, i // 6
        z = 0 if not n.startswith(("tanks", "solar", "rebar", "dish")) else 0
        place(lib, n, (col * 4.0, row * 0.0 + 0, -row * 4.0 + z), 0, tone=TONES[i % len(TONES)])
    lighting()
    camera((10.0, -24.0, -4.5), (10.0, 0.0, -4.5), lens=36)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out = argv[0]
    what = argv[1] if len(argv) > 1 else "street"
    samples = int(argv[2]) if len(argv) > 2 else 48
    if what == "pieces":
        pieces_scene()
    else:
        street_scene(war=(what == "war"))
    render(os.path.join(out, what + ".png"), samples)
