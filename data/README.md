# Gaza City walking map

Map data © OpenStreetMap contributors. The derived database in city.zip is available under the Open Database License (ODbL) 1.0 at https://opendatacommons.org/licenses/odbl/1-0/ . See https://www.openstreetmap.org/copyright for attribution and licensing.

The input was the Geofabrik 1 January 2023 historical extract for Israel and Palestine, https://download.geofabrik.de/asia/israel-and-palestine/israel-and-palestine-230101.osm.pbf . SHA-256 08a701c3b39583626aaa07431632d41f4ab574a6f4fe8ee038ba7b21eae71a83.

To rebuild from the project root with Python 3.11+, install osmium and shapely 2.x and run `python3 tools/city.py /path/to/israel-and-palestine-230101.osm.pbf`. The process selects an approximate urban play area including some adjoining areas, projects coordinates to a local plane, simplifies geometry and divides it into 160 m sections. The index contains the historical street network, coastline and game boundary. Named files within the ZIP each contain JSON arrays of street segments and building footprints. The extract contains 54,004 building ways and approximately 925 km of roads and paths.

This is a historical interpretation with a game boundary. It is not a municipal survey, a reconstruction of current conditions, or a guide to real-world travel. Source coverage varies. Only simple building outlines are imported. Heights where missing, road widths, plantings, façades, architectural features, vehicles, pedestrians, shop signs and dialogue are invented. The named stops are approximate and the first-person memories in walks.json are fictional. No live map or position tracking is used.

## Street scenery

`campaign_routes.json` contains hand-adjusted game routes and fictional delivery bays derived from the same historical OpenStreetMap extract, © OpenStreetMap contributors under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Coordinates are local game metres (east, south). If streets or scenery change, rerun `tests/campaign_roads.gd` and `tests/campaign_steering.gd` to check truck clearance and parking. These routes serve gameplay only.

After rebuilding the map, run `python3 tools/streets.py` from the project root using Shapely 2.x and GEOS 3.10 or later. This generates `data/streets.json`, a derived table under the same ODbL 1.0 terms. Tile names and zero-based road indices match `city.zip`. Rebuild both together if changing geometry. The game loads the prepared files offline.

- `parking` adjusts a decorative vehicle’s distance from the start of a street segment, or skips the space when it would obstruct a road or building.
- `walk` clips pavement spans at junctions. `garden` marks space for a planted bed, bench or market stand. These decorations are fictional.
- The ten stops in `walks.json` pair with the fictional resident stories in `voices.json` by district name. [Dialogue sources and voice credits](DIALOGUE.md) describe the fictional scenes and synthetic Arabic performances.

## Wartime damage

Press Y in free roam to show wartime damage. `damage.json` links buildings and street segments in `city.zip` to two UNOSAT assessments, published on HDX under CC BY-SA:

- [UNOSAT Gaza Strip Comprehensive Damage Assessment, 11 October 2025](https://data.humdata.org/dataset/unosat-gaza-strip-comprehensive-damage-assessment-11-october-2025). A building takes the most severe class among damage sites within 1.5 m of its outline. Destroyed buildings become low shells with debris. Severely damaged buildings lose upper floors. Moderately or possibly damaged buildings show shell holes, scorching and blown-out windows.
- [UNOSAT and UN-Habitat Gaza Strip Road Network Comprehensive Damage Assessment, 29 May 2024](https://data.humdata.org/dataset/unosat-gaza-strip-road-network-comprehensive-damage-assessment). A street segment takes the class of the nearest assessed road within 6 m. That class sets craters, broken paving and rubble.

Debris shapes, craters, tree damage and burnt vehicles are generated. Buildings with no matching damage site stand intact. The assessments come from satellite imagery and do not record every building or interior. `damage.json` is a derived database shared under CC BY-SA 4.0. To rebuild it, run `python3 tools/damage.py SITES.gdb ROADS.gdb` with pyogrio, shapely 2.x and pyproj.

See [Old City architecture](ARCHITECTURE.md) for the landmark sources, the neighbourhood mosque lookup, accessible interiors and the limits of these historical interpretations.

## Places across the city

`places.json` lists 25 real places outside the six Old City landmarks: hospitals (Al-Shifa, Al-Ahli Arab, Al-Quds, Al-Rantisi, Al-Nasr), universities (Islamic University, Al-Azhar), Old City mosques and houses, the Rashad Shawa Cultural Center, Holy Family Church, Palestine Square, the Unknown Soldier's Square, Palestine and Yarmouk stadiums, the Port of Gaza, Al Mathaf and the Gaza War Cemetery. `tools/places.py` builds it. Coordinates come from Wikipedia and Wikidata. Each place is matched to the nearest large OpenStreetMap footprint (© OpenStreetMap contributors, ODbL) and skips footprints already used by the landmarks in `landmarks.json`. Buildings get stone or plaster walls, a signed door with an interior, and features by kind: a dome and minaret, a bell tower, a red crescent and ambulance. Squares, stadiums, the harbour and the cemetery are built as open grounds. In wartime mode the same footprints follow the UNOSAT damage levels, so a destroyed place appears as rubble.

## Old City infill

`infill.json` adds 751 low houses (1 to 3 floors) inside the Old City where OpenStreetMap had no footprints in 2023 but the surrounding fabric is dense. `tools/infill.py` builds it. A house is placed only where at least seven mapped buildings stand within 35 m, at least 2.2 m from every mapped street edge and 0.8 m from every footprint, and away from the landmark sites and open grounds. These houses are a reconstruction, not mapped buildings. In wartime mode each one takes the most common UNOSAT damage level of the mapped buildings within 30 m.

## Walking routes and journal stops

`footways.zip` and the stop coordinates in `trails.json` derive from the historical map © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The ten three-part stories and keepsakes are fictional. They are original text for the game, with no attributed quotations or new voice recordings.

Run `python3 tools/footways.py` from the project root using Python 3.11+ and Shapely 2.1+ after changing the geometry or stops. The generator splits street crossings and removes segments within 0.66 game metres of building outlines, infill and the six Old City sites. The result has 45,854 vertices and 47,550 undirected edges. Its largest connected section has 43,906 vertices and contains every story stop. The archive stores little-endian pairs of float32 east/south coordinates in `points`, pairs of 32-bit vertex indices in `links` and a JSON array of stop indices in `walks`.

The atlas and minimap share the resulting route. The compass points toward the next turn or directly to the destination if a connection is missing. Street widths, private access, rubble, placed props and live movement are outside the routing model. The same historical graph is used in both game periods. It provides no information about present-day conditions or real travel. Re-run `tests/memory_walks.gd` after geometry or parking changes to check both versions of every walk in the game.

## Fields, orchards and open spaces

`greenery.json` is a derived database © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), shared under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). It uses the same January 2023 Geofabrik extract as `city.zip`. Closed ways tagged as fields, orchards, nurseries, parks, gardens, meadows, woodland, nature reserves or pitches supply the outlines. Clearance around the coastline, streets, buildings, named places and game fixtures leaves about 7.21 km² of planted ground in 1,707 pieces. The game can also stream 81 additional blocks that contain vegetation without streets or buildings.

The species, 21,041 tree positions, 52,714 low plant clusters, crop rows and extra scrub on unclassified land are procedural scenery. Pitches stay open. Wartime thinning and colour changes are artistic choices and imply no assessment of vegetation damage. The [orchard credits](../models/orchard/CREDITS.md) cover the plant materials.

After rebuilding the map, street, place and infill data, run `python3 tools/greenery.py /path/to/israel-and-palestine-230101.osm.pbf` from the project root using Python 3.11+, osmium, NumPy and Shapely 2.1+ with GEOS 3.10+. Each 160 m block contains triangulated ground patches, tree locations and low plant locations. The game shares meshes among nearby blocks, simplifies distant trees and omits far ground cover.

## Shop finder

`shops.json` is a derived database under ODbL 1.0, © OpenStreetMap contributors, using the historical extract described above. Run `godot --headless --script tools/shop_index.gd` from the imported Godot project to regenerate it. Each row represents a fictional storefront seed, an approach point in game coordinates and a facing angle. The offline sample has 658 January entrances and 381 wartime entrances. The game also checks nearby loaded doors. Neither shop types nor availability describe actual businesses.
