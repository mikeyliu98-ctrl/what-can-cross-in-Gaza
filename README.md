# What Can Cross?

**[Get the Mac game and source project on GitHub](https://github.com/mikeyliu98-ctrl/what-can-cross-in-Gaza/releases/latest)** · For Intel and Apple Silicon. Choose the **Download the game for Mac** link for your Mac at the top of the release.

![Approaching the Great Omari Mosque at sunset in the historical game world](docs/omari-entrance.png)

**One truck, three requests** is an offline, single-player 3D logistics game. Choose a Palestinian coordinator working with local partners during a fictional shift inspired by 2024–2025 reporting on Gaza. The sites, procedures, capacities, travel times, characters, dialogue and mission events are fictional. This schematic route is not real-world guidance.

Independent educational game inspired by public reporting. It is not affiliated with or endorsed by WFP or the United Nations.

Story mode depicts displacement, sudden strikes and non-graphic deaths. Open **Effects & subtitles** before dispatch to disable shake, flashes or sudden sounds separately. Dialogue is always written. Sound captions are optional. Settings persist locally. No payment information is collected. Only the support and report buttons open external pages.

## Visit the Old City

In **Explore Gaza City**, click **Landmarks** or press **Tab** on the atlas. Pick a place, press **Enter** to travel and press **B** at the entrance. Walk with **WASD** and look with the mouse or arrow keys. Press **B** or **Esc** to step back outside. In the covered market, walk the length of the lane and press **B** at the opposite gate to leave through it.

The six visits include the Great Omari Mosque, Church of Saint Porphyrius, Qasr al-Basha, Hammam al-Sammara, Qissariya Gold Market and Sayed al-Hashim Mosque. Press **Y** to return to January 2023 if the wartime layer is active. The interiors are original historical interpretations. [Read about the sources and limits](data/ARCHITECTURE.md).

| Qissariya Gold Market | Sayed al-Hashim courtyard |
| --- | --- |
| ![Covered market with jewellers’ counters](docs/qissariya.png) | ![Stone arcades surrounding the courtyard](docs/hashim-court.png) |

## Arabic conversations

The game includes 15 three-turn conversations in free roam and 21 dispatch and site messages, with 96 offline audio clips across the three playable characters. The dialogue uses colloquial Palestinian Arabic and shows both Arabic and English subtitles. The voices use regional synthetic speech models. A Gazan speaker has yet to review the accent. See the [published interviews, first-person essays and voice credits](data/DIALOGUE.md).

- **Explore Gaza City** and walk up to a resident. Press **E** to talk. The first two turns advance after the voice finishes. **P** toggles automatic replies. **R** replays the line. Press **E** or click to continue, or **Esc** to leave.
- **Start a shift** and choose **Voice notes** on the dispatch board. Use **1**, **2** or **3** to hear a specific site. Press **R** to replay a spoken message and **Esc** to return from voice notes.
- Under **Effects & subtitles**, switch **Arabic voices** off for manual reading. Sound captions are a separate option.

## Gaza City edition

Select **Choose character** to cycle between Mariam (woman), Yousef (man) and Nour (nonbinary). Choose a field cap, headscarf or uncovered hair independently and select a skin tone. **Save and return** stores the selection on the device. Both modes use it. The fictional field crew wears blue WFP vests. Civilian clothing includes contemporary everyday outfits, head coverings and dresses with embroidery inspired by Palestinian tatreez. Clothes do not establish characters’ beliefs.

**Explore Gaza City** opens an atlas. Choose a journal stop with the mouse or arrow keys, or click a street to set a waypoint. Press Enter to travel there. Press M to keep your current position and walk toward the amber marker. Distances are straight-line estimates. The north-up minimap shows nearby streets, your heading and your parked truck.

| Free-roam controls | Action |
| --- | --- |
| WASD, Shift, mouse or arrows | Walk, run, look around |
| M or Esc outside | Open or close the atlas |
| Tab on the atlas | Switch between the journal and the six landmarks |
| K on the atlas | Cycle through 25 more real places across the city, or click a gold marker |
| B on foot | Visit the room at a marked door or leave the room |
| V on foot | Switch between shoulder view and first person |
| Mouse wheel on foot | Adjust the shoulder camera distance |
| Wheel, pinch or + / − | Zoom the atlas, up to 20×. Drag to pan and press 0 to reset |
| N or J on the atlas | Select the next unread stop or reread a selected discovery |
| E | Read a journal entry or talk to a nearby resident. Press E again to continue or Esc to leave |
| F | Call the truck on a wide street, get in, or exit when stopped |
| W/S, A/D, Space | Drive or reverse, steer and brake |
| L | Switch between morning, midday, sunset and night |
| Y | Switch between January 2023 and wartime damage mapped from UN satellite assessments (2024 to 2025) |
| H | Hide or restore the display for a clear view |
| Q on the atlas | Return to the title |

The game saves discoveries, your last position, selected waypoint and lighting on this device. It saves when you open the atlas, leave exploration and every 30 seconds during free roam. Returning players resume on foot. Press M from the atlas to continue your last walk, or choose another place and press Enter. Older journals retain discoveries.

![An illustrated memory from the harbour](docs/journal.png)

The free-roam map uses a January 2023 historical street network, building footprints and coastline. It covers the urban area within an approximate play boundary. All 54,004 mapped outlines feed the city model. Many doors lead to a generated shop, lobby or prayer hall. Upper floors and some small or obstructed buildings remain inaccessible. A visit saves your place outside. Street details are generated and fast travel can reposition you. The story is separate and uses a fictional delivery corridor. Press V in story mode to swap between the shoulder and overhead views. See [map source and coverage](data/README.md) and [art credits](textures/CREDITS.md).

## Run

Use the standard edition of **Godot 4.6 stable** with GDScript and the included Jolt physics engine. Tested on Linux x86_64 with Godot 4.6.stable.official.89cea1439, Forward+ renderer (Metal on Apple Silicon, Vulkan elsewhere). Explore mode adds bounced sunlight, screen-space reflections and dusty volumetric air under Forward+; launch with `--rendering-method gl_compatibility` on older GPUs. No addons or package installation are needed.

Open `project.godot` in the project manager, let import finish and press F5. Or, from the checkout, with Godot 4.6 on your path, run

```sh
godot --headless --import
godot --path .
```

For the Mac build, extract `WhatCanCross-1.5.0-macOS-AppleSilicon.zip` (M1 and later) or `WhatCanCross-1.5.0-macOS-Intel.zip` (Intel Macs) in Finder and open **What Can Cross.app**. The build is ad hoc signed for local testing. It has no Developer ID signature or Apple notarization. If macOS prevents opening it, run the source project in Godot.

## First trip

1. Read the dispatch board. **Plan load** is a scratchpad for comparing allocations. The truck manifest only changes when you physically move food. Six teal R crates and six orange D crates are available. The eight positions cannot fill every request.
2. Walk to a crate, press **E**, walk alongside the flatbed and press **E** again. Load several, use **T** beside the bed, then **F**. You can walk around either side to reach individual crates.
3. Drive forward to the crossing. Brake and park with **F**. Present the manifest and accept the transfer if cleared. The crew moves cargo through storage to the receiving side. A separate inland request is necessary for North gardens. Waits can be skipped, with their full time cost.
4. Drive toward a confirmed partner. Brake before the yellow parking area, then park within 8 m of the stop. Check that the partner can accept your cargo. Release the straps and carry matching crates to the colored **RECEIVE** square on the right. Stage each with **E** and sign one receipt per **H**. Return loose or unconfirmed cargo to the truck before leaving.
5. The clock advances with road travel, waiting and receipts. Check the kitchen's noon cutoff. Check updated requests after disruptions. Reverse to revisit earlier stops. Use **M → End shift** to close voluntarily. Read the debrief, sources and epilogue.

| Controls | Action |
| --- | --- |
| WASD | Walk, or drive forward and reverse with W/S and steer within the road with A/D |
| E | Pick up the nearest available crate, load beside the truck or stage in the receiving square |
| Q / R | Set down or stack / rotate a carried crate |
| G / B | Toggle dolly with empty hands / take a second nearby crate up to 40 kg total |
| T / F | Toggle straps near the bed / enter or park the truck |
| Space | Brake while driving |
| H | Ask the site lead to record one receipt |
| Z | Recover loose crates and restore bed positions while on foot, preserving IDs and receipts |
| M, Tab or Esc | Dispatch board during play |
| Trackpad click, arrows or Tab, Return or Space | Select menu items and confirm |

## Export for macOS

Install the matching 4.6 stable export templates from **Editor → Manage Export Templates**. The supplied preset uses the official universal release template with arm64 and x86_64 slices. Use **Project → Export → macOS → Export Project** and select a ZIP destination. Alternatively run these from the project directory.

```sh
mkdir -p ../build
godot --headless --export-release macOS ../build/WhatCanCross.zip
```

Before distributing on macOS, validate launch, keyboard and trackpad input, audio, Retina scaling, performance and external browser handoff on an actual Mac. For public distribution, arrange Developer ID signing and notarization.

## Checks

Run after import. A failing assertion gives a nonzero exit status.

```sh
godot --headless --script tests/dialogue.gd
godot --headless --script tests/branches.gd
godot --headless --fixed-fps 60 --script tests/cargo.gd
godot --headless --fixed-fps 10 --script tests/route.gd
godot --headless --fixed-fps 60 --script tests/explore.gd
godot --headless --fixed-fps 60 --script tests/architecture.gd
godot --audio-driver Dummy --fixed-fps 10 --script tests/route.gd
```

The exploration check uses a temporary journal and covers streaming, local saves, navigation, conversations, all ten discoveries and truck controls. The architecture check walks to the six doors, verifies interiors, collisions, both market exits, lighting and saves, and checks switching between historical and wartime layers. The last command needs a graphical display. Set `WCC_CAPTURES` to an existing absolute output directory to write PNGs there. The scripted playthrough uses simulated keyboard movement and interaction plus direct menu actions. It checks an actual receipt, the interruption and the lost load. A test double records the selected donation URL in place of opening a browser. The other scripts cover branch outcomes, access and inventory rules, reduced effects, physical handling, stacking, recovery and braking.

## Reproducible shifts

Select the shift number on the opening screen to cycle through variants. Future events stay off the board. The following table contains spoilers.

| Shift | Trigger and outcome |
| --- | --- |
| 01 | An evacuation order suspends the third receipt's site after signing. Verify displacement or check alternatives. |
| 02 | Strike after the first receipt. The crew survives. Stage two matching crates before signing the first to try the limited handoff. |
| 03 | Cargo clears, inland movement is denied. Hold or redirect. |
| 04 | The food cannot enter. |
| 05 / 06 | Strike after the first receipt. Adel or the selected coordinator dies. Dima closes the shift. |
| 07 | Uninterrupted route for comparing allocations. |
| 08 | Strike after the first receipt closes the site entirely. |

## Project and limitations

- `data/shift.json` holds cargo, reports and events. `data/sources.json` contains dated WFP and OCHA cards and links. Keep the two cargo keys, three site order and eight truck slots when editing this mission. New route geometry also needs changes in `yard.gd` and the map in `interface.gd`.
- `ledger.gd` owns the crate history and access decisions. `mission.gd` coordinates interactions, timing, audio and cameras. `yard.gd` builds the original geometry. `interface.gd` draws menus, HUD and credits. Barlow fonts are bundled under the licenses in `fonts/`.
- In story mode, driving follows a straight, bounded corridor. The truck and dolly use assisted movement. Crates use Jolt rigid bodies and snap into place for carrying, securing and signing. The crossing is a simplified transfer. There is no mid-shift save.
- The 15–20 minute target has not been timed with human players. Early closure, short routes and scripted losses can end much sooner. Linux graphical checks use software rendering and dummy audio. Mac hardware, live browser launch and audible playback remain unverified.
