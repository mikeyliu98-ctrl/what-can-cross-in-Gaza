"""Fitted, draped uniform scarf. Rebuild with
blender -b --python tools/blender/hospital_scarf.py

The cloth is drawn from a single panel pinned under the chin. Its face
opening moves with the head, its hem with the jacket, and the folds in
between follow the neck. The result uses one skin and one material.
"""
from pathlib import Path
import math
import sys
sys.path.insert(0, str(Path(__file__).parent))
from collections import defaultdict
from tailor import Cloth, Surface, smooth, spline, wearer

# Half sections from the centre of the brow over the temples to the chin.
# Further down the same curves run from the nape, over each shoulder,
# around to the front of the chest. Drafted on the woman.glb rest pose.
ROWS = [
    [(0,-114,1505),(19,-109,1501),(38,-98,1489),(51,-90,1467),
     (55,-90,1439),(49,-84,1405),(36,-86,1383),(23,-92,1367),(0,-94,1360)],
    [(0,-136,1517),(25,-132,1512),(46,-121,1497),(61,-111,1471),
     (65,-108,1438),(59,-106,1403),(47,-108,1374),(26,-118,1356),(0,-121,1349)],
    [(0,-135,1524),(26,-130,1520),(49,-117,1503),(65,-106,1475),
     (70,-103,1438),(63,-101,1400),(51,-103,1369),(28,-117,1350),(0,-122,1342)],
    [(0,-122,1538),(28,-117,1534),(53,-106,1517),(70,-95,1486),
     (76,-91,1441),(69,-89,1397),(56,-98,1362),(31,-111,1346),(0,-117,1339)],
    [(0,-88,1557),(34,-86,1552),(63,-79,1530),(78,-65,1493),
     (84,-62,1449),(80,-60,1396),(65,-81,1351),(38,-105,1334),(0,-118,1328)],
    [(0,-36,1567),(39,-35,1561),(68,-34,1538),(81,-29,1494),
     (90,-27,1445),(84,-28,1381),(72,-68,1338),(46,-100,1320),(0,-121,1313)],
    [(0,13,1554),(38,10,1547),(66,5,1522),(77,9,1476),
     (86,7,1421),(88,-8,1362),(85,-60,1327),(57,-102,1305),(0,-127,1297)],
    [(0,48,1521),(33,46,1513),(59,42,1482),(76,39,1434),
     (86,33,1387),(100,2,1345),(110,-64,1314),(70,-113,1286),(0,-135,1278)],
    [(0,61,1466),(35,58,1460),(64,56,1435),(86,51,1395),
     (102,49,1364),(124,1,1346),(141,-65,1306),(85,-127,1264),(0,-145,1256)],
    [(0,54,1412),(38,54,1412),(71,62,1396),(99,64,1372),
     (128,53,1347),(152,-3,1334),(164,-70,1291),(98,-140,1248),(0,-154,1231)],
    [(0,73,1370),(45,74,1366),(83,80,1355),(117,76,1341),
     (151,54,1326),(172,-6,1318),(177,-83,1263),(107,-151,1223),(0,-164,1204)],
    [(0,88,1338),(54,89,1333),(99,90,1325),(133,77,1314),
     (162,55,1310),(188,-10,1304),(182,-96,1236),(118,-155,1202),(0,-172,1186)],
    [(0,96,1295),(61,97,1293),(112,91,1291),(151,75,1290),
     (183,47,1289),(197,-15,1296),(180,-103,1218),(118,-162,1186),(0,-182,1163)],
    [(0,100,1245),(66,100,1244),(123,87,1251),(162,69,1263),
     (192,42,1276),(207,-20,1280),(178,-111,1203),(116,-169,1174),(0,-192,1142)]
]
WIDTH = 112
LENGTH = 65


def section(u, v):
    # Mirror the control points first, keeping a continuous tangent on both
    # centre lines even where the folds run diagonally across the chest.
    arc = u % 16
    sign = 1 if arc <= 8 else -1
    t = min(arc,16-arc)
    def row(r):
        first, last = r[1], r[7]
        pin = [(-first[0],*first[1:])] + r + [(-last[0],*last[1:])]
        return spline(pin, t + 1)
    p = spline([row(r) for r in ROWS], v)
    p.x *= sign
    return p


def drape(u, v):
    p = section(u, v)
    a = u * math.pi / 8
    # The creases gather near one shoulder and open out lower down.
    front = smooth(0.,-.95,math.cos(a))
    wrap = smooth(2.,6.,v) * front
    g = v + 1.72 * math.sin(a) * smooth(2.,6.,v)
    cross = math.sin(g * 2.8 + .64*math.cos(3*a))
    pleat = math.sin(13*a + .22*v + math.cos(5*a))
    relief = smooth(1.,4.,v) * (.8 * math.sin(a*9 + v*.65) + .4 * math.sin(19*a - .4*v))
    relief += (cross*4.1 + 1.4*math.cos(2.0*g+.5)) * wrap
    relief += (pleat*3.2 + 1.2*math.sin(9*a + v*.35)) * smooth(6.,12.,v)
    # Normals in pattern space prevent a pleat from folding into the eye gap.
    along = section(u+.02,v)-section(u-.02,v)
    across = section(u,v+.02)-section(u,v-.02)
    normal = along.cross(across).normalized()
    shoulder = smooth(110.,183.,abs(p.x)) * smooth(8.,12.,v)
    p += normal * (relief + 6.0 * shoulder)
    p.z += 9. * shoulder
    p.y -= smooth(2.6,6.,v) * (8. + 2. * smooth(9.,12.,v)) * front
    # Keep the trailing edge from dipping through the rotating sleeve.
    sleeve = math.exp(-((abs(p.x)-181.)/48.)**2 - ((p.y+50.)/43.)**2)
    p.z += 9. * sleeve
    p.y -= 9. * sleeve
    p.y += 6. * smooth(40.,80.,p.y) * smooth(9.,12.,v)
    p.z += smooth(9.,13.,v) * (4*math.sin(4*a) - 16*math.sin(2*a)*front)
    ao = .98 - .26 * (1-smooth(.35,1.1,v)) - .148 * wrap*(1.-cross)
    ao -= .1 * front * (1-smooth(2.,8.,v))
    ao += .076 * pleat * smooth(6.,12.,v)
    return p, ao


def scarf():
    source = wearer("woman")
    jacket = Surface(source["jacket"])
    cloth = Cloth()
    previous = []
    for j in range(LENGTH + 1):
        v = j * 13. / LENGTH
        current = []
        for i in range(WIDTH + 1):
            u = 16. * i / WIDTH
            p, ao = drape(u, v)
            # Pinned oval. Let the nape relax before the garment reaches
            # the shoulders. The outer edge inherits local sleeve weights.
            head = max(1.-smooth(2.4,8.2,v),smooth(1320,1420,p.z))
            hem = smooth(5.,11.8,v) * (1.-smooth(1325,1410,p.z))
            weights = jacket.bind(p)
            # At the neck, hand the cloth from the head to the spine
            # before any sleeve influences it. Avoid sampling across
            # the cut-out neckline of the jacket.
            on_sleeve = smooth(8.,12.5,v)
            for k in weights:
                weights[k] *= hem * on_sleeve
            weights["spine_03"] += hem * (1-on_sleeve)
            weights["head"] += (1-hem) * head
            weights["neck_01"] += (1-hem) * (1-head)
            # Green identifies the finished binding on both ends.
            trim = max(1.-smooth(1.6,2.4,v),smooth(12.68,13.,v))
            uv = ((u-8)*.048, v*.025)
            current.append(cloth.stitch(p,uv,(0.,trim,0.,min(1.,ao)),weights))
            if i and previous:
                cloth.faces.append((previous[i-1],previous[i],current[i],current[i-1]))
        previous = current
    # Blend across nearby triangles on the jacket to remove sharp creases
    # where the loose folds bridge a sleeve. The face binding stays pinned.
    stride = WIDTH + 1
    # Fair the slack around the collar. A little more tension at the
    # nape avoids inverted quads when the wearer turns to a visitor.
    for _ in range(10):
        xyz = list(cloth.xyz)
        for j in range(2,LENGTH):
            for i in range(WIDTH):
                k = j*stride+i
                a = 2.*math.pi*i/WIDTH
                slack = .18 + .62*smooth(-.84,.12,math.cos(a))*smooth(6.,8.,.2*j)
                neighbours = (cloth.xyz[k-stride]+cloth.xyz[k+stride]
                            +cloth.xyz[j*stride+(i+1)%WIDTH]+cloth.xyz[j*stride+(i-1)%WIDTH])
                xyz[k] = cloth.xyz[k].lerp(neighbours*.25,slack)
            xyz[j*stride+WIDTH] = xyz[j*stride]
        cloth.xyz = xyz
    for _ in range(7):
        weights = list(cloth.weights)
        for j in range(10,LENGTH+1):
            for i in range(WIDTH):
                index = j*stride+i
                near = [index,index-stride,j*stride+(i+1)%WIDTH,j*stride+(i-1)%WIDTH]
                if j<LENGTH:
                    near.append(index+stride)
                row = defaultdict(float)
                for k in near:
                    for key, amount in cloth.weights[k].items():
                        row[key] += amount/len(near)
                weights[index] = row
            weights[j*stride+WIDTH] = weights[j*stride]
        cloth.weights = weights
    # Smooth the centre-back seam while retaining a UV split for the twill.
    cloth.export(source["hijab"],"models/hospital/scarf.glb",stride)


if __name__ == "__main__":
    scarf()
