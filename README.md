# Dead Reckoning — The Detour: Cascade Exclusion Zone

A grounded, first/third-person **1:1 real-time analog survival horror and dead-reckoning exploration game** set across a **64 × 64 km** Pacific Northwest basin in October 1998.

You play **Forestry Unit-4**, a seasonal road-tech dispatched solo down the Highway 9 Detour Shortcut on an unsigned work order during an October storm. After crashing at Kilometer 0, a broken transmission on off-grid **`148.42 MHz`** urges you to survive the oncoming winter, power three ridge RF relay towers, and head north to **USGS Station HF-01** for extraction.

---

## Features

- **64 × 64 km Streaming World (Godot 4 Forward+):** Procedural ridges, valleys, rivers, highways, dirt logging spurs, **32 biomes** (healthy Green Islands, Pale Bonewoods, Mycorrhizal Sinkholes, Sulfur Ravines, Burn Scars), Sky3D real-time clock/weather/snowpack cycle, floating-origin recentering, AgX/ACES tonemapping, SDFGI, SSR, volumetric fog, and planar cabin mirrors.
- **No Permanent Vitals HUD:** Check condition, ECG waveform, hunger, thirst, warmth, wetness, injuries, and **39 layered garments** directly inside your pack (`[Tab]`). Read flashlight charge straight from the beam color and flicker.
- **Analog Navigation:** Zoomable **1:24,000 paper USGS quad map** (`[M]`) with grease pencils and automatic clue pins, carved tree blazes, and a lensatic compass (`[B]`) deflected by geomagnetic fault veins. Carryable **Duffel Bag** (`[H]`, blocks unfolding the map while held) and droppable **Rucksack** (`[G]`).
- **Environmental Storytelling:** 20 radially tiered 1962–1998 field documents, 6 sparse posed body vignettes, living CC0 wildlife in healthy biomes, and untouched carcasses along blighted borders. See [Docs/STORY_BIBLE.md](Docs/STORY_BIBLE.md).
- **Tactical Radio & CC0 Score:** Handheld **RF-1994 VHF transceiver** (`[R]`) spanning the official `50 kHz` grid (`148.20–151.85 MHz`) plus `±0.01 MHz` vernier tuning onto off-grid `148.42 MHz`, battery drain & 6V cell swaps, carryable/deployable world radio boxes, audio-masking tradeoff (louder speaker eases dread while softening threat audio), and 6 sourced CC0 ambient/horror music tracks on the `Music` bus.
- **Hidden Mental Strain & Threats:** No visible sanity meter. Hidden strain rises in dead zones, darkness, storms, and `148.42` exposure, recovering at warm stoves and Green Islands. Distinct dry-biome **Blight Tendrils** and ambiguous **Woodland Beings** escalate across relay tiers `0 → 3` leading into the **Station HF-01** finale and end-of-run debrief.
- **Menus, Saves & Accessibility:** Title screen, 4-slot Schema v2 saves + legacy import, persistent audio/graphics/camera/survival settings, full input remapping, high-contrast/text-scaling options, subtitles/captions, and ledger-generated credits.

---

## Controls (Quick Reference)

| Key | Action |
|---|---|
| `W A S D` | Move (`Shift` Sprint, `Space` Jump, `C` Crouch) |
| `V` | Toggle First-Person / Third-Person camera modes |
| `F` | Toggle 6V Halogen Torch (also unbuckle during Cold Open) |
| `E` | Interact (pickups, generators, breakers, stoves, cots, notes, radios, bodies) |
| `Tab` | Open Inventory / Vitals / Clothing / Campcraft |
| `M` / `Q` | Unfold Paper USGS 1:24,000 Quad Map (requires free hands) |
| `J` | Open Field Logbook (`FILES`) |
| `R` | Open Handheld RF-1994 VHF Transceiver |
| `B` | Toggle Lensatic Compass |
| `H` / `G` | Drop or Pick Up Duffel Bag / Rucksack |
| `1–4` | Quick-slot items |
| `Esc` | Pause Menu (Save, Load, Settings, Field Guide, Credits) |

Full mechanics and survival tips live in [Docs/PLAYER_GUIDE.md](Docs/PLAYER_GUIDE.md).

---

## Running from Source

- **Requirements:** Godot **4.8+** with **Forward+ (Vulkan)** support.
  - *Tip for entry-level GPUs (e.g., GeForce MX450 / Iris Xe):* Open **Settings → Graphics** and switch preset to **Medium** or **Low**, or launch at `1280×720`.
- **Run in editor or CLI:**
  ```bash
  godot --path .
  ```
- **Skip Cold Open while testing:**
  ```bash
  SKIP_COLD_OPEN=1 godot --path . res://scenes/CascadeWorld.tscn
  ```
- **Asset Test Bench:** Open `test-bench/AssetTestBench.tscn` or run:
  ```bash
  NO_MOUSE_CAPTURE=1 godot --path . -s res://test-bench/capture_bench.gd
  ```

*Note:* The debug-only `F8` freecam harness (`DevPlaytestHarness`) is automatically disabled in non-debug release exports (`OS.is_debug_build()`).

---

## Repository Layout

```text
DeadReckoning/
├── scenes/                        # TitleMenu.tscn, CascadeWorld.tscn, PlayerCharacter.tscn
├── scripts/
│   ├── player/                    # ThirdPersonPlayer, CharacterRig
│   ├── systems/                   # Survival, UI, Map, Audio, Radio/Music, Lore, Strain, Threats, Finale, Saves
│   └── world/                     # WorldBlueprint, BiomeRegistry, TerrainSampler, ChunkStreamer, Landmarks
├── shaders/                       # Terrain, water, glass, and atmosphere shaders
├── assets/                        # CC0 3D models, PBR textures, audio SFX, wildlife, and music
├── test-bench/                    # Asset comparison sandbox & mesh bakers
├── playtest_captures/             # Automated Forward+ playtest screenshots & report
└── Docs/
    ├── PLAYER_GUIDE.md            # Controls, survival loop, radio & navigation guide
    ├── ARCHITECTURE.md            # Technical overview, buses, save schema v2 & export notes
    ├── STORY_BIBLE.md             # Full canon timeline, cast, cues & twist design
    └── ASSET_LICENSES.md          # Complete CC0 attribution ledger
```

---

## Credits & Licensing

All third-party 3D models, characters, wildlife, PBR textures, UI sound effects, and music tracks in `assets/` are **CC0 1.0 Universal (Public Domain)** from Poly Haven, Innerscene Corp, Quaternius, Kenney, MakeHuman/CharacterCreator, Nox Sound Design, and OpenGameArt. The bundled `Sky3D` addon and moon map are licensed under **MIT**, and the Milky Way sky panorama (`ESO / S. Brunier`) is licensed under **CC BY 4.0**. See [Docs/ASSET_LICENSES.md](Docs/ASSET_LICENSES.md) and [assets/audio/CREDITS.txt](assets/audio/CREDITS.txt) for complete attribution and license notices.
