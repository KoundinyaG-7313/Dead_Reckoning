# Baseline Engineering Audit — Dead Reckoning

Date: 2026-12-24
Branch: `engineering/refactor`
Reference Branch: `main` (`b53a4c598099259ea102856d163ffac643c36fd0`)

## Environment
- Godot engine: `4.8.stable.arch_linux.6b1d9928d`
- `project.godot` declared features: `4.7`, `Forward Plus` (`renderer/rendering_method="forward_plus"`)
- CPU: `11th Gen Intel(R) Core(TM) i5-1135G7 @ 2.40GHz` (8 logical cores)
- RAM: `15,750 MiB`
- GPU: `NVIDIA GeForce MX450` (`2,048 MiB` VRAM)
- Headless benchmark driver: `headless` (`gpu="headless_dummy"`)

## Repository Inventory
- Total tracked source/config/scene/shader files scanned: `28,051` lines
- `.gd` scripts (runtime + `test-bench/`): `49` files (`45` named `class_name` types)
- `.gdshader` files: `5` files (`blight_tendril`, `cascade_sky`, `cascade_terrain`, `cascade_water`, `forest_terrain`)
- `.tscn` scenes: `5` files (`TitleMenu`, `CascadeWorld`, `ForestWorld`, `PlayerCharacter`, `AssetTestBench`)
- `.tres` resources: `1` file (`default_bus-layout.tres`)
- Project configs: `project.godot`, `export_presets.cfg`

## Oversized Scripts Targeted for Decomposition
- `scripts/systems/diegetic_ui_overlays.gd`: `3,336` lines
- `scripts/world/cascade_landmarks.gd`: `2,154` lines
- `scripts/systems/survival_inventory.gd`: `1,440` lines
- `scripts/systems/world_audio_controller.gd`: `970` lines

## Baseline Static Findings
- GDScript parse check across all files in `scripts/`: `BASELINE_PARSE_FAIL=0`
- Unreferenced scripts in `scripts/`: `0` (all `45` named classes are referenced)
- Hardcoded local filesystem paths or credentials: `0` (matches on `secret` were `secret_exit_*` gameplay variables)
- Decorative comment markers/dashes/arrows/tags flagged: `29`
- Short class-reference cycles (`<=4` hops): `32` (mostly centered around `CascadeWorldBuilder` <-> `DiegeticUIOverlays` / `PauseMenuOverlay` / `WorldInteractionController` / `FinaleDirector` / `ThreatsSystem`)
- Confirmed redundant assignment in `scripts/world/forest_mesh_builder.gd` lines 113–115:
  `local_y = maxf(water_y, bed_y + 0.42)` is immediately overwritten by `local_y = lerpf(water_y, bed_y + 0.34, 0.55)`.

## Baseline Headless Benchmarks (Seed `4041994`, Chunk `128 m`)
Source JSON records:
- `Docs/devlogs/benchmark_terrain_sampling_baseline.json`
- `Docs/devlogs/benchmark_chunk_meshing_baseline.json`
- `Docs/devlogs/benchmark_chunk_streaming_baseline.json`

| Metric | Value |
|---|---|
| `WorldBlueprint` generation | `4,872.72 ms` |
| `TerrainSampler.sample_point` (`4,000` iters) | avg `0.0502 ms`, median `0.0480 ms`, p95 `0.0710 ms` |
| Spatial road+river query (`4,000` iters) | avg `0.0102 ms`, median `0.0070 ms`, p95 `0.0210 ms` |
| `ChunkMesher` LOD 0 w/ collision (`64x64`, `8,704` tris) | avg `262.09 ms`, median `264.26 ms`, p95 `329.81 ms` |
| `ChunkMesher` LOD 0 no collision (`64x64`, `8,704` tris) | avg `248.66 ms`, median `249.79 ms`, p95 `267.62 ms` |
| `ChunkMesher` LOD 1 (`32x32`, `2,304` tris) | avg `77.97 ms`, median `73.65 ms`, p95 `101.11 ms` |
| `ChunkMesher` LOD 2 (`16x16`, `640` tris) | avg `23.50 ms`, median `23.06 ms`, p95 `26.67 ms` |
| `ChunkStreamer.preload_initial_chunks` (`121` chunks, radius `5`) | wall `5,159.15 ms`, worker sum `9,745 ms`, max single commit `2,443 ms` |
| `ChunkStreamer.clear_all_chunks` | `3.53 ms` |
| Static memory (before / loaded / after unload / peak) | `1,002.56 / 1,258.02 / 1,257.86 / 1,270.78 MB` |

Note: `static_mem_after_unload_mb` stays near `static_mem_loaded_mb` immediately after `clear_all_chunks()` because `queue_free()` defers node deletion to end-of-frame and `CascadeAssetBank` retains loaded shared meshes/textures for subsequent chunks.

## High-Level Subsystem Dependency Summary
- Core data & generation: `BiomeRegistry` -> `WorldBlueprint` -> `TerrainSampler` -> `ChunkMesher` -> `ChunkStreamer` (note: `WorldBlueprint` references `BiomeRegistry` constants/classification).
- Coordinate authority: `FloatingOrigin` -> `ChunkStreamer`, `CascadeWorldBuilder`, `ThirdPersonPlayer`, `WorldAudioController`, `WorldInteractionController`, `WildlifeSystem`, `ThreatsSystem`, `RadioMusicSystem`, `MentalStrainSystem`.
- Scene orchestrator: `CascadeWorldBuilder` constructs and wires all runtime subsystems.
- Presentation & menus: `DiegeticUIOverlays`, `PauseMenuOverlay`, `SettingsPanel`, `TitleMenuScreen`, `ColdOpenSequence`, `FinaleDirector`.
- Persistence: `ChunkDeltaStore` + `SaveSlotManager` + `GameSettingsService` + `InputRebindService` + `UISettingsState`.
