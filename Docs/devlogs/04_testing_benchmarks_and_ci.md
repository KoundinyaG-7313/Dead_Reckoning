# Devlog 04: Automated Testing, Benchmarks, ADRs, and CI

Date: 2026-12-24
Branch: `engineering/refactor`

## Test Suite (`tests/`)
Built 14 headless `SceneTree` test scripts using a shared assertion helper (`tests/test_assert.gd`) and runner (`tests/run_all_tests.sh`, with per-test `timeout 60` guards):

- **Unit — World:** `test_terrain_sampler.gd`, `test_chunk_mesher.gd`, `test_chunk_coordinates.gd`, `test_floating_origin.gd`, `test_biome_classification.gd`
- **Unit — Systems:** `test_inventory.gd`, `test_save_system.gd`, `test_radio_system.gd`, `test_weather.gd`
- **Unit — Rendering:** `test_material_parameters.gd`
- **Integration:** `test_chunk_streaming.gd`, `test_world_generation.gd`, `test_save_load_roundtrip.gd`, `test_player_world_interaction.gd`

## Real Bugs Caught by the Test Suite
1. **Dropped save fields in `InventorySerializer` (`scripts/systems/inventory/inventory_serializer.gd`):** `export_dict()` and `apply_dict()` omitted `collected_documents`, `quick_slots`, `equipped_item_id`, and `active_hotbar_slot`. Fixed while keeping backward compatibility for older save dicts.
2. **Missing closing brace in `shaders/cascade_sky.gdshader`:** `void sky()` lacked its terminating `}`, failing shader compilation under headless validation (`test_material_parameters.gd`). Restored the closing brace; all 5 shaders now compile cleanly with `97` passing assertions.
3. **Key mismatch in `ChunkGenResult` & `benchmark_chunk_meshing.gd`:** Aligned collision face lookup to `"col_faces"`.

## Documentation & Governance Added
- 7 factual Architecture Decision Records under `architecture/` (`ADR-001` through `ADR-007`) plus `architecture/README.md`.
- Updated `Docs/ARCHITECTURE.md` (including fixing the legacy `chunk_mesh_builder.gd` typo to `chunk_mesher.gd`).
- `Docs/devlogs/benchmark_comparison.md` comparing baseline vs. post-refactor JSON records honestly.
- `.github/workflows/godot-validation.yml` pinned to Godot `4.8-stable` (`actions/checkout@v4`, `actions/cache@v4`, `actions/upload-artifact@v4`) executing headless import, full GDScript parse check, shader/scene validation, and all 14 automated tests.

## Known Remaining Limitations
- `diegetic_ui_overlays.gd`, `cascade_landmarks.gd`, and `survival_inventory.gd` remain large monoliths even after extracting `ui/`, `landmarks/`, and `inventory/` helpers; further splitting by tab/archetype is good incremental follow-up work.
- `ChunkDeltaStore.save_to_disk()` writes directly without atomic temp-file swap or `.bak` rotation, and `load_from_disk()` checks `world_size_m` without checking `world_seed`.
- Headless validation cannot exercise real GPU Forward+ rendering (SSR, SDFGI, AgX, volumetric fog); visual regression checks still require a desktop GPU session.
- `project.godot` lists feature `"4.7"` while CI and local verification run Godot `4.8.stable`.
