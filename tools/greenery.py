"""Generate offline planted terrain and vegetation anchors.

Run from the project root with osmium, NumPy, Shapely 2.1+ and GEOS
3.10+ using the January 2023 extract documented in data/README.md.
Geometry © OpenStreetMap contributors, ODbL 1.0.

Each entry in data/greenery.json represents one 160 m block. The three
lists hold ground patches, tree locations and herb/scrub locations. Patch
coordinates are decimetres packed into integers and planting locations
are metre cells. The surface types come from tagged closed ways. All plant
positions, species, spacing, crop rows and extra wild verges are invented.
"""

import argparse
import collections
import itertools
import json
import math
from pathlib import Path
import re
import zipfile

import numpy as np
import osmium
import shapely as geom


CELL = 160
FARM, ORCHARD, PARK, PITCH = range(4)
TYPES = {
    "landuse": {
        "farmland": FARM, "orchard": ORCHARD, "grass": PARK,
        "meadow": PARK, "plant_nursery": ORCHARD,
    },
    "leisure": {"park": PARK, "garden": PARK, "nature_reserve": PARK, "pitch": PITCH},
    "natural": {"wood": PARK, "grassland": PARK},
}


def read(name):
    return json.loads(Path("data", name + ".json").read_text())


def pairs(flat):
    return list(zip(flat[::2], flat[1::2]))


def game_clearance():
    # Keep every interpreted monument, approach and temporary delivery stand clear.
    for site in read("landmarks"):
        r = math.hypot(site["width"], site["depth"]) / 2 + 11
        yield geom.Point(site["x"], site["z"]).buffer(r, 6)
    for mark in read("places"):
        r = {"square": 35, "port": 112, "stadium": 85, "cemetery": 76}.get(mark["kind"], 18)
        yield geom.Point(mark["x"], mark["z"]).buffer(r, 8)
        yield geom.Point(mark["entrance"]).buffer(12, 6)
    for _, x, z, *_ in read("walks"):
        yield geom.Point(x, z).buffer(6, 6)
    route = Path("dispatch_route.gd").read_text()
    coords = re.findall(r"Vector2\(([-.\d]+),\s*([-.\d]+)\)", route.split("func frame")[0])
    yield geom.LineString([(float(x), float(z)) for x, z in coords]).buffer(14, 6)
    # The historic quarter has its own continuous stone paving.
    yield geom.Polygon([(420+405*math.cos(i*math.tau/32), 520+455*math.sin(i*math.tau/32)) for i in range(32)])


def mapped_areas(pbf, land):
    ways = osmium.FileProcessor(pbf, osmium.osm.NODE | osmium.osm.WAY).with_locations()
    ways.with_filter(osmium.filter.KeyFilter(*TYPES.keys(), "amenity", "water"))
    for way in ways:
        if not way.is_way() or not way.is_closed() or len(way.nodes) < 4:
            continue
        first = way.nodes[0].location
        if not first.valid() or not (34.35 < first.lon < 34.58 and 31.4 < first.lat < 31.62):
            continue
        points = [(round((n.lon - 34.46) * 95000, 1), round((31.51 - n.lat) * 110900, 1))
                  for n in way.nodes if n.location.valid()]
        if len(points) < 4:
            continue
        shape = geom.Polygon(points).buffer(0).intersection(land)
        if shape.area < 24:
            continue
        # Finer uses such as a playing field take precedence over a larger park.
        for tag in ("leisure", "natural", "landuse"):
            kind = TYPES[tag].get(way.tags.get(tag))
            if kind is not None:
                yield kind, shape
                break
        else:
            if way.tags.get("landuse") != "residential":
                yield None, shape


def city_masks():
    archive = zipfile.ZipFile("data/city.zip")
    data = json.loads(archive.read("index"))
    shore = geom.Polygon(pairs(data["coast"]) + [(-6200, -4400)]).buffer(0)
    land = geom.Polygon(pairs(data["boundary"])).difference(shore).buffer(-6)
    garden = read("streets")
    blocked = list(game_clearance())
    for key in archive.namelist():
        if key == "index":
            continue
        streets, buildings = json.loads(archive.read(key))
        for row in buildings:
            blocked.append(geom.Polygon(pairs(row[1:])).buffer(1.7, 1, join_style="mitre"))
        for index, (width, x0, z0, x1, z1) in enumerate(streets):
            a, b = np.array([x0, z0]), np.array([x1, z1])
            blocked.append(geom.LineString([a, b]).buffer(width / 2 + 3.2, 2))
            for side in (-1, 1):
                if str(index) + "_" + str(side) in garden.get(key, {}).get("garden", {}):
                    d = (b-a) / np.linalg.norm(b-a)
                    p = (a+b)*.5 + np.array([-d[1], d[0]]) * side * (width*.5+5.25)
                    blocked.append(geom.Point(p).buffer(6, 4))
    for rows in read("infill").values():
        blocked.extend(geom.Polygon(pairs(row[2:])).buffer(1.7, 1) for row in rows)
    return land, blocked


def axis(shape):
    ring = list(shape.minimum_rotated_rectangle.exterior.coords)
    a, b = max(itertools.pairwise(ring), key=lambda p: math.dist(*p))
    return round(math.degrees(math.atan2(b[1]-a[1], b[0]-a[0]))) % 180


def mesh(shape, x, z):
    # Triangulate once offline. Eliminate holes without a runtime polygon clipper.
    indices = []
    vertices = {}
    triangles = geom.constrained_delaunay_triangles(geom.set_precision(shape, .1))
    for tri in triangles.geoms:
        # The renderer expects clockwise rings in map coordinates, even
        # if a different GEOS version ordered the triangles differently.
        ring = tri.exterior
        coords = list(ring.coords)[:3]
        if ring.is_ccw:
            coords.reverse()
        for px, pz in coords:
            key = round((px-x)*10) + 1601 * round((pz-z)*10)
            indices.append(vertices.setdefault(key, len(vertices)))
    return [list(vertices), indices]


def parcel_tiles(kind, shape, masks, data):
    heading = axis(shape)
    x0, z0, x1, z1 = shape.bounds
    for i in range(math.floor(x0/CELL), math.ceil(x1/CELL)):
        for j in range(math.floor(z0/CELL), math.ceil(z1/CELL)):
            x, z = i * CELL, j * CELL
            cut = shape.intersection(geom.box(x, z, x+CELL, z+CELL))
            if cut.area < 12:
                continue
            hits = masks.query(cut, predicate="intersects")
            if len(hits):
                cut = cut.difference(geom.union_all(masks.geometries[hits]))
            for part in geom.get_parts(cut):
                if part.area < 16:
                    continue
                vertices, indices = mesh(part.simplify(.65), x, z)
                if vertices:
                    data[f"{i}_{j}"][0].append([kind, heading, vertices, indices])


def sow(data, land, shapes, forbidden):
    # Seed in world space for continuity across block boundaries. Quantize
    # before testing so no rounding step can move a tree into a building.
    rng = np.random.default_rng(2023)
    x, z = np.meshgrid(np.arange(-6200, 4400, 9), np.arange(-4400, 4200, 9))
    x = x.ravel() + rng.integers(-2, 3, x.size)
    z = z.ravel() + rng.integers(-2, 3, z.size)
    inside = geom.contains_xy(land, x+.5, z+.5)
    x, z = x[inside], z[inside]
    kind = np.full(x.shape, -1)
    for k in (FARM, ORCHARD, PARK, PITCH):
        shape = geom.union_all(shapes[k])
        geom.prepare(shape)
        kind[geom.contains_xy(shape, x+.5, z+.5)] = k
    # Additional low scrub in untended lots, with a much sparser mix of
    # shade trees than in parks. Tagged sports pitches remain entirely open.
    tree, shrub = np.zeros(x.shape), np.zeros(x.shape)
    for k, chance_tree, chance_scrub in [(-1, .028, .114), (FARM, .046, .32),
                                          (ORCHARD, .60, .24), (PARK, .44, .48)]:
        tree[kind==k] = chance_tree
        shrub[kind==k] = chance_scrub
    pick = rng.random(x.size)
    keep = pick < tree+shrub
    x, z, woody = x[keep], z[keep], (pick < tree)[keep]
    points = geom.points(x+.5, z+.5)
    hits = forbidden.query(points, predicate="dwithin", distance=np.where(woody, 3.8, 2.6))
    available = np.ones(x.size, dtype=bool)
    available[hits[0]] = False
    for px, pz, tree_here in zip(x[available], z[available], woody[available]):
        key = f"{px//CELL}_{pz//CELL}"
        data[key][1 if tree_here else 2].append(int(px % CELL + CELL*(pz % CELL)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("extract", help="Path to the 1 January 2023 .osm.pbf")
    args = parser.parse_args()
    land, excluded = city_masks()
    areas = collections.defaultdict(list)
    for kind, poly in mapped_areas(args.extract, land):
        areas[kind].append(poly)
    masks = geom.STRtree(excluded + areas[None])
    result = collections.defaultdict(lambda: [[], [], []])
    # Preserve the orientation of individual fields and disjoint parcel edges.
    taken = geom.Polygon()
    for kind in (PITCH, PARK, ORCHARD, FARM):
        for shape in sorted(areas[kind], key=lambda s: s.area):
            remaining = shape.difference(taken)
            if remaining.area >= 16:
                parcel_tiles(kind, remaining, masks, result)
                taken = taken.union(shape)
    sow(result, land, areas, masks)
    out = Path("data/greenery.json")
    out.write_text(json.dumps(result, separators=(",", ":"), sort_keys=True) + "\n")
    print(len(result), "tiles,", *(sum(len(v[i]) for v in result.values()) for i in range(3)),
          "ground patches, trees and ground-cover clusters")


if __name__ == "__main__":
    main()
