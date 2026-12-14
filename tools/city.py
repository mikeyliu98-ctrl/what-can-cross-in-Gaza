"""Build the offline, projected city database. See data/README.md for source and license."""
import collections
import itertools
import json
import math
import sys
import zipfile

import osmium
from shapely import LineString, MultiLineString, box, line_merge, Polygon

# Local tangent-plane approximation, east and south in metres.
def xy(lon, lat):
    return (round((lon - 34.46) * 95000, 1), round((31.51 - lat) * 110900, 1))


def flatten(coords):
    return list(itertools.chain.from_iterable((round(x, 1), round(y, 1)) for x, y in coords))


def tile(point):
    return "%s_%s" % tuple(math.floor(n / 160) for n in point)


def parts(geom):
    return getattr(geom, "geoms", [geom])


widths = {"motorway": 13, "trunk": 12, "primary": 11, "secondary": 9,
          "tertiary": 8, "residential": 6, "unclassified": 6, "living_street": 5,
          "road": 5, "service": 4, "track": 3, "path": 2, "pedestrian": 3,
          "footway": 2, "steps": 2, "cycleway": 2}
bounds = Polygon([(-6200,-4400),(3250,-4400),(4400,-1200),(2350,4000),(-6200,4200)])
tiles = collections.defaultdict(lambda: [[], []])
coast, roads = [], []
buildings = 0
length = 0
reader = osmium.FileProcessor(sys.argv[1]).with_locations()
reader.with_filter(osmium.filter.KeyFilter("highway","building","natural","place"))
for way in reader:
    if way.is_node() and way.tags.get("place") in ("neighbourhood","suburb","quarter","city","town","village"):
        x,y = xy(way.lon, way.lat)
        if abs(x)<6200 and abs(y)<5700:
            print(way.tags.get("name:en",way.tags.get("name")),x,y,flush=True)
    if not way.is_way() or len(way.nodes)<2:
        continue
    first = way.nodes[0]
    if not first.location.valid() or not (34.35 < first.lon < 34.58 and 31.4 < first.lat < 31.62):
        continue
    pts = [xy(n.lon,n.lat) for n in way.nodes if n.location.valid()]
    if len(pts)<2:
        continue
    if way.tags.get("natural")=="coastline":
        coast.append(pts)
    elif "building" in way.tags and len(pts)>=4 and pts[0]==pts[-1]:
        poly = Polygon(pts).simplify(.35)
        if poly.area < 10 or not poly.is_valid or not bounds.intersects(poly):
            continue
        levels = way.tags.get("building:levels","")
        floor = min(16, int(levels)) if levels.isdigit() else 0
        tiles[tile(poly.centroid.coords[0])][1].append([floor, *flatten(list(poly.exterior.coords)[:-1])])
        buildings += 1
    elif "highway" in way.tags and way.tags.get("area")!="yes":
        w = widths.get(way.tags["highway"].removesuffix("_link"))
        if not w:
            continue
        for line in parts(LineString(pts).intersection(bounds)):
            if line.length<1:
                continue
            line = line.simplify(.55)
            length += line.length
            roads.append([w, *flatten(line.coords)])
            coords = list(line.segmentize(42).coords)
            for a,b in itertools.pairwise(coords):
                if math.dist(a,b)>0.25:
                    tiles[tile([(i+j)/2 for i,j in zip(a,b)])][0].append([w,*flatten((a,b))])

shore = max(parts(line_merge(MultiLineString(coast)).intersection(bounds)),key=lambda g:g.length)
edge = list(shore.simplify(.85).coords)
if edge[0][1]>edge[-1][1]:
    edge.reverse()
print("Coast endpoints",edge[0],edge[-1],len(edge))
print(len(tiles),"tiles",buildings,"buildings",len(roads),"ways",round(length/1000,1),"km")
with zipfile.ZipFile("data/city.zip","w",zipfile.ZIP_DEFLATED) as db:
    def write(name, value):
        db.writestr(name,json.dumps(value,separators=(",",":")))
    write("index",{"roads":roads,"coast":flatten(edge),"boundary":flatten(list(bounds.exterior.coords)[:-1])})
    for k,data in tiles.items():
        write(k,data)
