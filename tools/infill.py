"""Fill unmapped gaps in the Old City's dense fabric with low houses.

OpenStreetMap had no footprints for many courtyard houses and shops in
the historic core in 2023, so the walking map showed bare sand where
there were buildings. This script finds those gaps and lays out low
houses (1 to 3 floors) on a grid aligned to the nearest street, leaving
alleys between them. It only fills land that is:

- inside the Old City ellipse used by block.gd,
- surrounded by mapped buildings (at least 7 footprint centroids within 35 m),
- at least 2.2 m clear of every mapped street edge and 0.8 m from footprints,
- away from the six landmark sites, the places in places.json, and the
  open grounds (squares, stadiums, cemeteries).

In wartime each house takes the most common UNOSAT damage level of the
mapped buildings within 30 m. Writes data/infill.json, keyed by tile, with
rows [floors, damage level, x0, z0, x1, z1, ...]. Run from the project root
with Python 3.11+ and shapely 2.x:  python3 tools/infill.py
"""
import json
import math
import random
import zipfile
from collections import Counter

import shapely
from shapely.geometry import Point, Polygon, LineString, box
from shapely import affinity

CENTER = (420.0, 520.0)
RADII = (390.0, 440.0)
CELL = 160


def in_old_city(x, z):
    return ((x - CENTER[0]) / RADII[0]) ** 2 + ((z - CENTER[1]) / RADII[1]) ** 2 < 1.0


def taken_tree_hit(lot, taken):
    grown = lot.buffer(.9)
    return any(grown.intersects(t) for t in taken if t.centroid.distance(lot.centroid) < 20)


def main():
    city = zipfile.ZipFile("data/city.zip")
    names = set(city.namelist())
    damage = json.load(open("data/damage.json"))
    landmarks = json.load(open("data/landmarks.json"))
    places = json.load(open("data/places.json"))

    footprints, streets, levels = [], [], []
    tiles = [(tx, tz) for tx in range(-2, 8) for tz in range(-1, 8)]
    for tx, tz in tiles:
        key = f"{tx}_{tz}"
        if key not in names:
            continue
        data = json.loads(city.read(key))
        tile_damage = damage.get(key, {}).get("b", {})
        for i, row in enumerate(data[1]):
            pts = [(row[j], row[j + 1]) for j in range(1, len(row), 2)]
            if len(pts) < 3:
                continue
            poly = Polygon(pts).buffer(0)
            footprints.append(poly)
            levels.append((poly.centroid, int(tile_damage.get(str(i), 0))))
        for row in data[0]:
            line = LineString([(row[1], row[2]), (row[3], row[4])])
            streets.append(line.buffer(row[0] * 0.5 + 2.2, cap_style="flat").union(
                line.buffer(row[0] * 0.5 + 1.2)))

    blocked = [shapely.union_all(footprints).buffer(.8), shapely.union_all(streets)]
    for site in landmarks:
        rect = box(-site["width"] / 2 - 10, -site["depth"] / 2 - 14, site["width"] / 2 + 10, site["depth"] / 2 + 14)
        rect = affinity.rotate(rect, -site["yaw"], origin=(0, 0))
        blocked.append(affinity.translate(rect, site["x"], site["z"]))
    for place in places:
        r = 70 if place["kind"] in ("square", "stadium", "cemetery", "port") else 18
        blocked.append(Point(place["x"], place["z"]).buffer(r))
        if "entrance" in place:
            blocked.append(Point(*place["entrance"]).buffer(10))
    blocked = shapely.union_all(blocked)
    centroids = shapely.STRtree([c for c, _ in levels])
    street_tree = shapely.STRtree(streets)

    rng = random.Random(2023)
    houses = {}
    total = 0
    step = 5.0
    x0, x1 = CENTER[0] - RADII[0], CENTER[0] + RADII[0]
    z0, z1 = CENTER[1] - RADII[1], CENTER[1] + RADII[1]
    taken = []
    z = z0
    while z < z1:
        x = x0
        while x < x1:
            cx, cz = x + step / 2, z + step / 2
            x += step
            if not in_old_city(cx, cz):
                continue
            here = Point(cx, cz)
            near = centroids.query(here.buffer(35))
            if len(near) < 7:
                continue
            # Align the lot with the nearest street.
            idx = street_tree.nearest(here)
            line = streets[idx]
            edge = line.exterior if hasattr(line, "exterior") else line
            p = edge.interpolate(edge.project(here))
            q = edge.interpolate(edge.project(here) + 1.0)
            angle = math.degrees(math.atan2(q.y - p.y, q.x - p.x))
            ox, oz = rng.uniform(-1, 1), rng.uniform(-1, 1)
            lot = None
            for w, d in ((rng.uniform(8.0, 11.0), rng.uniform(7.5, 10.0)), (rng.uniform(6.0, 7.5), rng.uniform(6.0, 7.5)), (5.0, 5.0)):
                trial = affinity.rotate(box(-w / 2, -d / 2, w / 2, d / 2), angle, origin=(0, 0))
                trial = affinity.translate(trial, cx + ox, cz + oz)
                if not trial.intersects(blocked) and not taken_tree_hit(trial, taken):
                    lot = trial
                    break
            if lot is None:
                continue
            taken.append(lot)
            found = [levels[i][1] for i in near if levels[i][0].distance(here) < 30]
            level = Counter(found).most_common(1)[0][0] if found else 0
            floors = rng.choice([1, 2, 2, 2, 3, 3])
            ring = list(lot.exterior.coords)[:-1]
            tile = f"{math.floor(cx / CELL)}_{math.floor(cz / CELL)}"
            row = [floors, level]
            for px, pz in ring:
                row += [round(px, 1), round(pz, 1)]
            houses.setdefault(tile, []).append(row)
            total += 1
        z += step
    json.dump(houses, open("data/infill.json", "w"), separators=(",", ":"))
    print(total, "houses in", len(houses), "tiles")


if __name__ == "__main__":
    main()
