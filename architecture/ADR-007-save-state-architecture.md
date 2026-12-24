# ADR-007: Schema v2 Delta-Based Save State

- Status: Accepted
- Primary Files: `scripts/systems/chunk_delta_store.gd`, `scripts/systems/save_slot_manager.gd`, `scripts/systems/inventory/inventory_serializer.gd`

## 1. Context and Problem
Serializing all `250,000` chunks of a 64 km x 64 km procedural world is infeasible. Only player-driven mutations (collected pickups, powered generators, activated relay towers, carved tree blazes, dropped bags, grease-pencil map strokes, discovered clues, radio box states, finale/strain state, inventory, and clock/weather) need persistence.

## 2. Requirements
- Compact, human-inspectable, versioned save files covering world progress, inventory/gear, map marks, clues, settings snapshot, and finale state.
- Reject incompatible world dimensions cleanly instead of silently corrupting positions.
- Support autosave plus 3 manual slots under `user://saves/` alongside legacy quick-save discovery.
- Keep serialization logic decoupled from `SurvivalInventory` gameplay mutation logic.

## 3. Alternatives Considered
- **Binary chunk diff database:** Higher density if terrain deformation existed, but opaque to inspect and unnecessary without voxel/heightfield sculpting.
- **Godot `Resource` (`.tres`/`.res`) serialization:** Convenient for editor objects, but couples saves tightly to script paths and introduces deserialization risks on untrusted files.
- **Versioned JSON delta (`SAVE_SCHEMA_VERSION = 2`):** Compact, readable, diffable, and straightforward to validate field by field.

## 4. Selected Implementation
`ChunkDeltaStore` holds all persistent world mutations with `SAVE_SCHEMA_VERSION = 2` and writes JSON via `save_to_disk()`. `InventorySerializer` isolates `SurvivalInventory` serialization and exposes typed `InventorySnapshot` export. `SaveSlotManager` manages `autosave`, `slot_1..slot_3`, and optional legacy `user://detour_world_delta.json` metadata summaries and scene-transition handoff (`pending_launch`). On load, `ChunkDeltaStore.load_from_disk()` checks `world_size_m` compatibility, restores typed vectors (`Vector3`/`Vector2`/`Vector2i`), and fills missing schema keys (`mental_strain`, `radio_calls_answered`, `blight_hits`, `being_sightings`, `being_hits`, `hf_hatch_inspected`) with safe defaults.

## 5. Technical Justification
Because `WorldBlueprint` and `TerrainSampler` deterministically reconstruct baseline terrain and landmarks from `world_seed`, storing only the delta keeps save files tiny (typically tens of kilobytes) and resilient to visual/mesh refactors.

## 6. Trade-offs
- JSON lacks native `Vector3`/`Vector2i` types, requiring explicit array-to-vector conversion during save/load.
- World-space coordinates stored in saves must match the current `WorldBlueprint.WORLD_SIZE` (`64000.0 m`) and seed.

## 7. Known Limitations
- Writes go directly to the target file path via `FileAccess.open(..., WRITE)` without temp-file atomic rename + backup rotation; an unexpected power loss mid-write could truncate a save slot.
- `world_seed` is stored and displayed in slot summaries, but `load_from_disk()` currently validates `world_size_m` strictly without verifying `world_seed` match when loading directly into an already-instantiated world.

## 8. Testing and Verification
- `tests/unit/systems/test_inventory.gd` tests `InventorySnapshot` validation and `export_save_dict()` / `apply_save_dict()` fidelity.
- `tests/unit/systems/test_save_system.gd` tests persistence of pickups, generators, relays, escalation tier, carved blazes, dropped bags, logbook entries, and mismatched `world_size_m` rejection.
- `tests/integration/test_save_load_roundtrip.gd` verifies full multi-system capture, save, reload, and restoration of player world position, inventory, clock/weather, map strokes, clues, and radio states.

## 9. Conditions for Reconsidering the Decision
Reconsider if write durability requirements call for atomic temp-file swap + `.bak` recovery, or if future runtime terrain deformation demands binary region delta storage.
