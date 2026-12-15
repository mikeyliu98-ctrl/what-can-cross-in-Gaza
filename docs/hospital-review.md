# Al-Ahli hospital review · 1.8.0 beta 1

**The AAA visual review remains open.** This is a public test build of a fictional walking scene. The screenshots in the release come from the playable game. The layout, people and conversations are invented.

## What to inspect

| Area | Evidence and limitations |
| --- | --- |
| Approach and doors | From the starting position, a held forward input with sprint opens both sets of doors and reaches the garden without steering. The side panels remain fixed. The camera changes field of view gradually at the threshold. |
| Light and reflections | The offline bake sampled the static architecture and foliage at three sun angles. A second camera supplies the moving reflections. Air skips the mirrored floor and updates a smaller water view. The mirror omits distant scenery and the result can lag rapid camera movement. |
| Characters | Observe the eye line, eyelid closure, speaking jaw, hair edges and hand gestures on the five staff. The heads are still visibly modelled, the speech uses an amplitude envelope and high arm poses can intersect cloth. Cinematic facial acting is still an open issue. |
| Voices and movement | All 22 Arabic clips are local. The five characters share a synthetic voice source. The Arabic needs native-speaker review for cadence, accent and emotional delivery. Scripted visitors pause, greet and yield along fixed routes. |
| Outdoor detail | Inspect leaf cutouts, masonry, the sunlit edges of the fountain and the wet gutter at walking distance. Some silhouettes still show flat foliage cards and repeated materials. |
| Hardware | The Linux runner has a software renderer. Apple Silicon launch, native audio, MetalFX output, frame pacing and sustained thermals are unverified. |

## Comparing renderer work

The following measurements use the game data from the macOS packages in Godot 4.6 on Linux. Both runs use the same test script, 896 × 560 window, Balanced preset, Compatibility renderer and fixed 30 Hz simulation. Six rendered frames per view include intermittent reflection work. The view positions match. NPC poses, reflection timing and changes to the game camera can affect the count.

| View | 1.7.0 draws | Beta draws | 1.7.0 primitives | Beta primitives | Change in primitives |
| --- | ---: | ---: | ---: | ---: | ---: |
| Entrance | 349 | 375 | 897,227 | 757,159 | -15.6% |
| Market street | 470 | 518 | 1,052,814 | 867,851 | -17.6% |
| Lobby | 350 | 355 | 937,680 | 883,877 | -5.7% |
| Reception portrait | 155 | 164 | 983,896 | 815,916 | -17.1% |
| Fountain | 145 | 220 | 677,908 | 569,940 | -15.9% |
| Sunset | 141 | 200 | 590,122 | 595,074 | +0.8% |

Across these six views with equal weighting, submitted primitives decreased 12.6% and main-camera shadow primitives decreased 13.3%. Draw calls increased 13.8%.

A primitive count measures submitted geometry. A draw call can submit many primitives. Neither measures frame rate. The higher draw counts, especially near foliage and the water pass, warrant profiling on the target Mac.

To reproduce, extract the game data pack from each app and point the same Godot executable and the beta test script at each pack. Use separate, existing capture directories.

```sh
WCC_CAPTURES="$PWD/frames" godot --rendering-method gl_compatibility \
  --resolution 896x560 --disable-vsync --fixed-fps 30 --audio-driver Dummy \
  --main-pack "$PACK" --script "$PWD/tests/hospital_views.gd"
```

## Target-device review

On the MacBook Air M4, compare Air and Balanced at the same window size and time of day. Run **Esc → B** after launch and after ten minutes of exploration. Check average FPS, the 95th percentile, the longest frame, the selected scaler and how low the 3D resolution goes. A proposed baseline for smooth traversal is 95% of frames within 33.3 ms or less, with 16.7 ms as the 60 FPS target. Check for visible hitches separately, including the first time a door, portrait or reflection appears. These timings do not establish visual quality.

The test writes a local JSON report in Godot’s user data directory. No measurements leave the computer. Rerunning the walk replaces the local report. No native Mac measurement has been substituted with a simulated or Linux result.
