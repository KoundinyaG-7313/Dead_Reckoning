# Technical Architecture — Dead Reckoning

Concise reference for the Godot 4 Forward+ codebase (`res://`).

---

## Core Scenes
- `scenes/TitleMenu.tscn` (`TitleMenuScreen`) — Main menu, Briefing, New Deployment (seeded), 4-slot Load, Settings, Credits.
- `scenes/CascadeWorld.tscn` (`CascadeWorldBuilder`) — 64 × 64 km world orchestrator and runtime systems host.
- `scenes/PlayerCharacter.tscn` (`ThirdPersonPlayer` + `CharacterRig`) — Unified FP/TP controller, clothing visuals, held 3D items, and halogen flashlight.

## System Modules (`scripts/systems/`)
| Script | Responsibility |
|---|---|
| `survival_inventory.gd` | Vitals, 39 garments, campcraft, water treatment, trauma/medical, rest, radio battery/volume/box state |
| `item_registry.gd` | Data-driven catalog for items, clothing stats, weights, max stacks, and studio icon configs |
| `diegetic_ui_overlays.gd` | Inventory grid + live ECG + 3D studio preview viewport, USGS map, `FILES` logbook, RF-1994 faceplate, broadcast/threat captions, compass, hotbar |
| `usgs_map_controller.gd` | Multi-tile 64 × 64 km topographic map renderer, grease-pencil strokes, auto-staggered clue pins |
| `world_interaction_controller.gd` | Raycast/proximity interaction prompts, pickups, generators, breakers, stoves, cots, field notes, bodies, carcasses, radio boxes, HF-01 hatch/console |
| `world_audio_controller.gd` | Surface-aware footsteps, breathing, coughs, heartbeat, weather loops, river 3D audio, shelter LPF/reverb, wildlife calls |
| `radio_music_system.gd` | Handheld/world radio box audio, terrain/weather reception, battery/masking tradeoff, evolving `148.42` broadcasts, `Music` bus crossfader |
| `mental_strain_system.gd` | Hidden strain simulation (no HUD meter), vignette shader, compass jitter, phantom clicks/footsteps/glimpses |
| `threats_system.gd` | Blight Tendrils (dry infected biomes) and Woodland Beings (independent treeline sightings → pursuit → HF-01 ring) |
| `finale_director.gd` | Relay escalation atmosphere shift, HF-01 bowl resonance, phantom rotor audio, 4-beat finale exchange, blackout, debrief |
| `story_lore_registry.gd` | 20 radially tiered documents (`Km 0`, Act I `<7 km`, Act II `7–15 km`, Act III `>=15 km`) and 6 sparse body vignettes |
| `wildlife_system.gd` | Biome-segregated living CC0 wildlife vs. untouched blight-border carcasses |
| `chunk_delta_store.gd` | Schema v2 persistent state delta (`powered_sites`, `activated_towers`, `discovered_clues`, `world_radio_states`, `finale_state`, `map_strokes`, `logbook_entries`) |
| `save_slot_manager.gd` | 4-slot save manager (`user://saves/{autosave,slot_1..3}.json`) + legacy `detour_world_delta.json` support |
| `game_settings_service.gd` | Persistent audio/graphics/display/camera/accessibility settings (`user://detour_game_settings.cfg`) |
| `input_rebind_service.gd` | Unified `InputMap` registry, key-glyph mapping, and persistent remapping |
| `ui_settings_state.gd` | Text scale, high-contrast, and subtitle toggles |
| `asset_ledger_parser.gd` | Builds Credits BBCode directly from `Docs/ASSET_LICENSES.md` and `assets/audio/CREDITS.txt` |
| `dev_playtest_harness.gd` | Debug-only `F8` freecam & quick-test panel (gated by `OS.is_debug_build()`) |

## World Generation (`scripts/world/`)
- `world_blueprint.gd` — Deterministic seeded 64 × 64 km layout (highways, rivers, ~960 warped enclaves, 14 landmark types).
- `biome_registry.gd` — 32 biome definitions across 5 families.
- `terrain_sampler.gd` — Height, slope, moisture, blight, anomaly, river/road distance queries.
- `chunk_streamer.gd` / `chunk_mesh_builder.gd` / `chunk_scatter_solver.gd` — Background chunk meshing, LODs, vegetation scattering, floating-origin coordinate sync.
- `cascade_landmarks.gd` — Builders for crash site, bridges, relay towers, safe houses, fire lookouts, industrial hubs, quarantine gates, tunnel portals, camps, abandoned vehicles, and Station HF-01.

## Audio Buses (`default_bus-layout.tres`)
`Master` (limiter) ← `Ambience` (LPF), `Weather` (LPF), `Footsteps` (reverb), `WorldSFX` (reverb), `UI`, `Radio`, `Music`, `Threats`, `Dialogue`.

## Music Score Auto-Discovery (`assets/audio/music/` & `user://music/`)
Tracks are auto-loaded and crossfaded by filename prefix:
- `calm_*` — Exterior exploration
- `shelter_*` — Green Islands / warm woodstoves
- `tension_*` — Night / Relay Tier 2–3 / high hidden strain
- `blight_*` — Dry infected biomes
- `finale_*` — Station HF-01 climax exchange
- `ending_*` — Blackout and end-of-run debrief

## Floating-Origin & World Border Rules
- Any dynamic world entity storing absolute `world_pos` and updating `node.position = floating_origin.world_to_local(world_pos)` every frame (like `ThreatsSystem`) must **not** be appended to `CascadeWorldBuilder._tracked_nodes`, to avoid double-shifting on recenter events.
- Outer perimeter (`27.8–32.0 km` radius) is sealed naturally by `+280 m` Cascade rim mountains plus a soft clamp at `HALF_WORLD - 450 m` (`31,550 m`).
- Out of the 10 `QUARANTINE_GATE` structures around the rim, **only 1 northern `mountain_pass` gate** is marked `is_mountain_exit = true` (serving as the secret escape ending trigger, with 3 debrief variants for `0`, `1–2`, or `3` relays energized). The other 9 gates remain internal forest checkpoints.

## Exporting Notes
- Install matching Godot export templates for your installed engine version (`godot --version` — currently **4.8.stable** on this machine; `~/.local/share/godot/export_templates/4.7.2.stable` contains older 4.7.2 templates).
- Export presets can be configured in `export_presets.cfg` for **Linux/X11 (`x86_64`)** and **Windows Desktop (`x86_64`)**.
- Release builds automatically omit `DevPlaytestHarness` (`OS.is_debug_build()`).
