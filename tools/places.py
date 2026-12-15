"""Place the city's other named landmarks on the walking map.

The six Old City visits in data/landmarks.json have their own models
(landmark.gd); this list covers places across the rest of the city.

Locations are the coordinates of the English Wikipedia articles (queried
December 2026). Matches are inferred from the size and proximity of
OpenStreetMap footprints in data/city.zip. Entrances are game-specific
placements on unobstructed edges near mapped streets. Run from the
project root with Python 3.11+ and shapely 2.x:  python3 tools/places.py
"""
import json
import math
import zipfile

import shapely
from shapely.ops import nearest_points

# name, Arabic name, kind, lat, lon, search radius in metres, description
LANDMARKS = [
    ("Katib al-Wilaya Mosque", "مسجد كاتب الولاية", "mosque", 31.5039, 34.4623, 30,
     "Old City mosque whose minaret stands beside the church of Saint Porphyrius"),
    ("Ibn Uthman Mosque", "جامع ابن عثمان", "mosque", 31.499889, 34.469375, 40,
     "Mamluk mosque in Shuja'iyya"),
    ("Ibn Marwan Mosque", "مسجد علي بن مروان", "mosque", 31.504164, 34.469014, 35,
     "Mosque and shrine of Ali ibn Marwan"),
    ("Aybaki Mosque", "مسجد الأيبكي", "mosque", 31.508349, 34.468601, 35,
     "Mamluk mosque in the Tuffah quarter"),
    ("Mahkamah Mosque", "مسجد المحكمة", "mosque", 31.50194444, 34.46972222, 35,
     "Mamluk mosque in Shuja'iyya, later used as a courthouse"),
    ("Zafar Dimri Mosque", "مسجد الظفر دمري", "mosque", 31.5011, 34.4673, 35,
     "Mamluk mosque in Shuja'iyya"),
    ("Al-Saqqa House", "بيت السقا", "house", 31.5006, 34.4681, 30,
     "Ottoman merchant house in Shuja'iyya"),
    ("Al-Ghussein House", "بيت الغصين", "house", 31.505596, 34.465806, 30,
     "Ottoman family house in the Old City"),
    ("Central Archives", "أرشيف غزة المركزي", "civic", 31.50694444, 34.46, 40,
     "The municipality's archive of the city's records"),
    ("Palestine Square", "ميدان فلسطين", "square", 31.50611111, 34.46166667, 0,
     "Busy square beside the Old City, with shared taxis and market stalls"),
    ("Unknown Soldier's Square", "ساحة الجندي المجهول", "square", 31.519375, 34.44464444, 0,
     "Garden square on Omar al-Mukhtar Street with a memorial"),
    ("Al-Shifa Hospital", "مجمع الشفاء الطبي", "hospital", 31.52416667, 34.44416667, 80,
     "Gaza's largest hospital complex"),
    ("Al-Ahli Arab Hospital", "المستشفى الأهلي العربي", "hospital", 31.5049, 34.4615, 50,
     "Anglican hospital founded in 1882"),
    ("Al-Quds Hospital", "مستشفى القدس", "hospital", 31.50611111, 34.43055556, 60,
     "Palestine Red Crescent Society hospital in Tel al-Hawa"),
    ("Al-Rantisi Children's Hospital", "مستشفى الرنتيسي", "hospital", 31.53305556, 34.46027778, 60,
     "Specialist paediatric hospital"),
    ("Al-Nasr Children's Hospital", "مستشفى النصر للأطفال", "hospital", 31.53326994, 34.45880663, 60,
     "Children's hospital beside Al-Rantisi"),
    ("Islamic University of Gaza", "الجامعة الإسلامية", "university", 31.51311944, 34.44045556, 90,
     "Gaza's largest university, founded in 1978"),
    ("Al-Azhar University", "جامعة الأزهر", "university", 31.515, 34.43666667, 90,
     "University founded in 1991"),
    ("Rashad Shawa Cultural Center", "مركز رشاد الشوا الثقافي", "cultural", 31.5206, 34.443, 50,
     "Cultural centre with a library and theatre"),
    ("Holy Family Church", "كنيسة العائلة المقدسة", "church", 31.5240835, 34.45199304, 40,
     "Gaza's Catholic parish church"),
    ("Palestine Stadium", "ملعب فلسطين", "stadium", 31.52205556, 34.45141667, 0,
     "The city's main football stadium"),
    ("Yarmouk Stadium", "ملعب اليرموك", "stadium", 31.51530556, 34.45575, 0,
     "Football ground in the city centre"),
    ("Port of Gaza", "ميناء غزة", "port", 31.52521389, 34.43106667, 0,
     "Fishing harbour"),
    ("Al Mathaf", "المتحف", "cultural", 31.5486, 34.4571, 50,
     "Seafront hotel with a museum of Gaza's archaeology"),
    ("Gaza War Cemetery", "مقبرة غزة الحربية", "cemetery", 31.5118, 34.4822, 0,
     "Commonwealth cemetery from the First World War"),
]


def xy(lon, lat):
    return (lon - 34.46) * 95000, (31.51 - lat) * 110900


def entrance(poly, kind, streets, street_tree, obstacles, land):
    # Mirror the corner inset and the opening + frame in Block.landmark_building.
    points = list(poly.exterior.coords)[:-1]
    center = tuple(sum(axis) / len(points) for axis in zip(*points))
    inset = [shapely.LineString([p, center]).interpolate(.22).coords[0] for p in points]
    width = 3.2 if kind in ("hospital", "university", "cultural") else 2.4
    candidates = []
    for edge, b in enumerate(inset):
        a = inset[edge - 1]
        if math.dist(a, b) <= width + 1.01:
            continue
        mid = shapely.Point((a[0]+b[0])/2, (a[1]+b[1])/2)
        dx, dz = b[1]-a[1], a[0]-b[0]
        if dx*(mid.x-center[0]) + dz*(mid.y-center[1]) < 0:
            dx, dz = -dx, -dz
        n = math.hypot(dx, dz)
        approach = (round(mid.x+3*dx/n, 1), round(mid.y+3*dz/n, 1))
        inside = (mid.x-dx/n, mid.y-dz/n)
        # Allow room for the player's capsule outside, between the jambs,
        # and a full step inside. Reject shared walls and neighbouring lots.
        path = shapely.LineString([approach, inside]).buffer(.45)
        if not land.contains(path) or not poly.contains(shapely.Point(inside).buffer(.45)):
            continue
        if poly.distance(shapely.Point(approach)) < .45:
            continue
        if len(obstacles.query(path, predicate="intersects")) != 1:
            continue
        distance = streets[street_tree.nearest(mid)].distance(mid)
        candidates.append((distance, edge, approach, [round(mid.x, 2), round(mid.y, 2)]))
    if not candidates:
        raise ValueError(f"No walkable entrance at {poly.centroid}")
    return min(candidates)[1:]


def main():
    city = zipfile.ZipFile("data/city.zip")
    index = json.loads(city.read("index"))
    boundary = shapely.Polygon([(index["boundary"][i], index["boundary"][i + 1]) for i in range(0, len(index["boundary"]) - 1, 2)])
    water = shapely.Polygon(list(zip(index["coast"][::2], index["coast"][1::2])) + [(-6200, -4400)])
    land = boundary.difference(water)
    footprints, streets = [], []
    for name in city.namelist():
        if name == "index":
            continue
        rows, buildings = json.loads(city.read(name))
        for i, row in enumerate(buildings):
            pts = [(row[j], row[j + 1]) for j in range(1, len(row) - 1, 2)]
            if len(pts) >= 3:
                footprints.append((name, i, shapely.Polygon(pts)))
        for row in rows:
            streets.append(shapely.LineString([(row[1], row[2]), (row[3], row[4])]))
    tree = shapely.STRtree([f[2] for f in footprints])
    infill = json.load(open("data/infill.json"))
    lots = [shapely.Polygon(list(zip(row[2::2], row[3::2]))) for rows in infill.values() for row in rows]
    obstacles = shapely.STRtree([f[2] for f in footprints] + lots)
    street_tree = shapely.STRtree(streets)
    out = []
    used = set()
    # Leave the Old City visits and the footprints they replace alone.
    visits = json.load(open("data/landmarks.json"))
    for site in visits:
        for k, f in enumerate(footprints):
            if f[0] == site["tile"] and (f[1] == site.get("replace") or f[2].distance(shapely.Point(site["x"], site["z"])) < max(site["width"], site["depth"]) * .5):
                used.add(k)
    for name, ar, kind, lat, lon, radius, about in LANDMARKS:
        x, z = xy(lon, lat)
        here = shapely.Point(x, z)
        if not boundary.contains(here):
            print("outside play area:", name)
            continue
        entry = {"name": name, "ar": ar, "kind": kind, "about": about, "x": round(x, 1), "z": round(z, 1)}
        if radius:
            near = [k for k in tree.query(here.buffer(radius), predicate="intersects")
                    if k not in used and footprints[k][2].area >= 120]
            if kind in ("hospital", "university"):
                # Complexes: the main block is the largest nearby footprint.
                best = max(near, key=lambda k: footprints[k][2].area, default=None)
            else:
                # Article coordinates can sit tens of metres off, so weigh size
                # against distance: a landmark is usually the bigger building.
                best = max(near, key=lambda k: footprints[k][2].area / (1 + footprints[k][2].distance(here) / 15), default=None)
            if best is None:
                print("no footprint:", name)
            else:
                used.add(best)
                tile, i, poly = footprints[best]
                entry["tile"], entry["building"] = tile, i
                entry["area"] = round(poly.area)
                c = poly.centroid
                entry["x"], entry["z"] = round(c.x, 1), round(c.y, 1)
                entry["door"], entry["entrance"], entry["threshold"] = entrance(
                    poly, kind, streets, street_tree, obstacles, land)
        if "entrance" not in entry:
            at = shapely.Point(entry["x"], entry["z"] + 6)
            if not land.contains(at):
                # The port icon is offshore. Arrive on the waterfront facing it.
                at = nearest_points(here, land.buffer(-5))[1]
            entry["entrance"] = [round(at.x, 1), round(at.y, 1)]
        out.append(entry)
        print("%-32s %-12s %s" % (name, kind, entry.get("tile", "-") + ":" + str(entry.get("building", "")) + " area " + str(entry.get("area", ""))))
    with open("data/places.json", "w") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
