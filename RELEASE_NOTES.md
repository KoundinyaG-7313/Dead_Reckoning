# Release Notes — `post-v1.1.0-fixes`

## Story & Narrative Overhaul — Project Blackwood
- Replaced the legacy Forestry Unit-4 lore across the opening logbook, all 20 field documents (`FILE 01`–`FILE 20`), 6 body vignettes, radio broadcasts, title screen, pause menu, and endings with **Project Blackwood** (Alder-Vane Labs, Strain BW-9, Subject 01, Dr. Naomi Sato, Capt. Victor Brandt, Director M. Kessler).
- Added a physical **Thermal Purge Breaker** choice on the east canopy post of **Station HF-01** (`hf_purge`) alongside the west telemetry transceiver.
- Implemented **4 distinct endings** with live ending camera beats: `BLACKWOOD STERILIZED`, `CONTAINMENT BREACHED`, `SUBJECT 08`, and `QUARANTINE FUGITIVE` (plus unified `SIGNAL LOST — HAMMER-1 KIA`).
- Updated `Docs/STORY_BIBLE.md`, `Docs/PLAYER_GUIDE.md`, `README.md`, and added weathered **Quarantine Zone 04** / **Sub-Level 04** world decals.

## Gameplay & Mechanics
- Added **starter cracked pocket compass** (`±18°` wandering drift, fractured glass, brass rim, worse when sprinting or in anomalies) that upgrades permanently to the **Lensatic Field Compass**.
- Added **tactical sprint stamina** with fatigue-energy cap, exhaustion lockout, heavy breathing voice cue, and bottom-center hairline exertion bar.
- Added **weapon feel upgrades**: damped recoil spring-back, reload progress bar, amber/red low-ammo tinting, dynamic 4-tick crosshair, control hint, and radial dust/ember impact puffs.
- Added **flare deterrence** so lit magnesium road flares actively push back BW-9 Blight Tendrils and repel charging bears/wolves (`FILE 05`/`06`/`12` rule wired into live gameplay).
- Added **gunshot noise pressure** so firing weapons raises nearby threat attention and strain.
- Added compact **bottom-left injury status badge** (`BLEEDING`, `SPRAINED`, `HYPOTHERMIA`, `CHILLED`, `ILL`) hidden when healthy.
- Added subtle FP strafe camera roll and enforced injury sprint lock.

## Visual, Alignment & Stability Fixes
- Replaced cylinder watch-cap with an outward-wound sculpted ribbed knit wool beanie.
- Synced `"flashlight"` item icon, descriptions, and shoulder-strap stowed lantern to `vintage_flashlight.gltf`.
- Fixed duplicate 3rd/4th hands while sprinting in first-person by hiding both TP arms and duffel when holding items or sprinting.
- Re-tuned 3rd-person held item orientations and offsets (`off_3p`, `rot_3p`) against live Vulkan close-ups.
- Made cold-open headlight creature placement seed- and slope-immune relative to the truck's road frame.
- Added double-sided weathered `ROAD CLOSED / DETOUR · SECTOR 04` decals on barricade signs.
- Grounded road barricade barriers/signs/crates level onto local terrain height; scaled boulder embed depth and slope alignment.
- Tightened overcast PNW slate-teal fog and contrast grading.
- Added missing collisions for landmark props (`checkpoint_barrier`, `overhead_crane`, `portable_searchlight`, `power_box_01`, `rollershutter_door`, `rollershutter_window_01`, `television_02`, `metal_toolbox`, `boombox`, `bench_vice_01`), fallen forest logs, highway guardrails, and `SnappedCrashPole`.
- Draped the Km 0 snapped power line naturally onto the wet shoulder asphalt instead of through `HAMMER-1`'s hood.
- Eliminated `look_at()` tracer errors and freed-lambda `create_timer` errors in `threats_system.gd`, `radio_music_system.gd`, and `mental_strain_system.gd`.
- Required live flashlight charge to banish observing Woodland Beings and trigger night-time light relief.
