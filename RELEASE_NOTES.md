# Release Notes — `v2.0.0` (Project Blackwood)

**Release Date:** December 26, 2026  
**Previous Release:** `v1.1.0`

`v2.0.0` is a complete narrative, audio, visual, combat, and AI overhaul of **Dead Reckoning — The Detour: Cascade Exclusion Zone**, keeping the full `64 × 64 km` Pacific Northwest basin while making Highway 9 denser, more tactile, and fully voiced.

---

## Major Highlights

### 1. Project Blackwood Story Reboot & Four Physical Endings
- Replaced the legacy lore across the opening logbook, all 20 field files (`FILE 01`–`FILE 20`), 6 body vignettes, radio channels, title screen, pause menu, and endings with **Project Blackwood** (*Alder-Vane Biosciences*, **Strain BW-9**, **Subject 01**, **Dr. Naomi Sato**, **Capt. Victor Brandt**, **Director M. Kessler**).
- Added the physical **East Thermal Purge Breaker** at **Station HF-01** alongside the west telemetry transceiver.
- Four endings with live ending cameras and voiced climax sequences:
  1. **`BLACKWOOD STERILIZED`** (`hf01_basin_sealed`) — power all 3 relays and pull the 480V Thermal Purge Breaker.
  2. **`CONTAINMENT BREACHED`** (`hf01_bell_rang`) — transmit telemetry with low BW-9 exposure.
  3. **`SUBJECT 08`** (`hf01_carrier_lock`) — transmit telemetry with elevated exposure (`strain ≥ 60`, `blight_hits ≥ 2`, or `≥ 3` intercepted `148.42 MHz` transmissions).
  4. **`QUARANTINE FUGITIVE`** (`escaped_mountain_pass`) — force your way past the north Quarantine Gate.

### 2. Voiced Radio, Broken Tapes & Reactive Spatial Soundscapes
- **14 VHF-processed character voice transmissions** covering Automated WX (`148.40`), Quarantine Net (`148.20`), Site 04 Beacon (`148.45`), Dr. Sato, Capt. Brandt (steel door slam cutoff), Thomas Hale / Subject 01, HF-01 PA, Bio-Screen Net, and Alder-Vane Ops.
- **4 degraded/staticing tape loops** (`tape_tier0_coldstorage`, `tape_tier1_ducts`, `tape_tier3_hatch`, `tape_breaker_arc`).
- **Chest-resonant cardiac heartbeat loop** scaled dynamically (`64–134 BPM`) by dread, low health, and hypothermia.
- **Reactive 3D soundscapes:** wind-driven timber groans, tower guy-wire pings near relays/gates/`HF-01`, rising subterranean pressure drone inside blight basins and near `HF-01`, sheltered cabin drips, and **unnatural wildlife silence ducking** when a Woodland Being stalks within `36 m`.

### 3. Swept Physical Ballistics, Destructibles & PBR Impact Decals
- Upgraded firearms (`9mm Pistol`, `7.62mm Bolt-Action Rifle`) to swept physical ballistics with gravity drop, drag, glass piercing, shallow-angle steel/concrete ricochets, 7.62mm wood penetration, ejecting spinning 3D brass shell casings, and blood/BW-9 spore splatters.
- Replaced procedural dots with **`256×256` normal-mapped PBR decals** (steel shear bore, concrete spalling, splintered wood grain, damp mud craters, jagged glass cracks, billowing blast scorch, hand-drawn knife gouges, arterial blood, and mycelial spores).
- Added destructible cabin glass, mirrors, oil lamps, security lights, splintering wooden crates with modest loot drops, hissing-to-detonating propane tanks, parabolic throwing (`[T]` / `[Q]`), surface placement (`[Z]`), and knife slash/bark-blaze carving (`LMB` / `[X]`).
- Replaced bulky glass shatter blocks with razor-thin (`3 mm`) beveled triangular/diamond translucent shards.

### 4. Intelligent Enemies & Wildlife AI
- **Woodland Beings:** layer-1 line-of-sight raycasts, gunshot/explosion `investigate` tracking, peripheral `flank` orbiting, occluded cover `peek` leaning, orbiting flare avoidance, and tier/strain-scaled flashlight resistance.
- **Wildlife:** wolf pack role coordination (`alpha` frontal pressure vs `±1` flankers), critically wounded wolf retreat (`< 35%` HP), bear territorial bluff-warnings escalating to charges or stand-downs, `28 m` prey herd panic cascades, and steep-slope avoidance.

### 5. Denser `64 × 64 km` World, `HAMMER-1` Interior & Set Pieces
- Expanded blueprint to **`1,677` sites** while retaining the full `64 × 64 km` scale: `220` vehicles, `120` barricades, `440` wilderness discoveries, and `360` route-aligned guiding landmarks (`trail_cairn`, `milepost_sign`, `fallen_patrol`, `log_pile_marker`, `road_flare_remnant`).
- Hollowed out **`HAMMER-1`'s rear cargo bay** with properly hinged open barn doors, continuous 19° entry ramp, interior cool LED + emergency strobe lighting, readable olive-drab fallen crew (`Cpl. Reyes`, `Spc. Chen`), dropped 7.62mm rifle, and stowed supplies.
- Added **playable set pieces:** staggered relay tower floodlight surge + breaker camera jolt + escalation broadcast, Gate 01 breach warning slam, corridor discovery stingers, and rising sub-level hatch knocks at `HF-01`.
- Moved non-solid ground interactables (`pickup`, `body_inspect`, `field_note`, `carcass_inspect`) to collision layer 4 so movement and camera spring arms never snag on items or corpses.

### 6. Visual, Character & Stability Polish
- Pacific Northwest art pass: lifted AgX dusk shadow readability, volumetric GI inject (`0.62`), weathered galvanized zinc-steel highway guardrails with clamped slope pitch, brushed gunmetal `HAMMER-1` cargo bed, perimeter vegetation skirts and puddles around major structures, and denser undergrowth.
- Added weathered `1024×256` `SECTOR 04` milepost decals, `ROAD CLOSED`, `QUARANTINE ZONE 04`, and `SUB-LEVEL 04` placards.
- Fixed 3P duffel sprint lag & vertical flip via `Skeleton3D.skeleton_updated` gravity alignment and right-arm carry damping; refined duffel geometry with leather end caps, brass zipper, side pocket, and linen normal mapping.
- Relaxed `curled_ground` corpse arms via two-bone IK and tucked `lying_flat` arms clear of vehicle walls.
- Fixed duplicate FP arms during sprint, cold-open seed-immune creature placement, `look_at()` tracer errors, freed-lambda timer errors, and starter cracked pocket compass (`±18°` drift upgradeable to Lensatic).

---

## Verification
- **Headless Unit Tests (`tests/run_all_tests.sh`):** `14/14` suites passing (`0` failed).
- **Live Vulkan (`1280×720`) Verification:** HAMMER-1 bay walk-in, zero-lag hip-level duffel sprint, PBR decals & thin glass shards, propane blast acoustics, `14/14` voiced transmissions, `4/4` broken tapes, `heartbeat.wav`, stalker silence ducking, AI state machines, and relay surge set pieces.
