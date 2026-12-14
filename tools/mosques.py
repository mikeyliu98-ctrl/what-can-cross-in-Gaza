"""Join historic OSM mosque tags to exported building indices without moving any outlines."""
import json
import sys
import zipfile
from collections import defaultdict

import osmium
from shapely import Point, Polygon, STRtree


def xy(node):
    return ((node.lon - 34.46) * 95000, (31.51 - node.lat) * 110900)


def locations(path):
    reader = osmium.FileProcessor(path).with_locations()
    reader.with_filter(osmium.filter.KeyFilter("building", "amenity"))
    for obj in reader:
        if obj.tags.get("building") != "mosque" and not (
            obj.tags.get("amenity") == "place_of_worship" and obj.tags.get("religion") == "muslim"
        ):
            continue
        if obj.is_node():
            yield Point(xy(obj))
        elif obj.is_way() and len(obj.nodes) > 3 and all(n.location.valid() for n in obj.nodes):
            yield Polygon([xy(n) for n in obj.nodes]).representative_point()


def main(path):
    buildings, keys = [], []
    with zipfile.ZipFile("data/city.zip") as archive:
        for tile in archive.namelist():
            if tile == "index":
                continue
            for index, row in enumerate(json.loads(archive.read(tile))[1]):
                buildings.append(Polygon(list(zip(row[1::2], row[2::2]))))
                keys.append((tile, index))
    tree = STRtree(buildings)
    result = defaultdict(set)
    for point in locations(path):
        hits = tree.query(point, predicate="within")
        if len(hits) == 1:
            tile, index = keys[hits[0]]
            result[tile].add(index)
    with open("data/mosques.json", "w") as out:
        json.dump({k: sorted(v) for k, v in result.items()}, out, sort_keys=True)
        out.write("\n")


if __name__ == "__main__":
    main(sys.argv[1])
