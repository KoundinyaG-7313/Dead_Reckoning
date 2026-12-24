# Technical Architecture — Dead Reckoning

Reference for the Godot 4 Forward+ codebase (`res://`).
See also [architecture/README.md](../architecture/README.md) for Architectural Decision Records (ADR-001 through ADR-007) and `Docs/devlogs/` for baseline audits, refactor devlogs, and benchmark records.

## Core Scenes
- `scenes/TitleMenu.tscn` (`TitleMenuScreen`) — Main menu, Briefing, New Deployment (seeded), 4-slot Load, Settings, Credits.
- `scenes/CascadeWorld.tscn` (`CascadeWorldBuilder`) — 64 × 64 km world orchestrator and runtime systems host.
- `scenes/PlayerCharacter.tscn` (`ThirdPersonPlayer` + `CharacterRig`) — Unified FP/TP controller, clothing visuals, held 3D items, and halogen flashlight.
- `scenes/ForestWorld.tscn` — Legacy single-mesh forest scene using `shaders/forest_terrain.gdshader`.

## Typed Data Contracts (`scripts/data/`)
Predictable cross-module payloads are modeled as typed `RefCounted` classes with explicit properties, validation helpers (`from_dict()`, `to_dict()`, `is_valid()`), and ownership contracts:
- World & Streaming: `TerrainSampleData`, `BiomeParameters`, `ChunkGenRequest`, `ChunkGenResult`, `LandmarkDefinition`, `LandmarkInstance`
- Systems: `InventoryItemData`, `InventorySnapshot`, `RadioSignalData`, `WeatherStateData`, `SurvivalState`, `AudioEvent`

## System Modules (`scripts/systems/`, `scripts/ui/`)
| Script / Subpackage | Responsibility |
|---|---|
| `survival_inventory.gd` | Public facade holding live survival/inventory state and signals (402 lines) |
| `survival/` | 16 domain modules: `survival_controller.gd`, `survival_vitals.gd`, `survival_simulation.gd`, `inventory/` (5), `equipment/` (3), `consumables/` (4), `persistence/survival_serializer.gd` |
| `item_registry.gd` | Data-driven catalog for items, clothing stats, weights, max stacks, and studio icon configs |
| `diegetic_ui_overlays.gd` | Compatibility facade extending `DiegeticUIManager` (5 lines) |
| `../ui/` | 25 UI modules: `diegetic_ui_manager.gd`, `hud/` (6), `inventory/` (7), `map/` (2), `files/` (2), `radio/` (1), `thumbnails/` (2), `dialogs/` (2), `navigation/` (2) |
| `ui/ui_focus_navigation.gd` | Consistent keyboard/mouse focus navigation helpers |
| `ui/diegetic_widgets.gd` | Self-contained `EcgStrip`, `CompassDial`, and `MapPinOverlay` controls |
| `usgs_map_controller.gd` | Multi-tile 64 × 64 km topographic map renderer, grease-pencil strokes, auto-staggered clue pins |
| `world_interaction_controller.gd` | Raycast/proximity interaction prompts, pickups, generators, breakers, stoves, cots, field notes, bodies, carcasses, radio boxes, HF-01 hatch/console |
| `world_audio_controller.gd` | Public audio coordinator (176 lines) delegating to subsystem instances |
| `audio/` | 14 audio modules: `spatial/` (3), `player/` (3), `environment/` (4), `playback/` (3), `ui/ui_audio_feedback.gd` |
| `radio_music_system.gd` | Handheld/world radio box audio, terrain/weather reception, battery/masking tradeoff, evolving `148.42` broadcasts, `Music` bus crossfader |
| `mental_strain_system.gd` | Hidden strain simulation (no HUD meter), vignette shader, compass jitter, phantom clicks/footsteps/glimpses |
| `threats_system.gd` | Blight Tendrils (dry infected biomes) and Woodland Beings (independent treeline sightings, pursuit, HF-01 ring) |
| `finale_director.gd` | Relay escalation atmosphere shift, HF-01 bowl resonance, phantom rotor audio, 4-beat finale exchange, blackout, debrief |
| `story_lore_registry.gd` | 20 radially tiered documents and 6 sparse body vignettes |
| `wildlife_system.gd` | Biome-segregated living CC0 wildlife vs. untouched blight-border carcasses |
| `chunk_delta_store.gd` | Schema v2 persistent state delta (`powered_sites`, `activated_towers`, `discovered_clues`, `world_radio_states`, `finale_state`, `map_strokes`, `logbook_entries`) |
| `save_slot_manager.gd` | 4-slot save manager (`user://saves/{autosave,slot_1..3}.json`) + legacy `detour_world_delta.json` support |
| `game_settings_service.gd` | Persistent audio/graphics/display/camera/accessibility settings (`user://detour_game_settings.cfg`) |
| `input_rebind_service.gd` | Unified `InputMap` registry, key-glyph mapping, and persistent remapping |
| `ui_settings_state.gd` | Text scale, high-contrast, and subtitle toggles |
| `asset_ledger_parser.gd` | Builds Credits BBCode directly from `Docs/ASSET_LICENSES.md` and `assets/audio/CREDITS.txt` |
| `dev_playtest_harness.gd` | Debug-only `F8` freecam & quick-test panel (gated by `OS.is_debug_build()`) |

## World Generation (`scripts/world/`)
- `world_blueprint.gd` — Deterministic seeded 64 × 64 km layout (highways, rivers, ~960 warped enclaves, 14 landmark types, 512 m spatial buckets).
- `biome_registry.gd` — 32 biome definitions across 5 families.
- `terrain_sampler.gd` — Height, slope, moisture, blight, anomaly, river/road distance queries (`collect_chunk_slices()` for worker batching).
- `chunk_mesher.gd` — Pure-data LOD 0/1/2 mesh, downward 3.5 m edge skirt, collision face, and river water builder.
- `chunk_scatter_solver.gd` — Per-chunk procedural foliage and rock scatter solver.
- `chunk_streamer.gd` — Epoch-validated `WorkerThreadPool` chunk streaming with `ChunkGenRequest`/`ChunkGenResult` state tracking and per-frame commit budgets.
- `floating_origin.gd` — Chunk-aligned integer origin shifts (`128 m` quantization, zero cumulative drift).
- `cascade_landmarks.gd` — Public compatibility facade (14 lines) preserving loot pool constants and `build_landmark()`.
- `landmarks/` — 30 modules: `cascade_landmark_factory.gd`, `landmark_primitives.gd`, `builders/` (14 independent archetype builders), `construction/` (5), `dressing/` (4), `storytelling/` (3), `loot/` (2).

## Automated Tests, Benchmarks & CI
- `tests/unit/world/`, `tests/unit/systems/`, `tests/unit/rendering/` — 10 headless unit tests.
- `tests/integration/` — 4 integration tests covering chunk streaming lifecycle, world generation, save/load round-trip, and player/world interactions.
- `tests/benchmarks/` — Reproducible terrain sampling, chunk meshing, and chunk streaming benchmarks outputting JSON metrics (`BENCH_OUT_TAG`).
- `tests/run_all_tests.sh` — Runs all 14 tests and exits non-zero on failure.
- `.github/workflows/godot-validation.yml` — Pinned Godot `4.8-stable` CI import, parse, shader/scene load, and test runner workflow.

## Audio Buses (`default_bus-layout.tres`)
`Master` (limiter) <- `Ambience` (LPF), `Weather` (LPF), `Footsteps` (reverb), `WorldSFX` (reverb), `UI`, `Radio`, `Music`, `Threats`, `Dialogue`.

## Music Score Auto-Discovery (`assets/audio/music/` & `user://music/`)
Tracks are auto-loaded and crossfaded by filename prefix:
- `calm_*` — Exterior exploration
- `shelter_*` — Green Islands / warm woodstoves
- `tension_*` — Night / Relay Tier 2-3 / high hidden strain
- `blight_*` — Dry infected biomes
- `finale_*` — Station HF-01 climax exchange
- `ending_*` — Blackout and end-of-run debrief

## Floating-Origin & World Border Rules
- Any dynamic world entity storing absolute `world_pos` and updating `node.position = floating_origin.world_to_local(world_pos)` every frame (like `ThreatsSystem`) must **not** be appended to `CascadeWorldBuilder._tracked_nodes`, to avoid double-shifting on recenter events.
- Outer perimeter (`27.8-32.0 km` radius) is sealed naturally by `+280 m` Cascade rim mountains plus a soft clamp at `HALF_WORLD - 450 m` (`31,550 m`).
- Out of the 10 `QUARANTINE_GATE` structures around the rim, **only 1 northern `mountain_pass` gate** is marked `is_mountain_exit = true` (serving as the secret escape ending trigger, with 3 debrief variants for `0`, `1-2`, or `3` relays energized). The other 9 gates remain internal forest checkpoints.

## Exporting Notes
- Verified locally with Godot **4.8.stable.arch_linux.6b1d9928d** (`project.godot` lists feature `"4.7"`, `"Forward Plus"`).
- Export presets are configured in `export_presets.cfg` for **Linux/X11 (`x86_64`)** and **Windows Desktop (`x86_64`)**.
- Release builds automatically omit `DevPlaytestHarness` (`OS.is_debug_build()`).
