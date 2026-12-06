# Alan Wake Asset Upgrade Test Bench (`test-assets` / `test-bench`)

Dedicated sandbox scene & asset baking pipeline for upgrading stylized Quaternius/Kenney placeholder assets to photorealistic **CC0 1.0** Pacific Northwest conifers and weathered *Alan Wake*-style props from Poly Haven.

## Visual Comparisons

### Side-by-Side Test Bench Stage
| Overview Comparison (Legacy Left vs. Poly Haven HD Right) | Legacy Stylized vs. PNW Photogrammetry Firs |
| :---: | :---: |
| ![Bench Overview](renders/01_bench_overview.png) | ![Trees Old vs New](renders/02_trees_old_vs_new.png) |

| `pnw_fir_01` – `pnw_fir_03` Foliage Detail | Weathered *Alan Wake* Roadside & Interior Props |
| :---: | :---: |
| ![PNW Fir Closeup](renders/03_new_fir_trees_closeup.png) | ![Alan Wake Props](renders/04_new_alan_wake_props.png) |

### In-World Verification Renders (`CascadeWorld.tscn`)

| Crash Site (`pnw_fir`, Jersey barriers, streetlamp, utility box) | Safe House Cabin Exterior & Twilight Forest Skyline |
| :---: | :---: |
| ![World Crash Site](renders/world_01_crash_site_pnw.png) | ![World Safe House Exterior](renders/world_02_safehouse_exterior.png) |

| Safe House Interior (`wooden_bookshelf_worn`, `binoculars`, `vintage_flashlight`) | Campsite (`_place_hd_expedition_tent`, `wooden_picnic_table`) |
| :---: | :---: |
| ![World Safe House Interior](renders/world_03_safehouse_interior.png) | ![World Campsite](renders/world_04_campsite_hd.png) |

![World Ranger Outpost](renders/world_05_ranger_outpost_hd.png)

---

## Contents of `res://test-bench/`

- [AssetTestBench.tscn](AssetTestBench.tscn) & [asset_test_bench.gd](asset_test_bench.gd): Interactive Forward+ comparison arena (`X < 0` legacy Quaternius/Kenney vs. `X > 0` Poly Haven HD assets under misty dusk lighting).
- [capture_bench.gd](capture_bench.gd): Automated camera sweep rendering `1920x1080` comparison screenshots into [renders/](renders/).
- [build_pnw_firs.gd](build_pnw_firs.gd): Generates compact `.res` `ArrayMesh` variants (`pnw_fir_01..03.res` & `pnw_dead_01..03.res`) with LODs and alpha-cutout Douglas fir needle boughs under `res://assets/models/trees_hd/baked/`.

## Replaced World Assets (`CascadeAssetBank` & `CascadeLandmarks`)

1. **Forestry & Canopy Foliage (`scripts/world/cascade_asset_bank.gd`)**
   - `PineTree_1..5` (Quaternius stylized) -> `pnw_fir_01..03.res` (`res://assets/models/trees_hd/baked/`, photogrammetry Douglas firs scaled `0.50x`)
   - `DeadTree_1..6` (Quaternius stylized) -> `pnw_dead_01..03.res` (`res://assets/models/trees_hd/baked/`, skeletal photogrammetry snags scaled `0.50x`)
   - Added `dead_tree_trunk_02` and `bark_debris_01` (`res://assets/models/forest/`) to downed log and forest branch scatter buckets.

2. **Landmarks & Roadside Props (`scripts/world/cascade_landmarks.gd`)**
   - `barrier-strong.glb` / `barrier-strong-damaged.glb` -> `concrete_road_barrier` / `concrete_road_barrier_02`
   - `fence-fortified.glb` -> `modular_chainlink_fence` (chainlink perimeter runs)
   - `truck-green-cargo.glb` & `dumpster-open.glb` -> `covered_car`, `wooden_barrels_01`, `utility_box_02`
   - `log_stackLarge.glb` -> `_place_hd_log_pile` (creosote timber stacks)
   - `tent_smallOpen.glb` & `campfire-stand.glb` -> `_place_hd_expedition_tent` (waxed canvas A-frame with timber ridgepole, crossed stakes, guy-ropes & pegs) and `wooden_picnic_table` + `wooden_lantern_01`
   - `sign.glb` -> `_place_hd_trail_sign` (weathered USFS signpost)
   - Added Pacific Northwest cabin, outpost, and crash-site props (`assets/models/props_hd/`): `street_lamp_01`, `industrial_caged_sconce`, `industrial_pipe_lamp`, `wooden_lantern_01`, `wooden_bookshelf_worn`, `wooden_crate_02`, `wooden_barrels_01`, `utility_box_02`, `binoculars`, `vintage_flashlight`, `boombox`, `bolt_action_rifle_7_62`.

## Running the Test Bench

Open `res://test-bench/AssetTestBench.tscn` in Godot, or capture all comparison views from the command line:

```bash
NO_MOUSE_CAPTURE=1 godot --path /home/koundinyag/DeadReckoning -s res://test-bench/capture_bench.gd
```

Preview renders are saved to `test-bench/renders/`.
