"""Public-room furnishings for the fictional Al-Ahli visit.

Rebuild the GLB with Blender 4.3 or later:

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/clinic_fittings.py

One mesh per furniture group. The shader reads raw sRGB from vertex colours,
the material ID from UV.x and offline local visibility from UV.y. Model
dimensions and coordinates are given in metres, with Y up and +Z forward.
"""

from math import cos, pi, sin, sqrt, tau
from pathlib import Path
from random import Random

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

OUT = Path(__file__).resolve().parents[2] / "models/hospital/clinic_fittings.glb"
PAINT, WOOD, METAL, GLASS, FABRIC, LIGHT, STONE, RUBBER, PAPER, LCD = range(10)
INK = "233338"
BLACK = "20272b"
TIRE = "343332"
TEAL = "275e5a"
LAGUNA = "377572"
SAGE = "8caba0"
MILK = "e3dfd2"
CHALK = "f4f2e7"
STEEL = "b4beb7"
OAK = "cb9569"
OLD_OAK = "9b603a"
GOLD = "c29958"
NAVY = "394e5b"
RED = "b6574b"
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
I = Matrix.Identity(3)
rng = Random(82)
vertices, indices, info = [], [], []


def turn(theta, axis="Y"):
    return Matrix.Rotation(theta, 3, axis)


def emit(points, rings, tint, material, bevel=0.0, smooth=False):
    base = len(vertices)
    rgb = tuple(v / 255 for v in bytes.fromhex(tint))
    for x, y, z in points:
        vertices.append((x, -z, y))
        info.append((rgb, material, bevel, smooth))
    for ring in rings:
        indices.append(tuple(base + i for i in ring))


def box(p, d, tint, material=PAINT, r=0.0, orient=I):
    a, b, c = orient.col[0] * d[0] * 0.5, orient.col[1] * d[1] * 0.5, orient.col[2] * d[2] * 0.5
    p = Vector(p)
    points = [
        p - a - b - c,
        p + a - b - c,
        p + a + b - c,
        p - a + b - c,
        p - a - b + c,
        p + a - b + c,
        p + a + b + c,
        p - a + b + c,
    ]
    emit(
        points,
        [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)],
        tint,
        material,
        min(r, min(d) * 0.435),
    )


def loft(sections, tint, material, cap=True, smooth=True):
    points = []
    faces = []
    n = len(sections[0])
    if cap:
        faces.append(list(reversed(range(n))))
        faces.append(list(range(n * (len(sections) - 1), n * len(sections))))
    for sec in sections:
        if points:
            for j in range(n):
                b = len(points) + j
                k = len(points) + (j + 1) % n
                faces.append((b - n, k - n, k, b))
        points.extend(sec)
    emit(points, faces, tint, material, 0.0, smooth)


def pipe(path, r, tint=STEEL, mat=METAL, n=7, cap=True):
    pts = list(map(Vector, path))
    profile = []
    u = X
    for j, p in enumerate(pts):
        tangent = (pts[min(len(pts) - 1, j + 1)] - pts[max(0, j - 1)]).normalized()
        if abs(tangent.dot(u)) > 0.95:
            u = Y if abs(tangent.y) < 0.98 else Z
        u = (u - tangent * tangent.dot(u)).normalized()
        v = tangent.cross(u)
        radius = r[j] if isinstance(r, list) else r
        profile.append([p + radius * (u * cos(i * tau / n) + v * sin(i * tau / n)) for i in range(n)])
    loft(profile, tint, mat, cap)


def rod(p, q, r, tint=STEEL, mat=METAL, n=10):
    pipe([p, q], r, tint, mat, n)


def stud(p, r, n=Z, tint=STEEL):
    rod(p - n * r * 0.62, p + n * r * 0.21, r, tint, METAL, 8)


def panel(p, width, depth, radius, profile, tint, mat):
    """Rounded counter with independent profiles for its stone and veneer."""
    points = []
    for h, delta in profile:
        ring = []
        for i in range(4):
            a = pi * 0.5 * i
            centre = Vector(
                (
                    (-1 if i in (0, 3) else 1) * (width * 0.5 - radius),
                    h,
                    (-1 if i < 2 else 1) * (depth * 0.5 - radius),
                )
            )
            for j in range(6):
                theta = a + j * pi * 0.1
                ring.append(p + centre - (X * cos(theta) + Z * sin(theta)) * (radius + delta))
        points.append(list(reversed(ring)))
    loft(points, tint, mat)


def tubes(p, control, r, tint=BLACK, mat=RUBBER, n=6):
    """Cubic Bezier cable routed with two control points per segment."""
    points = []
    for i in range(0, len(control) - 1, 3):
        a, b, c, d = map(Vector, control[i : i + 4])
        for j in range(8):
            t = j / 8
            points.append(p + a * (1 - t) ** 3 + 3 * b * t * (1 - t) ** 2 + 3 * c * t * t * (1 - t) + d * t**3)
    pipe(points + [p + d], r, tint, mat, n)


def batch(name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], indices)
    assert not mesh.validate(), name
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    for poly in mesh.polygons:
        poly.use_smooth = info[poly.vertices[0]][3]
    attr = mesh.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="POINT")
    for item, (rgb, _, _, _) in zip(attr.data, info):
        item.color = (*rgb, 1.0)
    weights = mesh.attributes.new("bevel_weight_edge", "FLOAT", "EDGE")
    for e in mesh.edges:
        weights.data[e.index].value = info[e.vertices[0]][2] / 0.04
    uv = mesh.uv_layers.new(name="Surface")
    for loop in mesh.loops:
        uv.data[loop.index].uv = (info[loop.vertex_index][1], 0.0)
    bevel = ob.modifiers.new("Edge roll", "BEVEL")
    bevel.width = 0.04
    bevel.segments = 2
    bevel.limit_method = "WEIGHT"
    bevel.use_clamp_overlap = False
    bevel.harden_normals = True
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    mesh = ob.data
    # Contact in creases, cable bends and the spaces between pages.
    # Trace locally in Blender once. This lets the GPU shade the objects
    # on machines that have screen-space ambient occlusion switched off.
    tree = BVHTree.FromPolygons([v.co for v in mesh.vertices], [tuple(p.vertices) for p in mesh.polygons])
    rays = []
    for i in range(32):
        theta = 2.39996323 * i
        z = (i + 0.5) / 16.0 - 1.0
        rays.append(Vector((sqrt(1 - z * z) * cos(theta), sqrt(1 - z * z) * sin(theta), z)))
    ao = {}
    uv = mesh.uv_layers[0]
    for loop in mesh.loops:
        v = mesh.vertices[loop.vertex_index]
        if v.index not in ao:
            occ = 0.0
            p = v.co + v.normal * 0.00072
            for ray in rays:
                facing = ray.dot(v.normal)
                if facing < 0.02:
                    continue
                hit = tree.ray_cast(p, ray, 0.35)[3]
                if hit is not None:
                    occ += facing * (1.0 - hit / 0.35) ** 1.5
            ao[v.index] = min(0.88, occ / 8.0)
        uv.data[loop.index].uv.y = ao[v.index]
    print(name, len(mesh.vertices), "vertices")
    vertices.clear()
    indices.clear()
    info.clear()


def workstation(at):
    """A modest older LCD and keyboard, vents on the back facing visitors."""
    box(at + Y * 0.013, (0.342, 0.026, 0.188), INK, r=0.012)
    box(at + Y * 0.144, (0.082, 0.27, 0.055), BLACK, r=0.014)
    t = at + Y * 0.348 - Y * 0.003
    tilt = turn(0.088, "X")

    def detail(x, y, z, w, h, d, c, mat=PAINT, r=0.0):
        box(t + tilt @ Vector((x, y, z)), (w, h, d), c, mat, r, tilt)

    detail(0, 0, 0, 0.512, 0.317, 0.045, BLACK, r=0.009)
    detail(0, 0.006, -0.022, 0.484, 0.269, 0.006, "1e414a", GLASS, 0.003)
    detail(0, -0.099, -0.026, 0.452, 0.009, 0.001, "477d87", LIGHT)
    for k in range(7):
        detail(-0.064, 0.117 - k * 0.026, -0.026, 0.23 + 0.064 * cos(k * 8), 0.007, 0.001, "78a0a4")
    detail(0, 0, 0.035, 0.28, 0.211, 0.052, INK, r=0.018)
    detail(0, -0.054, 0.058, 0.099, 0.108, 0.027, BLACK, r=0.008)
    for s in [-1, 1]:
        for i in range(13):
            detail(s * 0.194, -0.068 + i * 0.012, 0.023, 0.078, 0.005, 0.004, "101517")
        detail(s * 0.197, 0.119, 0.024, 0.021, 0.005, 0.005, STEEL, METAL)
    detail(0, 0.058, 0.061, 0.14, 0.026, 0.003, "b0b1a2", METAL)
    detail(0, 0.057, 0.063, 0.098, 0.006, 0.003, NAVY)
    rod(at + Y * 0.057 + Z * 0.069, at + Y * 0.311 + Z * 0.069, 0.024, STEEL, METAL)
    for s in [-1, 1]:
        tubes(
            at,
            [
                (0.08 * s, 0.274, 0.05),
                (0.19 * s, 0.243, 0.097),
                (0.1 * s, 0.01, 0.101),
                (0.242 * s, 0.004, 0.094),
                (0.29 * s, 0.003, 0.085),
                (0.261 * s, 0.005, -0.169),
                (0.19 * s, 0.013, -0.179),
            ],
            0.0038,
        )
    k = at - Z * 0.248
    box(k + Y * 0.016, (0.427, 0.026, 0.142), BLACK, r=0.008)
    for i in range(5):
        for j in range(18):
            if i == 4 and j in range(4, 10):
                continue
            box(k + Vector(((j - 8.5) * 0.0223, 0.032, 0.054 - i * 0.026)), (0.0194, 0.011, 0.023), INK)
    box(k + Vector((-0.045, 0.032, -0.05)), (0.126, 0.012, 0.022), INK)
    m = k - X * 0.291
    box(m + Y * 0.004, (0.13, 0.008, 0.159), NAVY, FABRIC, 0.003)
    box(m + Y * 0.026, (0.073, 0.04, 0.113), BLACK, r=0.019)
    box(m + Y * 0.048 + Z * 0.018, (0.008, 0.007, 0.038), STEEL, METAL, 0.003)


def phone(at):
    """Pushbutton desk phone with a curled cord, handset and number slip."""
    rot = turn(-0.21)

    def part(offset, size, c=INK, mat=PAINT, r=0.0):
        box(at + rot @ Vector(offset), size, c, mat, r, rot)

    part((0, 0.026, 0), (0.239, 0.047, 0.224), BLACK, r=0.014)
    part((-0.034, 0.055, 0.052), (0.118, 0.027, 0.059), MILK, r=0.005)
    part((-0.034, 0.07, 0.052), (0.106, 0.003, 0.044), "465a57", GLASS)
    for i in range(4):
        for j in range(3):
            part((-0.069 + 0.034 * j, 0.056, -0.081 + i * 0.026), (0.029, 0.013, 0.018), MILK, PAINT, 0.003)
        part((0.013, 0.051, -0.082 + i * 0.026), (0.016, 0.01, 0.018), RED if i == 0 else TEAL)
    part((0.068, 0.094, 0), (0.046, 0.032, 0.201), BLACK, r=0.014)
    for s in [-1, 1]:
        part((0.068, 0.073, 0.088 * s), (0.068, 0.063, 0.068), TIRE, r=0.022)
        part((0.067, 0.105, 0.088 * s), (0.059, 0.021, 0.064), BLACK, r=0.008)
    coils = []
    for j in range(68):
        angle = j * tau / 5
        t = j / 67.0
        coils.append(
            at
            + rot
            @ Vector(
                (
                    0.075 + 0.013 * cos(angle) - 0.158 * t,
                    0.019 + 0.011 * sin(angle),
                    -0.138 - 0.014 * sin(pi * t),
                )
            )
        )
    pipe(
        [at + rot @ Vector((0.071, 0.079, -0.09))] + coils + [at + rot @ Vector((-0.082, 0.027, -0.105))],
        0.0023,
        BLACK,
        RUBBER,
        4,
    )


def binders(p, n):
    for j in range(n):
        base = p + X * (0.069 * j)
        h = rng.uniform(0.282, 0.307)
        tint = rng.choice([TEAL, NAVY, RED, OAK, SAGE])
        box(base + Y * h * 0.5, (0.063, h, 0.206), tint, r=0.003)
        box(base + Y * h * 0.65 + Z * 0.104, (0.047, 0.096, 0.003), MILK, PAPER)
        for k in range(3):
            box(base + Y * (h * 0.65 + 0.027 - k * 0.009) + Z * 0.106, (0.036, 0.003, 0.002), NAVY)
        stud(base + Y * 0.064 + Z * 0.104, 0.012)
        stud(base + Y * 0.064 + Z * 0.108, 0.008, Z, BLACK)


def reception():
    base = Vector((0, 0, 0))
    panel(base, 4.02, 0.939, 0.16, [(0.015, -0.01), (0.052, 0.0), (0.163, 0.0)], INK, PAINT)
    panel(base, 4.124, 1.0, 0.181, [(0.125, -0.038), (0.143, 0.0), (0.924, 0.0), (0.941, -0.012)], TEAL, PAINT)
    for y in [0.152, 0.878]:
        panel(
            base,
            4.15,
            1.024,
            0.185,
            [(y, -0.009), (y + 0.006, 0.0), (y + 0.021, 0.0), (y + 0.024, -0.009)],
            GOLD,
            METAL,
        )
    panel(base, 4.24, 1.078, 0.207, [(0.925, -0.008), (0.939, 0.0), (0.964, 0.0)], OLD_OAK, WOOD)
    panel(
        base, 4.324, 1.14, 0.238, [(0.951, -0.012), (0.958, 0.0), (1.026, 0.0), (1.04, -0.013)], "cec3ad", STONE
    )
    # Fluted walnut apron set away from a dark kickboard.
    for i in range(-19, 20):
        x = i * 0.094
        box((x, 0.51, 0.504), (0.073, 0.709, 0.043), rng.choice([OAK, "b5805a", "b57b51"]), WOOD, 0.006)
    for s in [-1, 1]:
        for j in range(7):
            box((2.069 * s, 0.51, (j - 3) * 0.094), (0.048, 0.708, 0.073), OAK, WOOD, 0.006)
    # Four round standoffs carry a teal enamel plate just off the apron.
    box((0, 0.529, 0.555), (1.744, 0.501, 0.047), GOLD, METAL, 0.017)
    box((0, 0.529, 0.581), (1.717, 0.47, 0.013), TEAL, PAINT, 0.005)
    for s in [-1, 1]:
        for t in [-1, 1]:
            stud(Vector((s * 0.786, 0.529 + t * 0.178, 0.59)), 0.014, Z, GOLD)
    workstation(Vector((-1.368, 1.04, -0.02)))
    phone(Vector((0.879, 1.04, -0.116)))
    # Corner tray of documents under the pen pot.
    for j in range(3):
        p = Vector((1.355, 1.062 + j * 0.064, -0.017))
        box(p, (0.33, 0.012, 0.355), INK, METAL, 0.004)
        for s in [-1, 1]:
            box(p + X * s * 0.159 + Y * 0.026, (0.006, 0.052, 0.354), NAVY, METAL, 0.002)
        for k in range(3):
            box(
                p + Vector((0.005 * cos(k), 0.015 + k * 0.011, 0.016 * sin(k))),
                (0.242, 0.01, 0.295),
                MILK if k < 2 else [SAGE, MILK, "cead7d"][j],
                PAPER,
                0.002,
                turn(0.026 * sin(k + j)),
            )
    # Cabinet behind Rania.
    base = Vector((-0.4, 0, -2.65))
    box(base + Y * 0.066, (3.24, 0.112, 0.51), INK, r=0.01)
    box(base + Y * 0.632, (3.4, 1.08, 0.61), OLD_OAK, WOOD, 0.019)
    box(base + Y * 1.193, (3.46, 0.078, 0.657), OAK, WOOD, 0.011)
    for i in range(6):
        for j in range(3):
            p = base + Vector(((i - 2.5) * 0.547, 0.282 + j * 0.343, 0.313))
            box(p, (0.536, 0.332, 0.048), MILK, PAINT, 0.008)
            box(p + Y * 0.012 + Z * 0.026, (0.142, 0.054, 0.009), STEEL, METAL, 0.003)
            box(p + Y * 0.012 + Z * 0.032, (0.132, 0.044, 0.004), "e2d4b8", PAPER)
            box(p + Y * 0.013 + Z * 0.035, (0.075, 0.008, 0.002), NAVY)
            for s in [-1, 1]:
                rod(
                    p + Vector((s * 0.071, 0.099, 0.024)),
                    p + Vector((s * 0.071, 0.099, 0.069)),
                    0.006,
                    STEEL,
                    METAL,
                    6,
                )
            rod(p + Vector((-0.088, 0.099, 0.069)), p + Vector((0.088, 0.099, 0.069)), 0.008)
    binders(base + Vector((-1.52, 1.232, 0.0)), 8)
    binders(base + Vector((1.079, 1.232, 0.0)), 7)
    paperwork()
    batch("Desk")


def lobby():
    """Ventilated formed shell bench with wraparound rails and vinyl seat pads."""
    box((0.076, 0.318, 0.0), (0.094, 0.074, 2.904), INK, METAL, 0.009)
    for s in [-1, 1]:
        z = 1.12 * s
        pipe(
            [(-0.326, 0.054, z), (-0.21, 0.055, z), (0.032, 0.086, z), (0.284, 0.055, z), (0.341, 0.051, z)],
            [0.019, 0.029, 0.041, 0.027, 0.02],
            STEEL,
            METAL,
            8,
        )
        pipe([(0.015, 0.091, z), (0.031, 0.158, z), (0.089, 0.291, z)], [0.043, 0.038, 0.058], STEEL, METAL, 8)
        for x in [-0.301, 0.308]:
            rod((x, 0.004, z), (x, 0.042, z), 0.045, TIRE, RUBBER)
    # A bent sheet taken through tangent points, including a radiused lip.
    section = [
        (-0.298, 0.354),
        (-0.319, 0.379),
        (-0.32, 0.407),
        (-0.299, 0.422),
        (0.127, 0.416),
        (0.172, 0.431),
        (0.198, 0.461),
        (0.213, 0.503),
        (0.286, 0.942),
        (0.302, 0.962),
        (0.323, 0.958),
        (0.341, 0.939),
        (0.254, 0.49),
        (0.234, 0.436),
        (0.186, 0.387),
        (0.144, 0.373),
    ]
    for j in range(4):
        z = 0.75 * (j - 1.5)
        loft([[(x, y, z + side) for x, y in reversed(section)] for side in [-0.317, 0.317]], STEEL, METAL)
        tint = TEAL if j != 1 else NAVY
        box((-0.049, 0.43, z), (0.492, 0.062, 0.609), tint, FABRIC, 0.027, turn(-0.012, "Z"))
        box((0.222, 0.722, z), (0.069, 0.439, 0.593), tint, FABRIC, 0.029, turn(-0.164, "Z"))
        for side in [-1, 1]:
            stud(Vector((0.206, 0.892, z + 0.262 * side)), 0.007, -X)
            rod((0.27, 0.949, z + 0.257 * side), (0.338, 0.942, z + 0.257 * side), 0.006, STEEL)
    for j in range(5):
        z = (j - 2) * 0.738
        pipe(
            [
                (0.092, 0.305, z),
                (0.068, 0.381, z),
                (-0.137, 0.542, z),
                (-0.148, 0.604, z),
                (-0.136, 0.632, z),
                (-0.105, 0.651, z),
                (0.129, 0.651, z),
                (0.184, 0.633, z),
                (0.219, 0.578, z),
                (0.274, 0.316, z),
                (0.091, 0.316, z),
            ],
            0.017,
            STEEL,
            METAL,
            8,
        )
        box((0.023, 0.668, z), (0.338, 0.042, 0.054), TIRE, RUBBER, 0.017)
    batch("Waiting")


def gallery():
    """High-backed waiting sofa with independent upholstered cushions."""
    for side in [-1, 1]:
        for other in [-1, 1]:
            x = side * 1.53
            z = other * 0.229
            rod((x, 0.017, z), (x, 0.276, z), 0.042, OLD_OAK, WOOD, 8)
            rod((x, 0.0, z), (x, 0.044, z), 0.047, TIRE, RUBBER, 8)
        box((x, 0.534, -0.296), (0.082, 0.831, 0.071), OLD_OAK, WOOD, 0.012)
        box((side * 1.694, 0.621, -0.006), (0.085, 0.061, 0.649), OLD_OAK, WOOD, 0.019)
        box((side * 1.694, 0.464, 0.233), (0.065, 0.297, 0.057), OLD_OAK, WOOD, 0.011)
    box((0.0, 0.291, 0.0), (3.522, 0.116, 0.642), OLD_OAK, WOOD, 0.024)
    box((0.0, 0.69, -0.287), (3.482, 0.661, 0.094), OLD_OAK, WOOD, 0.023)
    for k in range(5):
        x = (k - 2) * 0.656
        tint = "33625c" if k % 2 else "2c5757"
        box((x, 0.412, 0.046), (0.641, 0.139, 0.582), tint, FABRIC, 0.047)
        box((x, 0.718, -0.2), (0.642, 0.528, 0.147), tint, FABRIC, 0.051, turn(-0.077, "X"))
        for s in [-1, 1]:
            stud(Vector((x + s * 0.119, 0.746, -0.123)), 0.014, Z, tint)
        pipe(
            [
                (x - 0.31, 0.418, 0.28),
                (x - 0.306, 0.418, 0.321),
                (x - 0.285, 0.418, 0.335),
                (x + 0.285, 0.418, 0.335),
                (x + 0.306, 0.418, 0.321),
                (x + 0.31, 0.418, 0.28),
            ],
            0.004,
            SAGE,
            FABRIC,
            5,
        )
    batch("Gallery")


def paperwork():
    # A register, carbon copies and a short yellow pencil.
    base = Vector((0.4, 1.049, 0.16))
    box(base, (0.406, 0.016, 0.329), OLD_OAK, WOOD, 0.004, turn(0.118))
    box(base + Y * 0.013, (0.365, 0.012, 0.305), MILK, PAPER, 0.003, turn(0.118))
    box(base + Z * 0.153 + Y * 0.027, (0.144, 0.019, 0.016), STEEL, METAL, 0.006, turn(0.118))
    for j in range(8):
        box(
            base + turn(0.118) @ Vector((0, 0.02, -0.102 + j * 0.029)),
            (0.316, 0.002, 0.0017),
            TEAL,
            PAPER,
            0,
            turn(0.118),
        )
    for i in [1, 3, 4, 7]:
        box(
            base + turn(0.118) @ Vector((-0.069, 0.021, -0.11 + i * 0.029)),
            (0.046 + i * 0.009, 0.002, 0.004),
            NAVY,
            PAPER,
            0,
            turn(0.118),
        )
    pipe(
        [
            base + Vector((-0.14, 0.027, -0.03)),
            base + Vector((-0.129, 0.027, -0.029)),
            base + Vector((0.052, 0.027, 0.063)),
        ],
        [0.0002, 0.0045, 0.0045],
        "d09841",
        PAINT,
        6,
    )
    # A narrow articulated task light just behind the trays.
    at = Vector((1.85, 1.04, -0.225))
    pipe([at, at + Y * 0.032, at + Y * 0.049], [0.119, 0.12, 0.099], INK, METAL, 16)
    a = at + Y * 0.067
    b = at + Vector((0.031, 0.382, 0.144))
    c = at + Vector((-0.121, 0.742, -0.095))
    for s in [-1, 1]:
        rod(a + Z * 0.022 * s, b + Z * 0.022 * s, 0.007, GOLD, METAL)
        rod(b + X * 0.017 * s, c + X * 0.017 * s, 0.009, INK, METAL)
    for p in (a, b, c):
        rod(p - X * 0.031, p + X * 0.031, 0.026, INK, METAL, 12)
        stud(p - X * 0.032, 0.012, -X, GOLD)
    q = c + Vector((-0.157, 0.022, -0.079))
    rod(c, q, 0.014, INK, METAL)
    axis = Vector((-0.65, -0.64, -0.39)).normalized()
    pipe(
        [q - axis * 0.031, q + axis * 0.02, q + axis * 0.041, q + axis * 0.121, q + axis * 0.154],
        [0.034, 0.042, 0.068, 0.129, 0.136],
        TEAL,
        METAL,
        18,
    )
    pipe([q + axis * 0.154, q + axis * 0.158], 0.136, STEEL, METAL, 18)
    pipe([q + axis * 0.158, q + axis * 0.161], 0.124, "ffdc99", LIGHT, 18)
    # Pencil cup and removable date stamp next to the files.
    p = Vector((0.929, 1.04, 0.234))
    pipe([p, p + Y * 0.11], [0.047, 0.063], NAVY, METAL, 11)
    rod(p + Y * 0.109, p + Y * 0.114, 0.061, STEEL, METAL, 12)
    rod(p + Y * 0.114, p + Y * 0.115, 0.056, INK, RUBBER, 12)
    for j in range(7):
        a = j * 2.39
        d = X * cos(a) + Z * sin(a)
        end = p + d * rng.uniform(0.028, 0.075) + Y * rng.uniform(0.156, 0.237)
        rod(p + Y * 0.077 + d * 0.014, end, 0.0053, [RED, NAVY, TEAL][j % 3], PAINT, 5)
        rod(end, end + Y * 0.011, 0.006, STEEL, METAL, 5)
    p = Vector((0.765, 1.053, 0.218))
    box(p, (0.113, 0.025, 0.065), BLACK, r=0.005)
    pipe(
        [p + Y * x for x in [0.009, 0.034, 0.064, 0.089, 0.104]],
        [0.028, 0.013, 0.024, 0.021, 0.01],
        TEAL,
        PAINT,
        10,
    )


def monitor():
    """Mobile observation trolley. No patient information on the display."""
    # Five rolling swivel casters, a steel stem and a retaining loop.
    for i in range(5):
        heading = turn(i * tau / 5)
        end = heading @ Vector((0, 0.131, 0.284))
        rod((0, 0.202, 0), end, 0.02, STEEL, METAL, 7)
        rod(end, end - Y * 0.072, 0.015, INK, METAL, 7)
        axis = heading.col[0] * 0.026
        wheel = end - Y * 0.078
        rod(wheel - axis, wheel + axis, 0.053, TIRE, RUBBER, 11)
        rod(wheel - axis * 1.04, wheel + axis * 1.04, 0.023, STEEL, METAL, 10)
    pipe(
        [(0, y, 0) for y in [0.152, 0.191, 0.221, 0.245, 0.501, 0.564]],
        [0.051, 0.065, 0.061, 0.044, 0.044, 0.031],
        TEAL,
    )
    rod((0, 0.506, 0), (0, 1.061, 0), 0.026, STEEL)
    box((0, 0.625, -0.157), (0.371, 0.047, 0.245), MILK, r=0.012)
    for i in [-1, 1]:
        pipe(
            [
                (i * 0.169, 0.65, -0.041),
                (i * 0.169, 0.756, -0.045),
                (i * 0.169, 0.768, -0.062),
                (i * 0.169, 0.768, -0.245),
                (i * 0.169, 0.746, -0.268),
                (i * 0.169, 0.638, -0.268),
            ],
            0.006,
            STEEL,
        )
    box((0, 1.082, 0), (0.485, 0.064, 0.34), MILK, r=0.016)
    box((0, 1.305, 0), (0.451, 0.387, 0.264), MILK, r=0.031)
    box((0, 1.32, 0.121), (0.425, 0.325, 0.043), TEAL, r=0.014)
    box((-0.033, 1.336, 0.145), (0.306, 0.219, 0.029), BLACK, r=0.008)
    box((-0.033, 1.336, 0.16), (0.288, 0.201, 0.003), "142f36", LCD, r=0.001)
    for x in [-0.176, -0.116, -0.056, 0.004, 0.064]:
        box((x, 1.196, 0.148), (0.047, 0.031, 0.018), SAGE, r=0.006)
    p = Vector((0.161, 1.345, 0.147))
    pipe([p + Y * t for t in [-0.032, -0.023, 0.023, 0.032]], [0.014, 0.018, 0.018, 0.014], MILK, PAINT)
    rod(p - Y * 0.097, p - Y * 0.097 + Z * 0.035, 0.026, STEEL, METAL, 12)
    stud(p + Y * 0.083, 0.006, Z, "d8ad57")
    for j in range(10):
        box((-0.225, 1.23 + j * 0.014, -0.032), (0.004, 0.006, 0.105), INK)
    pipe(
        [
            (-0.123, 1.475, -0.028),
            (-0.123, 1.545, -0.028),
            (-0.1, 1.57, -0.028),
            (0.1, 1.57, -0.028),
            (0.123, 1.545, -0.028),
            (0.123, 1.475, -0.028),
        ],
        0.016,
        TEAL,
        METAL,
        9,
    )
    for j in range(3):
        q = Vector((-0.193, 1.15, -0.068 + j * 0.047))
        rod(q, q - X * 0.047, 0.016, STEEL, METAL, 8)
        tubes(
            q,
            [
                (-0.045, 0, 0),
                (-0.249, -0.096, -0.015),
                (-0.092, -0.467 - j * 0.082, 0.186),
                (0.061, -0.656 - j * 0.058, 0.028),
                (0.172, -0.749, 0.016),
                (0.148, -0.028, -0.316),
                (0.205, -0.492, -0.087),
            ],
            0.006,
            [MILK, NAVY, TEAL][j],
            RUBBER,
        )
    batch("Monitor")


def bedding():
    """Layered hospital linen, a rolled edge at the shoulder and a soft pillow."""
    box((0, 0.587, 0), (1.095, 0.157, 2.066), CHALK, FABRIC, 0.039)
    top = []
    for i in range(25):
        x = (i - 12) / 12.0
        row = []
        for j in range(19):
            u = j / 18.0
            d = 0.009 * sin(x * 39.0 + u * 2.0) * cos(u * 5.0) + 0.0055 * cos(x * 21.0 - u * 7.0)
            fold = 0.016 * sin(u * 33.0 + x * 14.0) * abs(x) ** 2
            y = 0.709 + d + fold - 0.297 * abs(x) ** 19 - 0.174 * u**24
            z = -0.364 + 1.452 * u + 0.026 * sin(3 * x) * (1 - u)
            row.append(Vector((x * 0.587, y, z)))
        top.append(row)
    for i in range(24):
        for j in range(18):
            # Put the visible side of the open drape upwards.
            points = [top[i][j], top[i][j + 1], top[i + 1][j + 1], top[i + 1][j]]
            emit(points, [(0, 1, 2, 3)], [CHALK, CHALK, TEAL][j] if j < 3 else "7caead", FABRIC)
    for j in [0, 2, 17]:
        pipe([row[j] + Y * 0.002 for row in top], 0.007, CHALK if j != 17 else TEAL, FABRIC, 6)
    # Soft stitched pillow casts a contact onto the raised head section.
    p = Vector((0, 0.759, -0.674))
    box(p, (0.814, 0.146, 0.474), "f6f1e3", FABRIC, 0.044, turn(0.14, "X"))
    for j in [-1, 1]:
        pipe(
            [
                p + Vector((j * 0.399, 0.022, -0.165)),
                p + Vector((j * 0.411, 0.003, 0.026)),
                p + Vector((j * 0.393, -0.032, 0.192)),
            ],
            0.005,
            SAGE,
            FABRIC,
            5,
        )
    batch("Bedding")


def export():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    reception()
    lobby()
    gallery()
    monitor()
    bedding()
    OUT.parent.mkdir(exist_ok=True, parents=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT),
        export_format="GLB",
        export_yup=True,
        export_texcoords=True,
        export_animations=False,
        export_vertex_color="ACTIVE",
    )
    print("Wrote", OUT, OUT.stat().st_size, "bytes")


if __name__ == "__main__":
    export()
