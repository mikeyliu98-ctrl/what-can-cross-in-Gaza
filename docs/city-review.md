# City and story checks for 1.9.0 beta 3

## One shared city

Start **One truck, three requests** or choose **Explore Gaza City** and press **D** on the atlas. A bilingual noticeboard near the fictional staging yard also opens the briefing with **Enter**. Cancelling leaves the player at the original location. Starting the shift places the coordinator and truck at the yard on the wartime layer.

The dispatch board, driving minimap and city atlas share six stop positions. Free steering, walking, doors and resident conversations use the city's existing geometry. The suggested drive stays on one short stretch of street with a bend. It gives the player a manageable first trip while keeping the wider street network open. Driving off the route still costs fuel and time. The transfer after clearance is a short scripted reposition on this street. Dispatch locations and access decisions are entirely fictional.

Choosing **Explore the city** after the debrief removes the temporary stations and cargo, restores the prior era and daylight and continues from the player's current street. Closing the game during a shift preserves the earlier exploration position. Press **M** and then **S** before quitting to save an unfinished shift. Al-Ahli's optional walking demo still loads its own detailed scene.

## Beta 3 review and changes

| Gap found during play | Change | How to check it |
| --- | --- | --- |
| A shift disappeared on exit | One manual save with an overwrite prompt, an integrity check and a separate journal | Save a loaded truck, return to the title and select **Continue shift**. Confirm that fuel, time, cargo, coordinator and access decisions match. |
| Loose cargo could roll while reading the map | Pause rigid bodies on the board and atlas, and keep scripted events running | Open the board and map during a drop and resume. Check the same route at 10, 30 and 60 simulated frames per second. |
| A momentary FPS reading could hide a hitch | Press **I** while playing to show average FPS, p95 and worst frame times | Repeat a turn in two graphics profiles. Reset with **I** twice, then compare the same ten seconds. |
| An unfinished order was hard to find | A bilingual **Shops** directory on the atlas combines the offline sample with nearby usable doors | Press **S** and select a trade. Visit a shop, take an order and come back via the atlas. Test **Y** to change periods. |
| Turning around rebuilt recently visited streets | A bounded cache keeps nearby detailed geometry out of the active scene until reused | Run `tests/stream_returns.gd` for repeated travel, eviction, changes of period and stale work. |
| Many streets looked and sounded alike | Worn thresholds, textured soil, curb shading, grass, shoreline surf and surface-specific footsteps | Walk inland from the coast, then enter a shop. Compare the room tone with the street outside. |

The save uses a temporary file and re-reads it before replacement. A corrupt file must be explicitly replaced. A saved shift resumes stopped with the dispatch board open. `tests/checkpoints.gd` covers resuming on foot and in the cab, staged deliveries, receipts, evacuations, character and shift selection, and keeping a separate journal. `tests/save_integrity.gd` tests a corrupt slot, replacement, returning from free roam and clearing a completed shift. `tests/shop_finder.gd` and `tests/city_audio.gd` cover shop targets and audio transitions. The surf loop is generated locally by `tools/bake_surf.gd` and the city reuses the existing Foley bank.

The Balanced test drove the street loader through two 180-metre out-and-back traversals per district in the harbour, Old City, Rimal and Zeitoun in both periods. With generated streets, the builds needed for full-detail blocks fell from **96 to 62**. Both passes recorded 578 block observations with matching total child counts. The cache keeps up to one detailed block on Air, two on Balanced and three on Cinematic, also limited by generated vertex count. Those limits cover retained geometry only. This test measures rebuilds, and cannot predict Mac frame rates.

The timing display samples actual rendered frame intervals before adaptive resolution clamps unusually slow frames. While enabled it retains the latest ten seconds or 2,400 intervals, whichever is smaller, and updates twice a second. Menus and profile changes reset the sample. A value of 25 ms at p95 means 95% of observed frames completed within 25 ms. A high worst value with a low p95 can indicate an isolated stall. No telemetry leaves the device.

## Walking the city

- `tests/city_coverage.gd` exercises 82 atlas arrivals, switches era inside buildings that become inaccessible, restores older saves and checks custom pins. In the sample of four obstructed wartime street pins, each now lands on a nearby clear section of street.
- `tests/memory_walks.gd` uses the atlas and a live collision body to follow the 30 journal stops in each era. The two passes covered 3,484 game metres without a sidestep on the tested paths. The test pauses a walk, reloads the game, follows the remaining pages and checks that replay preserves keepsakes. The 400 assertions include place search and directory navigation.
- `tests/walk_compass.gd` holds W and Shift, steers by the displayed bearing and presses E when the prompt becomes available. This exercises the approach to each corner, including reading a memory before reaching the exact junction. At the harbour, walkers on the pavement of one street could stand in a connecting street. The city now checks both standing and strolling areas against adjoining roads. With this fix the controller reached all 60 pages across the two periods.
- `tests/places.gd` tests 19 signed buildings and six open grounds, with walking checks at entrances. Pass `-- --baked` after rebuilding the street caches to include the prebuilt scenes. The separate hospital demo remains available via **U** at Al-Ahli.
- `tests/neighbourhood_rooms.gd` checks shop and apartment variants. `tests/shop_orders.gd` visits six street doors with the ordinary city controls, leaves after each conversation, returns and checks the order state on disk.
- `tests/city_geometry.gd` builds one block at a time in each selected era and detail level. It checks footprint counts, mesh bounds and doorway directions. The four sweeps each processed 2,497 tiles and 54,755 footprints, including 751 fictional infill houses. They do not prove every doorway is reachable or that every facade matches its real-world counterpart.

## Rendering work across ten districts

The following totals cover one matching January view per district, before and after the beta 3 scenery changes. Both source builds used Godot 4.6 stable on Linux x86_64, OpenGL Compatibility on Mesa llvmpipe, Cinematic at 640 × 400 and a fixed 30 Hz simulation step. The test disabled the street cache and HUD, loaded the nearby blocks and sampled a stationary frame at each district pin.

| Total across ten frames | 1.9 beta 2 | 1.9 beta 3 | Change |
| --- | ---: | ---: | ---: |
| Draw calls | 12,163 | 12,163 | 0% |
| Submitted primitives | 7,059,406 | 7,077,910 | +0.26% |
| Shadow primitives | 4,284,941 | 4,297,083 | +0.28% |

Some of the additional scenery costs more to draw, especially in open areas. These counts describe the submitted work. Frame rate and loading time on Apple Silicon need measurement on a Mac.

## Earlier comparison against 1.8 beta 2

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

The source ZIP has optional prebuilt blocks for both eras. The Mac download includes the prebuilt January market block. Beta 3 skips older cached geometry and rebuilds those blocks on demand to keep the entrances clear. The package checks compare both executable slices with the universal export and verify Mach-O code hashes, executable flags, resource equality and ZIP integrity. Native launch, Gatekeeper, audio output and MetalFX image quality still require a physical Mac.


## Renderer diagnostics

On Linux with Mesa software rendering, waiting for the last rendered frame before teardown cleared the two previous OpenGL texture warnings when baking all 18 scenes. Vulkan Forward+ still reports seven texture handles on exit. This was also reproduced with a minimal Godot 4.6 scene using a sky and a reflection probe. The shutdown warning remains unresolved. It does not establish whether repeated play increases memory usage on macOS.
