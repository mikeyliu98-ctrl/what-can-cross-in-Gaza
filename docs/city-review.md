# City and story checks for 1.9.0 beta 1

## One shared city

Start **One truck, three requests** or choose **Explore Gaza City** and press **D** on the atlas. A bilingual noticeboard near the fictional staging yard also opens the briefing with **Enter**. Cancelling leaves the player at the original location. Starting the shift places the coordinator and truck at the yard on the wartime layer.

The dispatch board, driving minimap and city atlas share six stop positions. Free steering, walking, doors and resident conversations use the city's existing geometry. The suggested drive stays on one short stretch of street with a bend. It gives the player a manageable first trip while keeping the wider street network open. Driving off the route still costs fuel and time. The transfer after clearance is a short scripted reposition on this street. Dispatch locations and access decisions are entirely fictional.

Choosing **Explore the city** after the debrief removes the temporary stations and cargo, restores the prior era and daylight and continues from the player's current street. Closing the game during a shift preserves the earlier exploration position. Mid-shift progress is temporary. Al-Ahli's optional walking demo still loads its own detailed scene.

## Measured rendering work

Three matching views of the January city were captured from the packaged data for 1.8.0 beta 2 and 1.9.0 beta 1. Each run used Godot 4.6 stable on Linux x86_64, Mesa llvmpipe, OpenGL Compatibility, 640 × 400, Cinematic and a fixed 30 Hz simulation step. Both runs loaded the visible blocks before sampling, hid the HUD and used the same journal stops and camera setup. Three successive rendered frames gave identical counts at each stop.

| View | Loaded blocks | Draw calls | Rendered primitives | Shadow primitives |
| --- | ---: | ---: | ---: | ---: |
| Harbour | 23 → 18 | 1,013 → 745 | 808,020 → 414,573 | 613,260 → 266,173 |
| Old City | 21 → 16 | 670 → 461 | 752,996 → 517,803 | 537,263 → 306,522 |
| Tel al-Hawa | 21 → 16 | 432 → 297 | 435,789 → 238,632 | 326,854 → 141,781 |

Combined draw calls fell **28.9%**. Submitted primitives fell **41.4%**, with **51.6%** fewer shadow primitives. The new profile trades some distant detail for less work per frame. Smaller batches also let the renderer skip props outside the camera view. The city uses local reflections and sky lighting, with two nearby shadow cascades. The hospital retains its own lighting treatment.

These counts describe three free-roam views. They do not measure frame rate, input latency, startup speed or performance while driving. Changes in renderer, resolution, device temperature and available MetalFX modes affect real gameplay. Measure on an M4 with **I** in the city, or **F3** during deliveries to change profiles. A hospital performance walk covers a different scene.

## Repeatable checks

- `tests/dispatch.gd` checks all twelve physical spawn positions, walks beyond the old limits, enters a building, talks to a street resident and steers a secured load through the route with key events. It uses direct setup for pickup and placement to isolate driving, clearance, receipts, camera clearance and leaving the shift.
- `tests/route.gd` uses keyboard pickup, loading, driving, parking and handoff, then follows a disruption to the debrief. Runs at 10, 30 and 60 fixed simulation frames per second exercise different input and physics timing.
- `tests/dispatch_atlas.gd` checks both ways to open the briefing on the atlas, numbering, panning, zooming, restrictions on fast travel and switching between the board, the city and the truck.
- `tests/city_graphics.gd` covers resolution changes, profile settings, frame timing, local reflections, lamps and viewport restoration. Run with a graphical display and set `WCC_CAPTURES` to a writable directory to sample the three journal views.

The source ZIP has optional prebuilt blocks for both eras. The Mac download includes the prebuilt January market block. Old prebuilt geometry is compatible and keeps its earlier batching until regenerated. The package checks compare both executable slices with the universal export and verify Mach-O code hashes, executable flags, resource equality and ZIP integrity. Native launch, Gatekeeper, audio output and MetalFX image quality still require a physical Mac.
