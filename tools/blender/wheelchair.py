"""Model and export the hospital's folding chair, in metres.

    blender --background --factory-startup --python-exit-code 1 --python tools/blender/wheelchair.py

The wheel profiles, frame bends, upholstery and hardware are modelled here.
There are no linked meshes or image dependencies. Local +Z faces the feet
in Godot. The origin lies on the floor, near the centre of the footprint.
"""
from math import cos, sin, tau
from pathlib import Path

import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "models/hospital/wheelchair.glb"
STEEL, TIRE, ENAMEL, VINYL, AMBER = range(5)
FINISHES = [
    # Principled BSDF values in linear space
    ("Brushed stainless steel", (.57, .62, .60), .79, .255),
    ("Graphite rubber", (.021, .026, .029), .0, .74),
    ("Teal powder coat", (.026, .112, .125), .29, .30),
    ("Indigo upholstery", (.023, .056, .091), .02, .50),
    ("Amber reflectors", (.89, .35, .033), .08, .27),
]

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
verts = []
faces = []
finish = []


def face(indices, material, smooth=True):
    faces.append(tuple(indices))
    finish.append((material, smooth))


def loft(sections, material, closed=False, capped=True):
    """Sweep equal-sized ordered rings. Reuse shared vertices across seams."""
    rings = []
    for section in sections:
        start = len(verts)
        for x, y, z in section:
            verts.append((x, -z, y))
        rings.append(list(range(start, len(verts))))
    if closed:
        rings.append(rings[0])
    elif capped:
        face(reversed(rings[0]), material, False)
        face(rings[-1], material, False)
    for a, b in zip(rings, rings[1:]):
        for j in range(len(a)):
            face((a[j-1], a[j], b[j], b[j-1]), material)


def tube(points, radius, material=STEEL, sides=8, capped=True):
    # Transport a radial axis along each bend, including the caster forks.
    path = [Vector(q) for q in points]
    rings = []
    u = X
    for i, p in enumerate(path):
        tangent = (path[min(len(path)-1, i+1)] - path[max(i-1, 0)]).normalized()
        if abs(tangent.dot(u)) > .98:
            u = Y if abs(tangent.y) < .98 else Z
        u = (u - tangent * u.dot(tangent)).normalized()
        v = tangent.cross(u)
        r = radius[i] if isinstance(radius, list) else radius
        rings.append([p + r*(u*cos(j*tau/sides)+v*sin(j*tau/sides)) for j in range(sides)])
    loft(rings, material, capped=capped)


def lathe(center, profile, material, segments, ring=True):
    # Cross sections walk outboard over the tread then inboard under the rim.
    radial = [Y*cos(j*tau/segments) + Z*sin(j*tau/segments) for j in range(segments)]
    loft([[center+X*axial+r*radius for r in radial] for axial, radius in profile],
         material, closed=ring)


def roll(center, radius, gauge, material, segments=48):
    lathe(center, [(gauge*sin(a*tau/6), radius+gauge*cos(a*tau/6)) for a in range(6)],
          material, segments)


def pad(center, w, h, length, material):
    """Rounded rectangular pad, long axis along Z."""
    a, b, d = w*.5, h*.5, length*.5
    k = min(a, b, d)*.57
    outline = [(-a+k,-b),(a-k,-b),(a,-b+k),(a,b-k),(a-k,b),(-a+k,b),(-a,b-k),(-a,-b+k)]
    loft([[center+Vector((x*scale, y*scale, z)) for x,y in outline]
          for z,scale in [(-d,.75),(-d+k,1.),(d-k,1.),(d,.75)]], material)


def big_wheel():
    c = Vector((.281, .302, -.209))
    lathe(c, [(-.019,.278),(-.019,.29),(-.014,.299),(-.008,.302),
              (.008,.302),(.014,.299),(.019,.29),(.019,.278),(.014,.274),
              (-.014,.274)], TIRE, 48)
    lathe(c, [(-.014,.268),(-.014,.278),(.014,.278),(.014,.268),
              (.008,.263),(-.008,.263)], STEEL, 48)
    # A narrow inset in the tyre wall and a separate handrim on six tabs.
    roll(c+X*.0188, .286, .0011, VINYL)
    roll(c+X*.047, .244, .0095, STEEL)
    lathe(c, [(-.047,.015),(-.029,.015),(-.027,.031),(-.021,.031),
              (-.018,.017),(.016,.017),(.018,.031),(.024,.031),
              (.026,.019),(.032,.016)], STEEL, 12, False)
    tube([c+X*.031, c+X*.036], .0151, TIRE, 10)
    tube([c+X*.036, c+X*.037], .008, STEEL, 6)
    for i in range(24):
        a = i*tau/24
        out = Y*cos(a)+Z*sin(a)
        delta = (-1 if i%2 else 1)*tau/12
        inner = Y*cos(a+delta)+Z*sin(a+delta)
        flange = .021 if i%2 else -.023
        tube([c+X*flange+inner*.027, c+out*.268], .00135, STEEL, 4, False)
        if i%4==0:
            tube([c+X*.008+out*.27, c+X*.046+out*.241], .0044, STEEL, 5, False)
        # Diagonal sipes sitting just proud of the tyre, spanning its crown.
        for offset in [0, tau/48]:
            start = Y*cos(a+offset-.017)+Z*sin(a+offset-.017)
            end = Y*cos(a+offset+.017)+Z*sin(a+offset+.017)
            tube([c+start*.3002-X*.013, c+end*.3002+X*.013], .0017, TIRE, 3, False)
    # Small amber disc on a pair of crossed spokes, off the axis.
    lathe(c+Vector((.004,-.163,.086)), [(-.003,.018),(.002,.021),(.005,.017)],
          AMBER, 10, False)


def caster():
    c = Vector((.207,.077,.201))
    lathe(c, [(-.014,.053),(-.014,.067),(-.008,.077),(.008,.077),
              (.014,.067),(.014,.053)], TIRE, 20)
    lathe(c, [(-.013,.044),(-.013,.057),(.013,.057),(.013,.044)], ENAMEL, 20)
    tube([c-X*.034,c+X*.034], .014, STEEL, 8)
    for j in range(5):
        d = Y*cos(tau*j/5)+Z*sin(tau*j/5)
        tube([c+d*.009,c+d*.047], .008, ENAMEL, 5, False)
    for s in [-1,1]:
        tube([c+X*s*.025, c+Vector((s*.025,.073,.04)),
              c+Vector((s*.019,.095,.044)), c+Vector((0,.10,.045))], .009, STEEL, 6)
    tube([(.207,.165,.246),(.207,.181,.246),(.207,.252,.246),(.207,.28,.246)],
         [.018,.025,.025,.016], ENAMEL)
    tube([(.207,.17,.246),(.207,.185,.246)], .025, TIRE)


def frame():
    # Cranked push handles and backrest uprights.
    tube([(.218,.21,-.205),(.218,.31,-.209),(.218,.473,-.22),
          (.218,.845,-.28),(.218,.896,-.29),(.218,.925,-.307),
          (.218,.935,-.335),(.218,.935,-.455)], .0127)
    tube([(.218,.935,z) for z in [-.47,-.461,-.441,-.384,-.354,-.347]],
         [.015,.022,.018,.019,.022,.015], TIRE, 10)
    for i in range(4):
        tube([(.218,.935,-.428+i*.016),(.218,.935,-.424+i*.016)], .02, TIRE, 8, False)
    # Main side loop and tipping lever.
    tube([(.218,.21,-.382),(.218,.21,-.210),(.218,.21,.201),
          (.216,.218,.232),(.212,.241,.245),(.211,.408,.188),
          (.212,.442,.17),(.217,.453,.146),(.218,.453,-.227)], .013, ENAMEL)
    tube([(.218,.21,-.389),(.218,.21,-.335)], .017, TIRE)
    tube([(.218,.302,-.21),(.28,.302,-.21)], .024)
    tube([(.218,.418,-.22),(.218,.482,-.222)], .018, ENAMEL)
    # Padded armrest, two curved struts, hand-operated parking lever.
    tube([(.221,.50,-.232),(.226,.64,-.232),(.226,.67,-.206),
          (.226,.67,.092),(.226,.659,.116),(.221,.635,.129),(.218,.45,.147)], .011)
    pad(Vector((.227,.693,-.027)), .062,.039,.368,TIRE)
    tube([(.246,.463,.113),(.264,.51,.051),(.268,.526,.051),(.268,.587,.094)], .007, STEEL, 6)
    tube([(.268,.573,.085),(.268,.618,.117)], .013, TIRE)
    tube([(.241,.459,.113),(.266,.459,.113)], .018, ENAMEL)
    # Adjustable metal leg support, telescoping joint and ribbed footplate.
    tube([(.212,.411,.182),(.207,.427,.212),(.202,.431,.271),
          (.197,.417,.292),(.195,.388,.303),(.194,.216,.366)], .012, ENAMEL)
    tube([(.194,.268,.347),(.194,.105,.411),(.177,.093,.423),(.054,.093,.423)], .009)
    tube([(.194,.245,.355),(.194,.218,.366)], .016, TIRE)
    pad(Vector((.105,.091,.45)), .174,.024,.195,TIRE)
    for j in range(5):
        tube([(.032,.102,.400+j*.028),(.177,.102,.400+j*.028)], .003, VINYL, 4)
    # Reflective tabs at foot level, heel stops and flush hardware.
    pad(Vector((.105,.115,.359)), .158, .045, .013, TIRE)
    pad(Vector((.105,.091,.548)), .087, .016, .006, AMBER)
    tube([(.2,.219,.364),(.213,.219,.364)], .005, STEEL, 6, False)
    for y,z in [(.444,.152),(.659,.117),(.501,-.23),(.812,-.272)]:
        tube([(.219,y,z),(.236,y,z)], .0063, STEEL, 6, False)

    # Moulded side guard over the spokes, with inset mounting rivets.
    shield = [(.454,-.185),(.454,.099),(.466,.121),(.502,.121),
              (.524,.095),(.549,-.054),(.589,-.153),(.598,-.179),
              (.59,-.201),(.48,-.201)]
    loft([[(x,y,z) for y,z in reversed(shield)] for x in [.226,.235]], VINYL)
    for y,z in [(.49,.08),(.491,-.161),(.555,-.168)]:
        tube([(.234,y,z),(.238,y,z)], .0063, STEEL, 6)
    # Safety stripe on the inner bracket at the push handle.
    tube([(.218,.935,-.351),(.218,.935,-.34)], .016, ENAMEL)


def cushions():
    # Flex in the vinyl between rails, with a folded edge and piped seams.
    xs = [-.22,-.215,-.196,-.16,-.09,0.,.09,.16,.196,.215,.22]
    seat = [(.013,-.194),(.022,-.159),(.026,.16),(.017,.199),(-.014,.211),
            (-.033,.198),(-.036,-.195),(-.013,-.204)]
    back = [(.513,.011),(.544,.016),(.82,.011),(.866,.007),
            (.877,-.009),(.855,-.022),(.55,-.024),(.514,-.012)]
    def sag(x):
        return 1.-(x/.22)**2
    def cushion(x,y,z):
        return (x, .485+y-.025*sag(x)-max(0.,abs(x)-.203)*.61, z-.04)
    def sling(x,y,z):
        return (x,y,z-.225-.157*(y-.52)-.038*sag(x))
    loft([[cushion(x,y,z) for y,z in seat] for x in xs],VINYL)
    loft([[sling(x,y,z) for y,z in reversed(back)] for x in xs],VINYL)
    tube([cushion(x,.012,.203) for x in xs],.004,ENAMEL,5)
    tube([sling(x,.87,-.001) for x in xs], .004,ENAMEL,5)
    # Loose document pocket and its stitched lip on the back of the sling.
    pocket=[(.549,-.016),(.551,-.027),(.703,-.048),(.712,-.043),(.705,-.033),(.57,-.016)]
    loft([[sling(x,y,z) for y,z in pocket] for x in xs[2:-2]], VINYL)
    tube([sling(x,.706,-.047) for x in xs[2:-2]],.005,ENAMEL,5)
    pad(Vector((0,.293,.334)),.379,.086,.009,VINYL)
    # Folding cross braces beneath the sling.
    for side in [-1,1]:
        z=side*.013
        tube([(.216*side,.211,z),(-.217*side,.45,z)],.011,STEEL,6)
    tube([(0,.331,-.034),(0,.331,.034)], .017, TIRE, 8)
    tube([(0,.331,.034),(0,.331,.04)], .0095, STEEL, 6)


def export():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    big_wheel()
    caster()
    frame()
    # Reflect the entire side and reverse the winding in the reflected half.
    n=len(verts)
    verts.extend([(-x,y,z) for x,y,z in verts])
    faces.extend([tuple(n+i for i in reversed(f)) for f in faces])
    finish.extend(finish[:])
    cushions()
    mesh=bpy.data.meshes.new("Chair")
    mesh.from_pydata(verts,[],faces)
    for name,color,metallic,roughness in FINISHES:
        mat=bpy.data.materials.new(name)
        mat.use_nodes=True
        bsdf=mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value=(*color,1.)
        bsdf.inputs["Metallic"].default_value=metallic
        bsdf.inputs["Roughness"].default_value=roughness
        mesh.materials.append(mat)
    for poly,(index,smooth) in zip(mesh.polygons,finish):
        poly.material_index=index
        poly.use_smooth=smooth
    assert not mesh.validate(), "Unexpected invalid mesh"
    chair=bpy.data.objects.new("Wheelchair",mesh)
    bpy.context.scene.collection.objects.link(chair)
    mesh.update()
    OUT.parent.mkdir(exist_ok=True,parents=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT),export_format="GLB",export_yup=True,
                              export_texcoords=False,export_animations=False)
    print("wheelchair:",len(mesh.vertices),"positions,",OUT.stat().st_size,"bytes")


if __name__=="__main__":
    export()
