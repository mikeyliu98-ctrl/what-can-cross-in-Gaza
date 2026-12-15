"""Build the three sizes of the field daypack.

Run 'blender -b --python tools/blender/daypack.py'. This is an original
pattern fitted to the game's MakeHuman bodies. The shoulder belts inherit
the wearer's skinning from the outer uniform; the stiff pocket and the
body of the pack follow spine_03 together to keep the printed badge flat.
"""
from pathlib import Path
import math
from collections import defaultdict
import sys
sys.path.insert(0,str(Path(__file__).parent))
from tailor import Cloth, Surface, smooth, spline, wearer, ROOT
from mathutils import Vector

FIXED = {"spine_03": 1.}
# Offset from the original bag centre. Belt rests on the padded shoulder,
# stays clear of the chest marking, then returns under the arm to the bag.
CUT = {
    # Y of back panel, shoulder in X and Z, waist circumference adjustment
    "man": (101,143,365,0),
    "woman": (69,118,315,-27),
    "nonbinary": (86,131,341,-14)
}


def body(cloth, cy, cz):
    # A chamfered section with a slightly bowed front and flat logo panel.
    section = [(0,-63),(50,-62),(97,-61),(125,-59),(140,-53),
               (148,-42),(151,-25),(152,1),(151,26),(148,46),
               (141,57),(128,63),(117,65),(89,65),(43,65),(0,65)]
    section += [(-x,y) for x,y in section[-2:0:-1]]
    section += section[:1]
    previous = []
    for z, sx, sy in [(-204,.76,.53),(-202,.86,.72),(-196,.94,.86),
                      (-186,.977,.95),(-171,.995,.99),(-151,1.,1.),
                      (-144,1.015,1.03),(-139,1.,1.),(-100,1.,1.),
                      (-42,1.015,1.),(12,1.01,1.),(67,1.,1.),
                      (126,.978,.96),(130,.99,.972),(134,.975,.947),
                      (161,.945,.88),(179,.914,.803),(192,.84,.64),
                      (199,.72,.44),(201,.58,.34)]:
        row = []
        distance = 0.
        for j, (x,y) in enumerate(section):
            if j:
                distance += math.dist((x,y),section[j-1])
            crease = smooth(108.,149.,abs(x))*math.sin(z*.058 + x*.025 + y*.036)
            p = Vector((x*sx + 2.1*crease,y*sy+cy+65,cz+z+1.5*crease))
            ao = .94+.055*crease-.24*smooth(0.,-50.,y)
            row.append(cloth.stitch(p,(distance*.001,(201-z)*.001),(0.,0.,0.,ao),FIXED))
            if previous and j:
                cloth.faces.append((previous[j-1],previous[j],row[j],row[j-1]))
        if not previous:
            centre = cloth.stitch(Vector((0,cy+65,cz+z)),(.37,.438),(0.,0.,0.,.71),FIXED)
            for i in range(len(row)-1):
                cloth.faces.append((centre,row[i+1],row[i]))
        previous = row
    centre = cloth.stitch(Vector((0,cy+65,cz+z)),(.37,-.029),(0.,0.,0.,.97),FIXED)
    for i in range(len(previous)-1):
        cloth.faces.append((centre,previous[i],previous[i+1]))


def belts(cloth, cy, cz, x, height, gap, vest, shirt, side):
    # A formed shoulder pad transitions into flat return webbing. The
    # drafting frame follows the surface rotation, with no sudden twists.
    path = [(83,cy+65,153),(89,cy+44,217),(101,cy+24,height-72),
            (x-23,57,height-6),(x-21,0,height+1),(x-17,-61,height-9),
            (x-8,-112,height-66),(x+7,-143,height-112),(x+17,-163,183),
            (x+19,-154,124),(x+21,-130,71),(174+gap,-105,21),
            (185+gap,-59,-21),(184+.76*gap,-10,-61),
            (173+gap*.8,41,-100),(155+gap*.5,cy+7,-134),(119,cy+48,-164)]
    # Guide normals stabilise the cross section over the acromion.
    norm = [(0,1,.1),(0,1,.1),(0,1,.5),(0,.5,1),(0,0,1),(0,-.55,1),
            (.22,-1,.3),(.48,-1,.1),(.60,-1,.1),(.72,-1,0),(.83,-1,0),(.7,-1,0),
            (1,-.5,0),(1,0,0),(1,.6,0),(.8,1,0),(.4,1,0)]
    previous = []
    strips, skin = [], []
    for k in range(81):
        t = k*.2
        p = spline(path,t)
        p.z += cz
        tangent = (spline(path,t+.02)-spline(path,t-.02)).normalized()
        across = spline(norm,t).cross(tangent).normalized()
        normal = tangent.cross(across).normalized()
        # The belt is pulled clear of the vest at all points across its
        # width before transferring the actual garment's animation weights.
        narrow = smooth(8.7,10.7,t)
        w = 24. - narrow*10.
        d = 7. - narrow*4.
        rise = 0.
        if .5<t<15.:
            for a in [-.94,0.,.94]:
                q = p+across*w*a
                for layer in (vest,shirt):
                    hit = layer.tree.ray_cast(q+normal*42.,-normal,72.)[0]
                    if hit is not None:
                        rise = max(rise,(hit-q).dot(normal)+d+4.5)
        offset = min(30.,rise)
        offset += 4.5*math.exp(-((t-2.8)/.89)**2) + 2.*math.exp(-((t-5.8)/.57)**2)
        p += normal*offset
        p.x *= side
        across.x *= side
        normal.x *= side
        fixed = max(1.-smooth(.5,2.4,t),smooth(13.2,15.7,t))
        layer = shirt if 3.1<t<5.7 else vest
        weights = layer.bind(p)
        for key in weights:
            weights[key] *= 1.-fixed
        weights["spine_03"] += fixed
        strips.append((p,across,normal,w,d))
        skin.append(weights)
    # Distribute the load across both shoulders. Smooth the centre line
    # and bone envelopes separately to keep the cross section firm.
    for _ in range(7):
        denoised = list(strips)
        weights = list(skin)
        for k in range(1,len(strips)-1):
            denoised[k] = tuple((a+2*b+c)*.25 for a,b,c in zip(*strips[k-1:k+2]))
            accum = defaultdict(float)
            for row in skin[k-1:k+2]:
                for bone, amount in row.items():
                    accum[bone] += amount/3.
            weights[k] = accum
        skin = weights
        strips = denoised
    for k, (p,across,normal,w,d) in enumerate(strips):
        t = k*.2
        weights = skin[k]
        previous_row = []
        # Three raised edges lap the underlying pad before turning under.
        for i,(a,b) in enumerate([(-1.,0.),(-.97,.59),(-.86,.86),(-.73,.79),
                (0.,1.),(.73,.79),(.86,.86),(.97,.59),(1.,0.),
                (.91,-.6),(0.,-.84),(-.91,-.6)]):
            q = p+across*w*a+normal*d*b
            uv = (a*.0275,t*.05)
            shade = .98-.26*smooth(.0,-.65,b)-.14*smooth(.7,.95,abs(a))
            previous_row.append(cloth.stitch(q,uv,(1.,0.,0.,shade),weights))
        if previous:
            for i in range(len(previous_row)):
                face = (previous[i-1],previous_row[i-1],previous_row[i],previous[i])
                cloth.faces.append(face if side>0 else tuple(reversed(face)))
        previous = previous_row


def collar(cloth, source):
    # The loose outer layers leave the top of the shoulders uncovered.
    # Trace the long-sleeved base layer on the actual wearer. A shaped
    # cut at the throat, with the original joint weights, stays in place
    # even when the neck turns and the arm pulls the vest forward.
    skin = Surface(source["body"])
    mesh = source["body"].data
    at = source["body"].parent.data.bones["neck_01"].head_local*1000
    points = {}
    def place(p):
        key = tuple(round(v,3) for v in p)
        if key not in points:
            dist = at.z - p.z + .32*(p.y-at.y)
            normal = skin.tree.find_nearest(p)[1]
            lift = 3.9 - 2.4*smooth(126.,171.,abs(p.x)) + 1.8*math.exp(-((dist-3.)/3.)**2)
            uv = (p.x*.001,dist*.001)
            points[key] = cloth.stitch(p+normal*lift,uv,(0.,0.,1.,.80),skin.bind(p))
        return points[key]
    for tri in skin.tri:
        polygon = [skin.xyz[i] for i in tri]
        if max(p.z for p in polygon)<at.z-142. or min(p.z for p in polygon)>at.z+48.:
            continue
        if min(abs(p.x) for p in polygon)>220.:
            continue
        face = []
        for j,q in enumerate(polygon):
            p = polygon[j-1]
            a = at.z-p.z+.32*(p.y-at.y)
            b = at.z-q.z+.32*(q.y-at.y)
            if (a<0.) != (b<0.):
                face.append(place(p.lerp(q,a/(a-b))))
            if b>=0.:
                face.append(place(q))
        face = tuple(dict.fromkeys(face))
        if len(face)>2:
            cloth.faces.append(face)


def build(name):
    source = wearer(name)
    vest, shirt = Surface(source["vest"]), Surface(source["shirt"])
    old = source["pack"]
    cz = round(min(v.co.z*1000 for v in old.data.vertices))+200
    cy, x, height, gap = CUT[name]
    cloth = Cloth()
    body(cloth,cy,cz)
    collar(cloth,source)
    for side in (-1,1):
        belts(cloth,cy,cz,x,height,gap,vest,shirt,side)
    cloth.export(old,"models/packs/"+name+".glb")


if __name__=="__main__":
    (ROOT/"models/packs").mkdir(exist_ok=True)
    for body_type in CUT:
        build(body_type)
