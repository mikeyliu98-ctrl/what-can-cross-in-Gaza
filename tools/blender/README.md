# Blender tools

These scripts build the game's models in Blender. They run headless, either
with Blender itself (`blender --background --python tools/blender/X.py -- ARGS`)
or with the `bpy` module from PyPI (`pip install bpy`, then
`python3 tools/blender/X.py ARGS`). They were last run with Blender 5.3.

| Script | Writes | What it is |
| --- | --- | --- |
| `kit.py` | `models/kit/kit.glb` | The building kit: window bays, balconies, shopfronts, roofs and wartime damage. |
| `preview.py` | an image | A Cycles render of the kit, for checking it by eye. |
| `people.py` | `models/people/{woman,man,nonbinary,elder_woman,elder_man}.glb` | The five rigged bodies with every garment, hair and face. |
| `motions.py` | `models/people/motions.glb`, `motions.json` | The motion clips, retargeted onto the same skeleton. |
| `retarget.py` | | Retargeting helpers used by `motions.py`. |
| `skin_masks.py` | `textures/people/skin_masks.png` | Lips, eyelids, nails and brows in the body's UV space, for the skin shader. |

## People: what to download first

`people.py` and `motions.py` need two free, CC0 asset sets that are not kept
in this repository.

1. **MPFB 2**, the MakeHuman add-on for Blender. Clone
   <https://github.com/makehumancommunity/mpfb2>, zip `src/mpfb` and install
   it as a Blender extension in the `user_default` repository (in Blender:
   Preferences, Get Extensions, Install from Disk), so it loads as
   `bl_ext.user_default.mpfb`. Its bodies, targets, skeletons and weights are
   CC0 (see its `LICENSE.ASSETS.md`); its code is GPLv3 and is only used here
   as a tool.
2. **The Universal Animation Library** by Quaternius (CC0), standard edition,
   as glTF. A copy is kept at
   <https://github.com/J-Ponzo/gltf-universal-animation-library>; clone it and
   point `UAL_GLTF` at `glTF/AnimationLibrary_Godot_Standard.gltf`.

Then, from the repository root:

```sh
export UAL_GLTF=/path/to/gltf-universal-animation-library/glTF/AnimationLibrary_Godot_Standard.gltf
python3 tools/blender/people.py                 # all five bodies (a few minutes each)
python3 tools/blender/people.py models/people woman   # just one
python3 tools/blender/motions.py                # the motion clips (about ten minutes)
python3 tools/blender/skin_masks.py               # also needs NumPy and Pillow
```

Open the project in Godot once afterwards so it re-imports the files.
`figure.gd` dresses and poses the bodies in the game, and `walker.gd`
decides who wears what and blends the clips as people walk, talk and work.
