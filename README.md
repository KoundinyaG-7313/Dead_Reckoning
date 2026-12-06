# The Detour — Cascade Exclusion Zone (`DeadReckoning`)

An atmospheric Pacific Northwest wilderness survival & navigation horror game built in **Godot 4.7.2 (Forward+)** with photorealistic **CC0 1.0** photogrammetry foliage/props, AgX tonemapping, Sky3D dynamic seasons/weather, and diegetic field-craft survival mechanics.

> **Branch:** `test-assets` — features the upgraded *Alan Wake*-inspired Pacific Northwest HD asset pack (`assets/models/trees_hd/`, `assets/models/props_hd/`) and the side-by-side interactive [Asset Test Bench](test-bench/README.md).

---

## Visual Showcase (`test-assets` Branch)

### Side-by-Side Legacy vs. Upgraded *Alan Wake* HD Assets
![Test Bench Overview](test-bench/renders/01_bench_overview.png)

| Pacific Northwest Photogrammetry Firs (`pnw_fir_01..03`) | Weathered Timber, Cast-Iron Streetlamp & Roadside Props |
| :---: | :---: |
| ![PNW Firs Closeup](test-bench/renders/03_new_fir_trees_closeup.png) | ![Alan Wake Props](test-bench/renders/04_new_alan_wake_props.png) |

### In-World Upgraded Landmarks (`CascadeWorld.tscn`)

| Kilometer 0 Highway Crash Site | Safe House Cabin Exterior |
| :---: | :---: |
| ![Crash Site PNW](test-bench/renders/world_01_crash_site_pnw.png) | ![Safe House Exterior](test-bench/renders/world_02_safehouse_exterior.png) |

| Safe House Interior & Real-Time Planar Mirror | Backcountry Campsite (A-Frame Tent & Fire Pit) |
| :---: | :---: |
| ![Safe House Interior](test-bench/renders/world_03_safehouse_interior.png) | ![Campsite HD](test-bench/renders/world_04_campsite_hd.png) |

![Ranger Outpost HD](test-bench/renders/world_05_ranger_outpost_hd.png)

---

## Key Features

### World & Atmosphere (`CascadeWorld.tscn`)
- **Floating-Origin Open World (`scripts/world/`):** Streamed multi-biome Cascade terrain (`CascadeWorldBuilder`, `ChunkStreamer`, `ChunkMesher`, `ChunkScatterSolver`, `FloatingOrigin`) with deterministic highways, logging trails, creeks, bridges, relay towers, quarantine checkpoints, industrial rail yards, safe houses, ranger outposts, and backcountry campsites.
- **Pacific Northwest Photogrammetry Assets:** Baked LOD `ArrayMesh` Douglas fir trees (`pnw_fir_01..03.res`) and skeletal dead snags (`pnw_dead_01..03.res`) paired with weathered CC0 props (`street_lamp_01`, `concrete_road_barrier`, `industrial_caged_sconce`, `wooden_bookshelf_worn`, `wooden_picnic_table`, `wooden_crate_02`, `wooden_barrels_01`, `utility_box_02`, `wooden_lantern_01`, `binoculars`, `vintage_flashlight`, `boombox`, `bolt_action_rifle_7_62`).
- **Dynamic Sky3D Weather & Lighting (`WorldClockWeather`):** Astronomical day-night cycle across autumn/winter/spring/summer with drizzle, heavy rain, dense fog, sleet, winter blizzard, volumetric fog, wet PBR clearing puddles, and real-time interior `PlanarMirror` reflections.

### Explorer & Survival Systems (`scripts/player/`, `scripts/systems/`)
- **53-Bone Rigged Third/First-Person Explorer (`ThirdPersonPlayer`, `CharacterRig`):** Smooth walk/sprint/crouch/jump locomotion, camera framing toggle, physical chest flashlight beam, and playable cab escape cold open (`ColdOpenSequence`).
- **Backcountry Campcraft, Food & Water Safety (`SurvivalInventory`, `WorldInteractionController`, `DiegeticUIOverlays`):**
  - Distinct field rations (**MREs**, **Hearty Camp Stew**, **Pemmican & Trail Mix**, **Freeze-Dried Alpine Meals**).
  - Clean vs. untreated canteen tracking, creek/river refills & winter snow packing, **Waterborne Illness** risk, cabin woodstove boiling, **Iodine Purification Tabs**, **15L Backcountry Pump Filter**, and portable isobutane **Pocket Camp Stove** (`4` burns per canister).
  - Physical afflictions & targeted medical gear (bleeding, ankle sprains, hypothermia/frostbite risk, waterborne illness, splints, bandages, trauma medkits).
  - Drop/inspect **Rucksack** and **Duffel** bags, carve tree blazes, throw magnesium road flares, repair sanctuary generators, throw relay breakers, and inspect a live **USGS topographic map** and **lensatic compass**.

---

## Controls

| Key / Input | Action |
| :--- | :--- |
| **`W A S D` / Arrow Keys** | Move / Traverse terrain |
| **`Shift`** | Sprint |
| **`Ctrl`** | Crouch |
| **`Space`** | Jump |
| **`Mouse`** | Orbit third-person / first-person look (`Esc` releases cursor) |
| **`V`** | Toggle camera framing / first-person vs. over-shoulder chase |
| **`C`** | Toggle alternate camera offset |
| **`F`** | Toggle chest flashlight |
| **`E`** | Context interact (loot caches, boil/cook at stove, generators, breakers, fill water / pack snow) |
| **`Q`** | Throw burning magnesium road flare |
| **`X`** | Carve trail blaze on nearby tree trunk |
| **`Tab`** | Open Bag Inspection, Provisions, Campcraft & Body Status panel |
| **`M`** | Open USGS Topographic Field Map |
| **`J` / `L`** | Open Field Logbook |
| **`R`** | Open VHF Radio Tuning Face |
| **`B`** | Toggle Lensatic Compass overlay |
| **`1` – `4`** | Use quick slots |
| **`G` / `H`** | Drop or recover Rucksack / Duffel bag |
| **`F5`** | Quick save / checkpoint |
| **`F1` / `P` / `F6` / `F8` / `F9`** | Developer playtest harness & freecam (`DevPlaytestHarness`) |

---

## Repository Structure

```text
DeadReckoning/
├── scenes/
│   ├── CascadeWorld.tscn          # Main open-world Cascade Exclusion Zone scene
│   ├── ForestWorld.tscn           # Earlier showcase clearing scene
│   └── PlayerCharacter.tscn       # 53-bone rigged explorer character
├── scripts/
│   ├── player/                    # ThirdPersonPlayer, CharacterRig
│   ├── systems/                   # SurvivalInventory, DiegeticUIOverlays, WorldClockWeather,
│   │                              # WorldInteractionController, WorldAudioController,
│   │                              # UsgsMapController, ColdOpenSequence, PlanarMirror, ItemRegistry
│   └── world/                     # CascadeWorldBuilder, CascadeAssetBank, CascadeLandmarks,
│                                  # WorldBlueprint, TerrainSampler, ChunkStreamer, FloatingOrigin
├── shaders/                       # Terrain splatting, water, planar mirror, weather shaders
├── assets/
│   ├── characters/                # CC0 MakeHuman/CharacterCreator rigged body & garments
│   ├── models/trees_hd/baked/     # Baked LOD pnw_fir_01..03.res & pnw_dead_01..03.res
│   ├── models/props_hd/           # Poly Haven CC0 Alan Wake props & textures
│   ├── models/forest/, props/, vehicles/, kenney/, trees/
│   ├── textures/ & audio/         # PBR terrain/wall maps & directional audio banks
├── test-bench/                    # Asset comparison sandbox (AssetTestBench.tscn & renders/)
└── Docs/
    └── ASSET_LICENSES.md          # Complete CC0 1.0 Public Domain attribution list
```

---

## Running & Asset Test Bench

- **Launch main game in Godot 4.7+:** Open `project.godot` and run [CascadeWorld.tscn](scenes/CascadeWorld.tscn).
- **Open Asset Test Bench:** Open [test-bench/AssetTestBench.tscn](test-bench/AssetTestBench.tscn) or follow [test-bench/README.md](test-bench/README.md).
- **Capture Test Bench comparison screenshots headless/offscreen:**

```bash
NO_MOUSE_CAPTURE=1 godot --path /home/koundinyag/DeadReckoning -s res://test-bench/capture_bench.gd
```

- **Rebuild baked PNW Douglas Fir `.res` meshes:** See [test-bench/build_pnw_firs.gd](test-bench/build_pnw_firs.gd).

---

## Assets & Licensing

All 3D models, baked foliage meshes, characters, and PBR textures in `assets/` are **CC0 1.0 Universal (Public Domain)** from Poly Haven, MakeHuman/CharacterCreator, Quaternius, and Kenney. See [Docs/ASSET_LICENSES.md](Docs/ASSET_LICENSES.md) for the full asset inventory.
