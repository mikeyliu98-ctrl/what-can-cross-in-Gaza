# Gaza City walking map

Map data © OpenStreetMap contributors. The derived database in city.zip is available under the Open Database License (ODbL) 1.0 at https://opendatacommons.org/licenses/odbl/1-0/ . See https://www.openstreetmap.org/copyright for attribution and licensing.

The input was the Geofabrik 1 January 2023 historical extract for Israel and Palestine, https://download.geofabrik.de/asia/israel-and-palestine/israel-and-palestine-230101.osm.pbf . SHA-256 08a701c3b39583626aaa07431632d41f4ab574a6f4fe8ee038ba7b21eae71a83.

To rebuild from the project root with Python 3.11+, install osmium and shapely 2.x and run `python3 tools/city.py /path/to/israel-and-palestine-230101.osm.pbf`. The process selects an approximate urban play area including some adjoining areas, projects coordinates to a local plane, simplifies geometry and divides it into 160 m sections. The index contains the historical street network, coastline and game boundary. Named files within the ZIP each contain JSON arrays of street segments and building footprints. The extract contains 54,004 building ways and approximately 925 km of roads and paths.

This is a historical interpretation with a game boundary. It is not a municipal survey, a reconstruction of current conditions, or a guide to real-world travel. Source coverage varies. Only simple building outlines are imported. Heights where missing, road widths, plantings, façades, architectural features, vehicles, pedestrians, shop signs and dialogue are invented. The named stops are approximate and the first-person memories in walks.json are fictional. No live map or position tracking is used.

## Street scenery

After rebuilding the map, run `python3 tools/streets.py` from the project root using Shapely 2.x and GEOS 3.10 or later. This generates `data/streets.json`, a derived table under the same ODbL 1.0 terms. Tile names and zero-based road indices match `city.zip`. Rebuild both together if changing geometry. The game loads the prepared files offline.

- `parking` adjusts a decorative vehicle’s distance from the start of a street segment, or skips the space when it would obstruct a road or building.
- `walk` clips pavement spans at junctions. `garden` marks space for a planted bed, bench or market stand. These decorations are fictional.
- The ten stops in `walks.json` pair with the fictional resident stories in `voices.json` by district name. [Dialogue sources and voice credits](DIALOGUE.md) describe the fictional scenes and synthetic Arabic performances.
