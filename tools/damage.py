"""Match UNOSAT damage assessments to the game's buildings and streets.

Inputs (both from UNOSAT via HDX, see data/README.md):
  1. Gaza Strip Comprehensive Damage Assessment, 11 October 2025 (building damage sites)
  2. Gaza Strip Road Network Comprehensive Damage Assessment, 29 May 2024

Run from the project root with pyogrio, shapely 2.x and pyproj:
  python3 tools/damage.py SITES.gdb ROADS.gdb
Writes data/damage.json: for each 160 m tile, building and street indices
(matching city.zip) with a level: 1 possible, 2 moderate, 3 severe, 4 destroyed.
"""
import json
import sys
import zipfile

import numpy as np
import pyogrio
import shapely
from pyproj import Transformer


def xy(lon, lat):
    return (lon - 34.46) * 95000, (31.51 - lat) * 110900


# UNOSAT Main_Damage_Site_Class: 1 destroyed, 2 severe, 3 moderate, 4 and 11 possible, 6 none.
SITE_LEVEL = {1: 4, 2: 3, 3: 2, 4: 1, 11: 1}
# Road Classification as labelled by UNHabitat_DL: 5 destroyed, 3 severely, 1/2/6 moderately affected.
ROAD_LEVEL = {5: 4, 3: 3, 1: 2, 2: 2, 6: 2}


def main(sites_path, roads_path):
    sites = pyogrio.read_dataframe(sites_path, layer="Damage_Sites_GazaStrip_20251011")
    latest = sites["Main_Damage_Site_Class_14"].fillna(sites["Main_Damage_Site_Class"]).astype(int)
    levels = latest.map(SITE_LEVEL).fillna(0).astype(int).to_numpy()
    px, pz = xy(shapely.get_x(sites.geometry.values), shapely.get_y(sites.geometry.values))
    keep = levels > 0
    points = shapely.points(px[keep], pz[keep])
    point_levels = levels[keep]
    point_tree = shapely.STRtree(points)

    roads = pyogrio.read_dataframe(roads_path)
    to_ll = Transformer.from_crs("EPSG:3857", "EPSG:4326", always_xy=True)
    lines, line_levels = [], []
    for geom, cls in zip(roads.geometry.values, roads["Classification"].fillna(0).astype(int)):
        level = ROAD_LEVEL.get(cls, 0)
        if not level or geom is None:
            continue
        for part in shapely.get_parts(geom):
            c = shapely.get_coordinates(part)
            lon, lat = to_ll.transform(c[:, 0], c[:, 1])
            gx, gz = xy(np.asarray(lon), np.asarray(lat))
            lines.append(shapely.linestrings(np.column_stack([gx, gz])))
            line_levels.append(level)
    line_tree = shapely.STRtree(lines)
    line_levels = np.array(line_levels)

    city = zipfile.ZipFile("data/city.zip")
    out = {}
    for name in city.namelist():
        if name == "index":
            continue
        streets, buildings = json.loads(city.read(name))
        entry = {}
        if buildings:
            polys = [shapely.Polygon(np.array(row[1:]).reshape(-1, 2)).buffer(1.5) for row in buildings]
            pairs = point_tree.query(polys, predicate="intersects")
            worst = {}
            for b, p in zip(*pairs):
                worst[int(b)] = max(worst.get(int(b), 0), int(point_levels[p]))
            if worst:
                entry["b"] = worst
        if streets:
            mids = [shapely.Point((r[1] + r[3]) / 2, (r[2] + r[4]) / 2) for r in streets]
            idx, dist = line_tree.query_nearest(mids, max_distance=6, return_distance=True, all_matches=False)
            worst = {}
            for s, l in zip(*idx):
                worst[int(s)] = max(worst.get(int(s), 0), int(line_levels[l]))
            if worst:
                entry["r"] = worst
        if entry:
            out[name] = entry
    with open("data/damage.json", "w") as f:
        json.dump(out, f, separators=(",", ":"))
    total = sum(len(e.get("b", {})) for e in out.values())
    print("tiles", len(out), "buildings matched", total)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
