# Devlog 05: Full Module Decomposition

## Summary
The four oversized scripts flagged during the engineering audit have been decomposed into dedicated, responsibility-driven modules while preserving existing public APIs, signals, scene references, and runtime behavior.

## Line-Count Reductions at Public Entry Points
- `scripts/systems/diegetic_ui_overlays.gd`: 3,336 -> 5 lines (facade extending `DiegeticUIManager`)
- `scripts/world/cascade_landmarks.gd`: 2,154 -> 14 lines (facade preserving loot pool constants and `build_landmark()`)
- `scripts/systems/survival_inventory.gd`: 1,440 -> 402 lines (facade holding live state and signals)
- `scripts/systems/world_audio_controller.gd`: 971 -> 176 lines (coordinator owning subsystem instances)

## Module Trees
- `scripts/ui/` (25 files, 3,857 lines, largest: `diegetic_ui_manager.gd`, 538 lines)
  - `hud/`, `inventory/`, `map/`, `files/`, `radio/`, `thumbnails/`, `dialogs/`, `navigation/`
  - Retains shared helpers `scripts/systems/ui/diegetic_widgets.gd` and `scripts/systems/ui/ui_focus_navigation.gd` without duplication.
- `scripts/world/landmarks/` (30 files, 2,301 lines, largest: `construction/structural_details.gd`, 425 lines)
  - `cascade_landmark_factory.gd`, `landmark_primitives.gd`, `builders/` (14 independent builders), `construction/` (5), `dressing/` (4), `storytelling/` (3), `loot/` (2).
- `scripts/systems/survival/` (16 files, 1,531 lines, largest: `inventory/inventory_pickups.gd`, 210 lines)
  - `survival_controller.gd`, `survival_vitals.gd`, `survival_simulation.gd`, `inventory/` (5), `equipment/` (3), `consumables/` (4), `persistence/survival_serializer.gd` (guards numeric deserialization against NaN/Inf and clamps out-of-range values).
- `scripts/systems/audio/` (14 files, 1,113 lines, largest: `player/player_footsteps.gd`, 278 lines)
  - `spatial/` (3), `player/` (3), `environment/` (4), `playback/` (3), `ui/ui_audio_feedback.gd`.
- `scripts/data/` (12 files, 743 lines, largest: `survival_state.gd`, 101 lines)
  - Added `SurvivalState` (`survival_state.gd`) and `AudioEvent` (`audio_event.gd`).

## Superseded Helpers Removed
After confirming zero remaining callers across `scripts/`, `scenes/`, and `tests/`:
- `scripts/systems/ui/item_thumbnail_studio.gd` (replaced by `scripts/ui/thumbnails/thumbnail_studio.gd`)
- `scripts/world/landmarks/landmark_vignettes.gd` (replaced by `scripts/world/landmarks/storytelling/storytelling_vignettes.gd`)
- `scripts/systems/inventory/inventory_serializer.gd` (replaced by `scripts/systems/survival/persistence/survival_serializer.gd`)
- `scripts/systems/audio/audio_library_loader.gd` (consolidated into `scripts/systems/audio/playback/audio_bank_loader.gd`)
- `scripts/systems/audio/audio_surface_detector.gd` (consolidated into `scripts/systems/audio/player/player_footsteps.gd`)

## Architectural Rules Verified
- No circular dependencies between extracted modules; facades delegate downward along a DAG.
- External private compatibility shims on `DiegeticUIManager` (`_hud_safe_frame`, `_show_toast()`) kept intentionally for `pause_menu_overlay.gd` and `dev_playtest_harness.gd`.
- `SurvivalInventory` exposes clean helper methods (`roll_survival_chance()`, `stash_bag_contents()`, `take_bag_contents()`) so sub-modules avoid reading `_rng`, `_rucksack_items`, or `_duffel_items` directly.
- Static integrity scan: 0 decorative comments, 0 hardcoded machine paths, 0 secrets.
