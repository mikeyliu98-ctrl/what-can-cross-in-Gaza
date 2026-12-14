"""Extract only the head and hands of the CC0 MakeHuman mesh into Y-up OBJs."""
from pathlib import Path
import sys
import numpy as np

verts = [(0.,0.,0.)]
faces = []
group = ""
for line in Path(sys.argv[1]).read_text().splitlines():
    if line.startswith("v "):
        verts.append(tuple(map(float, line.split()[1:4])))
    if line.startswith("g "):
        group = line.split()[1]
    if line.startswith("f ") and group == "body":
        faces.append([int(v.split("/")[0]) for v in line.split()[1:]])
v = np.array(verts)

def export(name, points, mask):
    selected = [f for f in faces if all(mask[i] for i in f)]
    ids = sorted({i for face in selected for i in face})
    mapping = {i:j for j,i in enumerate(ids,1)}
    normals = np.zeros_like(v)
    for face in selected:
        a,b,c = points[face[:3]]
        normals[face] += np.cross(b-a,c-a)
    normals /= np.maximum(1e-10,np.linalg.norm(normals,axis=1,keepdims=True))
    with open("people/"+name+".obj","w") as out:
        print("# Derived from MakeHuman base.obj, CC0 1.0",file=out)
        for group, data in [("v",points),("vn",normals)]:
            for i in ids:
                print(group,*("%0.6f"%val for val in data[i]),file=out)
        for face in selected:
            print("f",*(f"{mapping[i]}//{mapping[i]}" for i in face),file=out)

export("head",(v-[0,7.284,.5]) * [-.11,.11,-.11],v[:,1]>5.85)
for side, name in [(1,"right"),(-1,"left")]:
    p = (v-[side*4.312,2.452,1.757])*[.1,.1,-.1]
    export(name, p, (v[:,0]*side>3.61) & (v[:,2]>1.37) & (v[:,1]<2.94))
