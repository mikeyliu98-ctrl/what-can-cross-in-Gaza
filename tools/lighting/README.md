# Baking the hospital lighting

The game loads the baked atlas at `hospital/bounce.png`. Players do not need a compiler, Blender or a network connection. The following recipe is for artists changing static geometry or moving the sun.

Use Godot 4.6 with imported assets, a C++17 compiler with OpenMP, Intel Embree 4 (tested with 4.3.3) and Python with Pillow. Run from the repository root.

```sh
work=$(mktemp -d)
godot --headless --import
godot --headless --script tools/lighting/export.gd -- "$work/scene.bin"
g++ -std=c++17 -O3 -fopenmp tools/lighting/transport.cpp -lembree4 -o "$work/transport"
"$work/transport" "$work/scene.bin" "$work/light.bin" 192
python3 tools/lighting/pack.py "$work/light.bin" hospital/bounce.png
godot --headless --import
```

The exporter builds the same six components as the visit and collects shadow casters, including transforms from repeated meshes. Moving figures, glass, door leaves and water stay out of this static calculation. Only a subset of leaf triangles obstruct rays, approximating the open space between individual leaves. For early previews, use 24 samples per position.

The lower surfaces use a 16 samples-per-metre ground map. Upright surfaces sample a volume of 32 slices, spaced 32 cm vertically and 50 cm horizontally. Red stores a combination of local occlusion and sky visibility. The other three channels independently encode a first diffuse bounce for each sun direction, using a square root to retain detail in the shadows. A separate directional light still casts moving shadows. The bake approximates nearby diffuse reflectance with a common response, so it cannot reproduce every colour transfer or subsequent bounce.

Keep the alpha channel independent. It carries a lighting measurement for golden hour. Alpha edge correction, premultiplication and mipmap generation must remain off for this atlas. If the scene moves, keep the positions and axis conventions in `transport.cpp` and `hospital/transport.gdshaderinc` in sync. Light angles must match `hospital/visit.gd`.
