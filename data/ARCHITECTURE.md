# The Old City in What Can Cross?

The six visits imagine Gaza City before October 2023. They are original models based on public descriptions, historical photographs and the January 2023 map. The locations, scale, doors, decoration and interiors are approximate. They cannot establish a building’s present condition, what is open today or how to travel there.

The real places are used with respect for their communities. The market, museum objects, religious interiors and shop displays are artistic interpretations. No photograph, scan or floor plan is bundled in the models.

## Architectural references

| Place | Details that informed the game |
| --- | --- |
| [Great Omari Mosque](https://en.wikipedia.org/wiki/Great_Mosque_of_Gaza) | Sandstone walls, marble western portal and oculus, square tower with a tiered octagonal upper section, balcony, courtyard and vaulted aisles |
| [Church of Saint Porphyrius](https://en.wikipedia.org/wiki/Church_of_Saint_Porphyrius) | A two-arch western portico on three columns, the single nave with two vaulted bays, a projecting apse and half dome |
| [Qasr al-Basha](https://en.wikipedia.org/wiki/Qasr_al-Basha) | Two-storey stone palace, ornamental arch, paired lions of Baybars and a gallery inspired by the museum’s ceramics |
| [Hammam al-Sammara](https://en.wikipedia.org/wiki/Hamam_al-Sammara) | A bathhouse below street level, small bathing pool and daylight falling through the dome. The entrance transition skips the real change of level. |
| [Qissariya Gold Market](https://en.wikipedia.org/wiki/Gold_Market) | A narrow covered passage south of the Omari complex, with two rows of jewellers |
| [Sayed al-Hashim Mosque](https://en.wikipedia.org/wiki/Sayed_al-Hashim_Mosque) | A paved courtyard, stone arcades, domes and a minaret |

## Map and interpretation

Map data © OpenStreetMap contributors, available under [ODbL 1.0](https://www.openstreetmap.org/copyright). The [map notes](README.md) identify the source extract and its checksum. The derived site and mosque data in `landmarks.json` and `mosques.json` are distributed under the same license.

The placement references include the Omari complex and courtyard outlines (ways 255756495 and 297873914), the church (way 297862470), the palace and hammam markers (nodes 504268133 and 5047753822) and the Hashim precinct (ways 296911335 and 296911334). The market placement follows its described relationship to the mosque. Game entrances and arrival points were chosen to fit the surrounding streets. The game places the special models in three existing building slots and open areas of the historical layer. The original street database and the separate wartime assessments keep their original index order.

To reproduce the neighbourhood mosque lookup after rebuilding the city, run `python3 tools/mosques.py /path/to/israel-and-palestine-230101.osm.pbf` from the project root using the dependencies in the map notes. It matches a tagged mosque or Muslim place of worship only when its point falls inside a single exported footprint. The 196 matches inform the skyline. Missing map tags, ambiguous outlines and small roofs limit coverage. The towers and domes are stylized.

Other street buildings use mapped outlines, inferred floors where necessary, and generated architecture. A usable door leads to a representative shop, residential lobby or prayer hall. Linked rooms keep outdoor coordinates intact and avoid loading thousands of furnished interiors at once. Rooftops, upper floors, service spaces and private rooms are outside the playable interiors. Some small or adjoining outlines have no clear approach.

Most street buildings in Gaza City are concrete blocks of flats with shops at ground level, so a door leads either to a neighbourhood shop or up a stairwell to a family flat: a salon with floor cushions and a sofa set, a kitchen with a gas-cylinder burner, a bedroom and a bathroom. In wartime the buildings that still stand keep their doors, but the rooms change. There is no grid power, only a battery lamp. Windows are covered with nylon after the glass blew in, dust and shards cover the floor, and on heavier damage part of the ceiling slab has come down. Homes and mosque halls hold displaced families, with mattresses, blankets, water cans and a line of washing. Shops have little stock left. Badly damaged and destroyed buildings have no door.

## Rendering

The game uses Godot 4.6 Forward+. Air and Balanced use two directional shadow ranges. Cinematic uses four, plus SDFGI, screen-space reflections and volumetric fog. Local reflection probes capture nearby surfaces. Up to three nearby lamps illuminate the street. The bathhouse uses a reflected camera view of the basin at 384 × 240 on Air and 576 × 360 otherwise. Its mesh reuses room geometry. The sea uses wind-driven normals, sky lighting and a separate shoreline strip.

The atlas loads its own street lines, reads nearby footprints at high zoom and suspends the 3D viewport. During a walk, the distance to the edge of each 160 m block sets its detail. The renderer keeps recently passed blocks a little longer to avoid rebuilding them repeatedly along a boundary. Critical collisions load on arrival. The remaining work is spread across frames. The release includes compressed static geometry for nine heavily visited blocks in each era. Actors, lighting, dialogue state and the active room stay separate. Each room is a representative space built for that visit. The animated entry is a transition between separate scenes.

## Modelled street facades

Street-facing walls within about 80 metres of the player are rebuilt from a modelled kit of 3.3 metre bays, one per floor, instead of the painted flat facade. The kit follows the reinforced-concrete blocks of flats that make up most of Gaza City: rendered or stone-clad walls with the floor slab showing as a band, aluminium sliding windows set back in their reveals under roller-shutter boxes, iron grilles on lower floors, cantilevered balconies with solid pierced parapets or steel rails, balconies glazed in to make another room, rolling steel shop shutters and recessed stair entrances. Roofs carry rows of plastic water tanks on steel stands, solar water heaters, dishes and column stubs with starter bars left for the next floor. In wartime, bays are swapped by the building's damage level for blown-out windows with soot and nylon sheeting, shell holes with exposed rebar, balcony slabs hanging from their reinforcement and buckled shop shutters. The bay types are generic and do not reproduce specific buildings. `tools/blender/kit.py` builds the kit and `kit.gd` places it.


## People

Residents, aid workers and the player are rigged human figures. Five bodies (a woman, a man, a nonbinary person, an older woman and an older man) are built from MakeHuman's CC0 base mesh in Blender and share one 53-bone game skeleton, so every clip plays on every body. Each body carries its whole wardrobe as separate meshes and `figure.gd` shows only what a person wears, hiding the skin underneath. Clothing follows what people wear on Gaza's streets in winter: jackets, sweaters and trousers, the jilbab (a long coat) and the embroidered thobe with tatreez panels for many women, the hijab, the kufiya with its agal, the jalabiya for older men, and the blue shirt, navy vest, cap and pack of aid workers. In wartime the clothes and skin carry dust. Movement is retargeted motion capture: idling, talking, walking at two paces, jogging and sprinting at the speed the feet cover, sitting, crouching, kneeling and carrying, with cooking, sweeping, reading and hugging the knees keyed on top. People in the distance and in the background of a street are baked once into still meshes from the same figures. The figures are generic and do not represent specific people. `tools/blender/people.py` and `tools/blender/motions.py` build them.
