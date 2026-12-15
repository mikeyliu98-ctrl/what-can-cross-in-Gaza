"""Rebuild the offline walking graph and ten journal walks. Run from the
project root with Python 3.11+ and Shapely 2.x. Derived from the historical
city.zip map, © OpenStreetMap contributors, ODbL 1.0. See data/README.md.
"""
import itertools
import json
import struct
import zipfile
from collections import defaultdict
from pathlib import Path

import shapely as geo
from shapely import affinity

def read(name):
    return json.loads(Path("data",name+".json").read_text())

def polygon(row,start):
    return geo.Polygon(list(zip(row[start::2],row[start+1::2])))

def segments():
    buildings = []
    with zipfile.ZipFile("data/city.zip") as archive:
        data=json.loads(archive.read("index"))
        for key in archive.namelist():
            if key!="index":
                buildings.extend(polygon(b,1) for b in json.loads(archive.read(key))[1])
    for tile in read("infill").values():
        buildings.extend(polygon(b,2) for b in tile)
    for m in read("landmarks"):
        w,d=m["width"]/2,m["depth"]/2
        buildings.append(affinity.translate(affinity.rotate(geo.box(-w,-d,w,d),-m["yaw"]),m["x"],m["z"]))
    boundaries=polygon(data["boundary"],0).difference(polygon(data["coast"]+[-6200,-4400],0)).buffer(-.28)
    # Node every intersection before subdividing streets. The compact original
    # polylines no longer have an explicit vertex at each junction.
    roads=[geo.LineString(list(zip(row[1::2],row[2::2]))) for row in data["roads"]]
    parts=geo.get_parts(geo.union_all(roads,grid_size=.1).intersection(boundaries))
    edges=set()
    for part in parts:
        if part.geom_type!="LineString": continue
        coords=[(round(x,1),round(z,1)) for x,z in part.segmentize(24.).coords]
        for a,b in itertools.pairwise(coords):
            if a!=b: edges.add(tuple(sorted((a,b))))
    edges=sorted(edges)
    # The simplified street database occasionally crosses a building.
    # Retain short, unobstructed sections so neither pins nor routes land inside.
    index=geo.STRtree(buildings)
    collisions=index.query(geo.linestrings(edges),predicate="dwithin",distance=.66)
    bad=set(collisions[0])
    print("Road pieces",len(edges),"outside clearance",len(bad))
    return [edge for i,edge in enumerate(edges) if i not in bad]

def component(neighbours):
    unseen=set(neighbours)
    biggest=set()
    while unseen:
        root=unseen.pop()
        seen={root}
        stack=[root]
        while stack:
            for n in neighbours[stack.pop()]:
                if n in unseen:
                    unseen.remove(n)
                    seen.add(n)
                    stack.append(n)
        if len(seen)>len(biggest): biggest=seen
    return biggest

def main():
    edges=segments()
    neighbours=defaultdict(list)
    for a,b in edges:
        neighbours[a].append(b)
        neighbours[b].append(a)
    largest=component(neighbours)
    print("Connected",len(largest),"of",len(neighbours))
    # Keep isolated street sections for custom pins. A path is only shown
    # between points in the same component, never across a gap in the map.
    ids={point:i for i,point in enumerate(sorted(neighbours))}
    walks=[]
    # Fix the authored stops to playtested locations. Report a map change
    # instead of silently shifting a page to the other side of a building.
    for walk,story in zip(read("walks"),read("trails"),strict=True):
        targets=[tuple(row["at"]) for row in story["steps"]]
        if story["district"]!=walk[0] or len(targets)!=3 or not largest.issuperset(targets):
            raise ValueError(f"Check the three journal stops in {walk[0]}")
        walks.append([ids[q] for q in targets])
    with zipfile.ZipFile("data/footways.zip","w") as archive:
        def write(name,data):
            archive.writestr(zipfile.ZipInfo(name),data,compress_type=zipfile.ZIP_DEFLATED,compresslevel=9)
        write("points",b"".join(struct.pack("<ff",*p) for p in ids))
        write("links",b"".join(struct.pack("<II",ids[a],ids[b]) for a,b in edges))
        write("walks",json.dumps(walks,separators=(",",":")))

if __name__=="__main__":
    main()
