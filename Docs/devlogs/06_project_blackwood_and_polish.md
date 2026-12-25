# Devlog 06 — Project Blackwood Reboot, World Polish & Alignment Pass

## Scope
Following `v1.1.0` playtesting, this cycle focused on four goals:
1. **Narrative Cohesion:** Replaced the original forestry lore wholesale with **Project Blackwood** — a covert Alder-Vane Labs containment breach (Strain BW-9) tying Km 0's `HAMMER-1` rollover directly to all 20 field files, `148.42 MHz` radio loops, and four physical endings at **Station HF-01** / **Gate 01**.
2. **Playable Story Rules:** Wired the in-world documents directly into live mechanics — magnesium road flares push back Blight Tendrils and repel charging wildlife, gunshots elevate nearby stalking attention, dead flashlights fail to banish observing entities, and elevated exposure (`strain`, `blight_hits`, intercepted transmissions) flips the transceiver ending to **`SUBJECT 08`**.
3. **Physical Polish & Bug Elimination:** Fixed duplicate FP arms while sprinting, grounded road barricades/boulders on slopes, rerouted the Km 0 snapped cable off the truck hood, added missing prop/log/guardrail colliders, replaced remaining `create_timer` lambdas with frame queues/countdowns, guarded `look_at()` tracer orientation, and locked the cold-open creature cleanly to the truck road frame across seeds.
4. **Navigation & Combat Feel:** Added a starter cracked pocket compass (`±18°` drift, upgradeable to Lensatic), real-time sprint stamina capped by fatigue energy, damped firearm recoil recovery, reload bar, dynamic 4-tick crosshair, impact puffs, injury status badge, and weathered barricade/quarantine/HF-01 stencil decals.

## Verification
- Unit tests (`tests/run_all_tests.sh`): `14/14` passing.
- Live Vulkan `1280×720` visual audits across barricades, relays, `HAMMER-1` crash site, FP/TP held props, cold-open seed checks, compass, HUD, and endings.
- End-to-end playthrough check (`57/57` assertions passing, zero runtime errors).
