# Field clothing and scarf

The three bag sizes, padded belts and hospital headscarf are original Blender patterns for this game. The base-layer collars follow the CC0 MakeHuman body surfaces from the bundled characters. The fitted cloth uses those characters’ existing CC0 rig, animation weights and poses. See [the Blender asset notes](../../tools/blender/README.md) for the upstream [MPFB](https://github.com/makehumancommunity/mpfb2) and MakeHuman sources. Material scans are credited in [the fabric notes](../../textures/fabric/CREDITS.md). The existing WFP badges are applied separately by the game and remain subject to the organisation’s usage rules.

Rebuild from the repository root with Blender 4.3 or a compatible version.

```sh
blender -b --python tools/blender/hospital_scarf.py
blender -b --python tools/blender/daypack.py
blender -b --python tools/blender/hospital_collar.py
```

These scripts read the original GLB characters under `models/people`. They produce `models/hospital/scarf.glb`, the two `models/hospital/collar_*.glb` sizes and one GLB per wearer under `models/packs`. Godot imports each as a single skinned garment mesh. The distant models remain in the original characters.
