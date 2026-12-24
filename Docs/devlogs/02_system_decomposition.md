# Devlog 02: Subsystem Decomposition and Code Hygiene

Date: 2026-12-24
Branch: `engineering/refactor`
Commit: `41ce51a`

## Goals
Extract coherent, single-responsibility modules from the four largest scripts without changing gameplay behavior, circularizing dependencies, or breaking public interfaces.

## Extractions Performed
| Source Script | Extracted Module(s) | Responsibility |
|---|---|---|
| `scripts/systems/diegetic_ui_overlays.gd` (`-267` lines) | `scripts/systems/ui/item_thumbnail_studio.gd` | Offscreen 3D studio icon rendering for inventory/preview items |
| | `scripts/systems/ui/ui_focus_navigation.gd` | Consistent keyboard/mouse focus wiring across UI panels |
| | `scripts/systems/ui/diegetic_widgets.gd` | Self-contained `EcgStrip`, `CompassDial`, and `MapPinOverlay` controls |
| `scripts/world/cascade_landmarks.gd` (`-296` lines) | `scripts/world/landmarks/landmark_primitives.gd` | Reusable geometric/material building primitives for landmarks |
| | `scripts/world/landmarks/landmark_vignettes.gd` | Narrative body/carcass/clutter vignette composition |
| `scripts/systems/survival_inventory.gd` (`-117` lines) | `scripts/systems/inventory/inventory_serializer.gd` | Save/load dictionary serialization and typed `InventorySnapshot` export |
| `scripts/systems/world_audio_controller.gd` (`-70` lines) | `scripts/systems/audio/audio_library_loader.gd` | Audio asset directory discovery and stream loading |
| | `scripts/systems/audio/audio_surface_detector.gd` | Terrain/biome/road surface tag lookup using `TerrainSampleData` |

## Additional Fixes
- **`scripts/world/forest_mesh_builder.gd`:** Resolved the redundant assignment where `local_y = maxf(water_y, bed_y + 0.42)` was immediately overwritten by `lerpf(water_y, bed_y + 0.34, 0.55)`. Preserved damping while enforcing a minimum clearance `maxf(damped_y, bed_y + 0.12)`.
- **`scripts/data/chunk_gen_result.gd` & `tests/benchmarks/benchmark_chunk_meshing.gd`:** Aligned collision face key lookup with `ChunkMesher`'s actual `"col_faces"` key.
- **Comment Hygiene:** Removed decorative banners, arrows, bullets, em-dashes, and tag markers across 10 scripts (`cold_open_sequence.gd`, `diegetic_ui_overlays.gd`, `item_registry.gd`, `radio_music_system.gd`, `story_lore_registry.gd`, `threats_system.gd`, `usgs_map_controller.gd`, `wildlife_system.gd`, etc.) while keeping string literals/BBCode untouched.

## Verification
- Full `scripts/` headless `--check-only` parse check passed with `SCRIPTS_PARSE_FAIL=0`.
- Remaining line counts are still substantial in `diegetic_ui_overlays.gd` (`~3,069` lines), `cascade_landmarks.gd` (`~1,858` lines), and `survival_inventory.gd` (`~1,323` lines); further extraction of individual UI tabs (Map/Inventory/Files/Radio) and landmark archetypes is documented honestly as future incremental polish rather than rushed line-splitting.
