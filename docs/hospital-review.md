# Al-Ahli hospital review · 1.8.0 beta 2

**The AAA visual review remains open.** This is a test build of a fictional walking scene. The layout, people and conversations are invented.

## M4 Air baseline from beta 1

One pair of Morning runs used a 3420 × 1970 window on a MacBook Air M4. The timings below were read from the results screens. Neither run tested Balanced.

| View | Air FPS | Air P95 | Air longest | Air scale | Cinematic FPS | Cinematic P95 | Cinematic longest |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Entrance | 60.0 | 17.2 ms | 17.7 ms | 32–34% | 18.7 | 59.2 ms | 61.6 ms |
| Main hall | 60.0 | 17.2 ms | 18.0 ms | 34–35% | 16.8 | 65.3 ms | 68.1 ms |
| Reception | 60.0 | 17.2 ms | 17.7 ms | 35% | 18.7 | 55.8 ms | 60.2 ms |
| Garden | 60.0 | 17.9 ms | 18.6 ms | 35% | 18.6 | 55.6 ms | 175.8 ms |

Air used MetalFX Spatial. Cinematic ran at 100% scale with 2× MSAA, four shadow cascades, dynamic indirect light, volumetric fog and screen-space reflections. Both the pixel count and the enabled effects changed between runs. The timings alone cannot identify what caused the long frame in the garden.

## How beta 2 uses the frame budget

The hospital loads as a standalone scene. Its static light field includes the walls, trees and furnishings at each of the three sun angles. Cinematic now uses that bake with ambient occlusion, local reflection probes, two sun shadow cascades and ordinary distance fog. The wet geometry still has a moving reflection. The floor and fountain share a 352-pixel-high mirror in Cinematic. The mirror skips faces outside the view and refreshes less often when stationary. Photo framing reacts immediately to movement and zoom. This work leaves the streamed city's lighting configuration separate.

The active 16:10 picture in a 3420 × 1970 window measures 3152 × 1970 in a Linux readback. The nominal Cinematic starting scale there is 58.5% on each axis, about 1843 × 1152 internally. That is about 34% of the original 3D pixels. Text stays at full resolution. The controller checks wall time across 1.6-second windows and waits for sustained headroom before increasing resolution. It uses the device's reported MetalFX range and avoids combining multisampling with temporal upscaling. The [Godot 4.6 viewport implementation](https://github.com/godotengine/godot/blob/4.6-stable/servers/rendering/renderer_viewport.cpp) describes the fallback modes and render buffer sizes.

## Mac follow-up

Use **G** to select Cinematic and **Esc → B** to run the same walk in Morning at the same window size. Press **B** again from results, then repeat after ten minutes of exploration. Compare Air and Balanced as well. A proposed baseline is 95% of sampled frames within 33.3 ms in every view. The 60 FPS frame budget is 16.7 ms. Inspect the first doorway, moving leaves, small signs, eyes during conversation, floor edges and fountain reflections for shimmer, trails or jumps in detail. A frame budget alone cannot establish visual quality.

Each run saves a local JSON report in Godot’s user data directory. No measurements leave the computer. Warmup peaks are reported separately from the sample. The report retains the previous summary when the window, lighting and preset match. For each view the report records the worst measured interval, its start time, the selected scaler, mirror requests, scale changes and draw pipeline compilations. These events may occur several frames before presentation. They are clues for reproducing a hitch and do not establish its cause.

## What to inspect

| Area | Evidence and limitations |
| --- | --- |
| Approach and doors | From the starting position, a held forward input with sprint opens both sets of doors and reaches the garden without steering. The side panels remain fixed. The camera changes field of view gradually at the threshold. |
| Light and reflections | The offline bake sampled the static architecture and foliage at three sun angles. A second camera supplies the moving reflections. Air skips the mirrored floor and updates a smaller water view. The mirror omits distant scenery and the result can lag rapid camera movement. |
| Characters | Observe the eye line, eyelid closure, speaking jaw, hair edges and hand gestures on the five staff. Camera-aware eye contact, nods and glances respond to dialogue. The heads are still visibly modelled, the speech uses an amplitude envelope and high arm poses can intersect cloth. Cinematic facial acting is still an open issue. |
| Voices and movement | All 22 Arabic clips are local. The five characters share a synthetic voice source. The Arabic needs native-speaker review for cadence, accent and emotional delivery. Scripted visitors pause, greet and yield along fixed routes. |
| Outdoor detail | Inspect leaf cutouts, masonry, the sunlit edges of the fountain and the wet gutter at walking distance. Some silhouettes still show flat foliage cards and repeated materials. |
| Hardware | The Linux runner has a software renderer. Beta 2 launch, audio, MetalFX output, frame pacing and sustained thermals need a physical Mac. |

## Cinematic comparison · beta 1 and beta 2

Godot 4.6 loaded each Mac package’s game data on Linux at 896 × 560 using the Compatibility renderer and a fixed 30 Hz simulation. Both runs held scale constant and used 2× MSAA. The six views use the same positions and camera settings. Each row averages six rendered frames. Motion and occasional mirror updates can change these counts.

| View | Beta 1 draws | Beta 2 draws | Beta 1 primitives | Beta 2 primitives | Beta 1 shadow primitives | Beta 2 shadow primitives |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Entrance | 614 | 394 | 1,286,104 | 796,598 | 976,233 | 486,727 |
| Market street | 873 | 542 | 1,524,403 | 935,279 | 1,142,856 | 553,732 |
| Lobby | 649 | 374 | 1,649,728 | 935,881 | 1,250,191 | 615,090 |
| Reception portrait | 285 | 182 | 1,302,242 | 873,484 | 997,442 | 568,684 |
| Fountain | 378 | 204 | 1,037,819 | 558,281 | 790,618 | 405,038 |
| Sunset | 300 | 183 | 901,378 | 580,209 | 597,556 | 383,908 |

Across all six views, total draw calls fell by 39.4%, submitted primitives by 39.2% and main-camera shadow primitives by 47.6%. These counters measure geometry and submission work. They cannot predict Metal frame times or the cost of post-processing.

To reproduce this Cinematic comparison, set `WCC_CINEMATIC=1` for both runs and use the beta 2 test script. Leave it unset for Balanced.

## Package checks and open issues

Both Mac architectures were split from the same signed bundle. The archive checks validated every executable page hash and compared the resources byte for byte. The Mac executables are ad hoc signed without notarization. Linux testing used their game data in Godot 4.6.

The graphical hospital route passed 71 checks, including conversations, photo capture, doorway movement, reflection scheduling and save preservation. Two consecutive performance walks saved results and returned to the menu on the software Vulkan renderer. Its timings were far slower than real-time, including a long first garden frame. Those timings cannot explain the M4 hitch.

One headless architecture run reported a dummy mesh allocation at exit. A clean rerun of all 22 packaged tests passed. A standalone Vulkan capture stalled at shutdown after saving all six views. The capture script now exits through the game's menu, which completed in the follow-up run. The existing Vulkan warning about seven texture resources at shutdown remains under investigation.

## Earlier comparison · 1.7.0 and beta 1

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
