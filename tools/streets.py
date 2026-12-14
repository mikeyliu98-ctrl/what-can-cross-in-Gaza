"""Rebuild parking, pavements and roadside details from data/city.zip. Requires Shapely 2.x."""
from collections import defaultdict
import json
import random
from pathlib import Path
from zipfile import ZipFile

from shapely import LineString, Polygon, get_parts, STRtree


def rectangle(center, along, across):
    return Polygon([(p.real, p.imag) for p in (center+along+across, center+along-across,
                                               center-along-across, center-along+across)])


def plan():
    obstacles = []
    slots = []
    verges = []
    rng = random.Random(41)
    with ZipFile("data/city.zip") as city:
        for tile in sorted(set(city.namelist()) - {"index"}):
            roads, buildings = json.loads(city.read(tile))
            for building in buildings:
                obstacles.append(Polygon(zip(building[1::2], building[2::2])))
            for index, (width, x, y, end_x, end_y) in enumerate(roads):
                start, end = complex(x, y), complex(end_x, end_y)
                length = abs(end - start)
                if length == 0:
                    continue
                direction = (end - start) / length
                side = direction * 1j  # dir.cross(UP) in block.gd
                obstacles.append(rectangle((start+end)/2, direction*length/2, side*width/2))
                if width >= 6 and length > 12:
                    for side_sign in [-1, 1]:
                        verges.append((tile, str(index), side_sign, start, direction, width, length))
                    slots.append((tile, str(index), start+side*(width/2+1), direction))

    tree = STRtree(obstacles)
    changes = defaultdict(lambda: {"parking": {}, "walk": {}, "garden": {}})
    reserved = defaultdict(list)
    moved = skipped = 0
    for tile, index, curb, direction in slots:
        # Keep the wheels off the road and leave space before the first tree.
        for distance in (5.25, 6.5, 3.75, 7.15):
            center = curb + direction*distance
            body = rectangle(center, direction*2.15, direction*.94j)
            if tree.query(body, predicate="intersects").size:
                continue
            key = int(center.real // 8), int(center.imag // 8)
            if any(body.intersects(other) for other in reserved[key]):
                continue
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    reserved[key[0]+dx, key[1]+dy].append(body)
            if distance != 5.25:
                changes[tile]["parking"][index] = distance
                moved += 1
            break
        else:
            changes[tile]["parking"][index] = 0
            skipped += 1
    print(f"{len(slots)} potential slots, {moved} moved, {skipped} blocked")
    plots = defaultdict(list)
    trims = gardens = 0
    for tile, index, sign, start, direction, width, length in verges:
        side = sign * direction * 1j
        curb = start + side * (width/2 + 1)
        a = curb + direction * 1.1
        b = curb + direction * (length-1.1)
        line = LineString([(a.real, a.imag), (b.real, b.imag)])
        hits = tree.query(line, predicate="intersects")
        if hits.size:
            clipped = line
            for hit in hits:
                clipped = clipped.difference(obstacles[hit].buffer(.75, quad_segs=2))
            spans = []
            for part in get_parts(clipped):
                if part.length > .6:
                    spans.append([round(line.project(point)+1.1, 2) for point in part.boundary.geoms])
            changes[tile]["walk"][index+"_"+str(sign)] = spans
            trims += 1
        if length < 15 or rng.random() > .52:
            continue
        center = start + direction*length/2 + side*(width/2+5.25)
        plot = rectangle(center, direction*4.2, side*2.7)
        if tree.query(plot, predicate="intersects").size:
            continue
        key = int(center.real // 12), int(center.imag // 12)
        # Keep plots out of the street even if a neighbouring road has a parked vehicle.
        if tree.query(plot, predicate="dwithin", distance=2.2).size:
            continue
        if any(plot.intersects(other) for other in plots[key]):
            continue
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                plots[key[0]+dx, key[1]+dy].append(plot)
        changes[tile]["garden"][index+"_"+str(sign)] = rng.randrange(6)
        gardens += 1
    print(f"{trims} pavements trimmed, {gardens} roadside plots")
    return changes


if __name__ == "__main__":
    Path("data/streets.json").write_text(json.dumps(plan(), sort_keys=True, separators=(",", ":"))+"\n")
