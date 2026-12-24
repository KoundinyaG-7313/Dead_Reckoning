# Devlog 01: Baseline Audit and Typed Data Contracts

Date: 2026-12-24
Branch: `engineering/refactor`
Commit: `5eb134e`

## Goals
Before modifying any runtime subsystem, establish a clean baseline on branch `engineering/refactor` (preserving `main` at `b53a4c5` as reference), record reproducible benchmarks, and introduce strongly typed data contracts for core cross-module payloads.

## Summary of Changes
1. **Baseline Audit (`Docs/devlogs/baseline_audit.md`):**
   - Verified Godot `4.8.stable.arch_linux.6b1d9928d` against `project.godot` (`4.7`, `Forward Plus`).
   - Enumerated `49` `.gd` scripts, `5` `.gdshader` shaders, `5` `.tscn` scenes, `1` `.tres` resource.
   - Confirmed `0` GDScript parse errors, `0` unreferenced scripts, `0` hardcoded local paths/secrets, and `0` unused shader uniforms.
   - Identified the four oversized scripts targeted for decomposition (`diegetic_ui_overlays.gd`, `cascade_landmarks.gd`, `survival_inventory.gd`, `world_audio_controller.gd`).
   - Identified the redundant `maxf()` overwrite in `scripts/world/forest_mesh_builder.gd`.
2. **Baseline Headless Benchmarks (`tests/benchmarks/`):**
   - `benchmark_terrain_sampling.gd` -> `benchmark_terrain_sampling_baseline.json`
   - `benchmark_chunk_meshing.gd` -> `benchmark_chunk_meshing_baseline.json`
   - `benchmark_chunk_streaming.gd` -> `benchmark_chunk_streaming_baseline.json`
   - Note: baseline meshing JSON recorded `collision_faces: 0` because the benchmark script queried `"collision_faces"` instead of `"col_faces"`; corrected in the subsequent commit so post-refactor runs report true collision face counts.
3. **Typed Data Classes (`scripts/data/`):**
   - `TerrainSampleData`, `BiomeParameters`, `ChunkGenRequest`, `ChunkGenResult`, `LandmarkDefinition`, `LandmarkInstance`, `InventoryItemData`, `InventorySnapshot`, `RadioSignalData`, `WeatherStateData`.
   - Each class defines explicit types, clamping/validation helpers (`from_dict()`, `to_dict()`, `is_valid()`), and ownership comments.

## Verification
- `DATA_PARSE_FAIL=0` across all 10 new data scripts.
- All three baseline benchmark JSON records written from real headless executions on `i5-1135G7` / `15,750 MiB` RAM.
