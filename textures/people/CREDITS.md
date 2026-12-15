# Face materials

The five fictional body types share the original MakeHuman UV layout. Each has a separate head texture. The artist credits and asset identifiers below match the MakeHuman Community [skins01](https://static.makehumancommunity.org/assets/assetpacks/skins01.html) and [skins02](https://static.makehumancommunity.org/assets/assetpacks/skins02.html) catalogues. Those catalogues list each contribution under [CC0](https://creativecommons.org/publicdomain/zero/1.0/).

| File | Artist | Asset | Pack |
| --- | --- | --- | --- |
| face_a.jpg | CutOff3D | cutoff3d_indian_female_skin | skins01 |
| face_b.jpg | MargaretToigo | toigo_light_skin_male_freckles | skins02 |
| face_c.jpg | OnlyTheGhosts | onlytheghosts_middle_aged_eurasian_female | skins01 |
| face_d.jpg | OnlyTheGhosts | onlytheghosts_old_eurasian_female | skins01 |
| face_e.jpg | OnlyTheGhosts | onlytheghosts_old_eurasian_male | skins02 |
| face_normal.jpg | Mindfront | mindfront_skin_male_african_middleage, normal map only | skins02 |

Only cropped head regions are included. They were scaled to 768 × 896, stripped of metadata and compressed with mipmaps. The game uses each map’s relative pigmentation, a shared normal map and the character’s separately chosen complexion. The source asset names identify files and do not describe the characters’ backgrounds.

The game’s Blender script bakes local ambient occlusion for the head into `face_ao.png` by tracing 72 rays per vertex against the rig’s rest geometry. The separate `skin_masks.png` retains the MPFB lip, eyelid and nail masks and the game’s custom brow mask, described in [skin_masks.py](../../tools/blender/skin_masks.py).

## Rebuilding

Download the two original CC0 archives to a temporary directory outside the project. Verify their SHA-256 digests before running the build from the project root. The game already includes the derived assets for offline use.

- [skins01_cc0.zip](https://files.makehumancommunity.org/asset_packs/skins01/skins01_cc0.zip) — `7495ab99287053bd19ff1636114e64b608994d9f7437fea6cc75ea387f96dba9`
- [skins02_cc0.zip](https://files.makehumancommunity.org/asset_packs/skins02/skins02_cc0.zip) — `1613f1ef3afca53094511d26620ed7cf1d2dedc29ed3d384d60bdebe250698ae`

Use Bash, unzip, ImageMagick and Blender 4.3 or compatible versions.

```sh
bash tools/blender/face_maps.sh /tmp/skins01_cc0.zip /tmp/skins02_cc0.zip
blender -b -t 2 --python-exit-code 1 -P tools/blender/face.py
godot --headless --import
```
