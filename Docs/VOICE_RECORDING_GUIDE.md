# Voice Recording Guide — Dead Reckoning (Project Blackwood)

Drop your finished recordings into:

```text
assets/audio/radio/voices/
```

The game loads **`.wav`**, **`.ogg`**, or **`.mp3`** automatically (priority order: `.ogg` → `.wav` → `.mp3`), routes them through the **`Radio`** audio bus with gentle VHF band-limiting, and matches the existing on-screen captions automatically.
*(Broken/staticing anomaly tapes — `tape_tier0_coldstorage.wav`, `tape_tier1_ducts.wav`, `tape_tier3_hatch.wav`, and `tape_breaker_arc.wav` — are already synthesized in `assets/audio/radio/tapes/` and play automatically.)*

> **Recording tip:** Record **dry and clean** (mono, `44.1 kHz` or `48 kHz`, quiet room, no heavy reverb or music bed, ~0.2s padding before/after). The engine adds the radio static, clicks, occlusion, and tension beds in real time.

---

## 1. Essential / Automated Corridor Transmissions

### `wx_alert_01` (`~6.5 s`)
- **Speaker:** Automated WX · `148.40 MHz`
- **Voice Description:** Flat, neutral, slightly metallic 1998 NOAA/weather-synthesizer cadence. Calm, unhurried, steady volume with crisp consonants and short pauses between sentences.
- **Line:** *"Cascade Corridor alert: heavy rain front moving over Highway 9. Seek indoor stove heat below plus two degrees Celsius."*

### `quarantine_advisory_01` (`~6.2 s`)
- **Speaker:** Quarantine Net · `148.20 MHz`
- **Voice Description:** Older official male or female civil-defense announcer; dry, procedural, deliberately reassuring in a way that feels hollow. Zero panic.
- **Line:** *"Alder-Vane Advisory: Corridor 04 sealed since October 12. Boil all runoff. Avoid pale timber gullies after dark."*

### `hf01_beacon_01` (`~6.0 s`)
- **Speaker:** Site 04 Beacon · `148.45 MHz`
- **Voice Description:** Cold automated security transponder voice — clipped, clipped pauses, firm stress on **"NOT"**.
- **Line:** *"Sub-Level HF-01 standby. Unauthorized helicopter approaches will NOT be cleared to land."*

---

## 2. Anomaly & Named-Cast Transmissions (`148.42 MHz`)

### `tier0_hale_medic` (`~5.5 s`) — *Thomas Hale ("Subject 01")*
- **Voice Description:** Quiet, hollow, slightly disoriented man in his late 30s (maintenance tech). Almost eerily calm and breathless, as if repeating a memorized phrase without understanding why.
- **Line:** *"Please send a medic. It's cold."*

### `tier1_sato_warning` (`~6.4 s`) — *Dr. Naomi Sato*
- **Voice Description:** Sharp, exhausted woman in her 40s (chief mycologist). Urgent hushed whisper-to-tense projection — glancing over her shoulder, speeding up right before the cut-off on **"breaker—"**.
- **Line:** *"Do NOT open HF-01 from outside. Route all three relays and burn the east breaker—"*

### `tier2_brandt_confession` (`~6.8 s`) — *Capt. Victor Brandt*
- **Voice Description:** Gravelly, worn-out security veteran in his late 40s. Tight jaw, bitter and resigned, talking low into a clipped chest mic right before a steel door slams behind him.
- **Line:** *"Aim high on the pale ones. Antibiotics fail. Kessler left us down here to rot—"*

### `tier2_subject01_vance` (`~6.6 s`) — *Subject 01*
- **Voice Description:** Flat, unsettlingly polite monotone — zero warmth, tiny unnatural half-second pause before **"Corporal Vance?"**, calm invitation like reading off a clipboard.
- **Line:** *"...Vance? Corporal Vance? Gate is open. Come down to Level Four..."*

### `tier3_purge_armed` (`~6.5 s`) — *Station HF-01 Automated Grid*
- **Voice Description:** Sterile industrial PA / telemetry voice, brisk and authoritative, slight downward inflection on the final two options.
- **Line:** *"480-volt purge grid ARMED. Access Shaft HF-01 live. Choose: Telemetry Uplink, or Thermal Purge."*

---

## 3. Station HF-01 Finale — Standard Ending (`Containment Breached`)

### `finale_std_01` (`~5.4 s`) — *Alder-Vane Net*
- **Voice Description:** Crisp, detached corporate/military ops dispatcher sitting in a warm dry room miles away. Slight professional satisfaction.
- **Line:** *"Telemetry received. Director Kessler confirms Sub-Level 04 hatch status: unsealed."*

### `finale_std_02` (`~5.8 s`) — *Alder-Vane Net*
- **Voice Description:** Same dispatcher — icy politeness delivering a death sentence like routine paperwork. Pause lightly before **"Thank you, Corporal."**
- **Line:** *"Abort rescue approach. Wildfire sterilization drop shifted to 06:00 hours. Thank you, Corporal."*

### `finale_std_03` (`~5.5 s`) — *Subject 01*
- **Voice Description:** Same hollow voice as `tier0_hale_medic`, now much closer and quieter — almost right beside the mic.
- **Line:** *"...Gate is open now. Please send a medic. It's cold."*

---

## 4. Station HF-01 Finale — Carrier-Lock Ending (`Subject 08`)

### `finale_lock_01` (`~5.6 s`) — *Bio-Screen Automated Net*
- **Voice Description:** Cold automated medical triage voice — steady, clinical, firm cadence on **"POSITIVE"**.
- **Line:** *"Alert — HAMMER-1 telemetry flags Vance, D. — POSITIVE. Elevated BW-9 neural spore load detected."*

### `finale_lock_02` (`~5.8 s`) — *Alder-Vane Net*
- **Voice Description:** Same ops dispatcher as `finale_std_01`, clipped and ruthless — no apology.
- **Line:** *"Evacuation LOCKED. Specimen reclassified: Subject 08. Maintain perimeter lights."*

### `finale_lock_03` (`~5.0 s`) — *Subject 01*
- **Voice Description:** Soft, calm, faintly echoing whisper right in front of you — zero anger, almost welcoming.
- **Line:** *"...Welcome down to Level Four."*

---

## Quick Checklist
| Filename (in `assets/audio/radio/voices/`) | Character | Est. Length |
|---|---|---|
| `wx_alert_01` | Automated WX | 6.5 s |
| `quarantine_advisory_01` | Quarantine Net | 6.2 s |
| `hf01_beacon_01` | Site 04 Beacon | 6.0 s |
| `tier0_hale_medic` | Thomas Hale | 5.5 s |
| `tier1_sato_warning` | Dr. Naomi Sato | 6.4 s |
| `tier2_brandt_confession` | Capt. Victor Brandt | 6.8 s |
| `tier2_subject01_vance` | Subject 01 | 6.6 s |
| `tier3_purge_armed` | HF-01 Grid | 6.5 s |
| `finale_std_01` | Alder-Vane Net | 5.4 s |
| `finale_std_02` | Alder-Vane Net | 5.8 s |
| `finale_std_03` | Subject 01 | 5.5 s |
| `finale_lock_01` | Bio-Screen Net | 5.6 s |
| `finale_lock_02` | Alder-Vane Net | 5.8 s |
| `finale_lock_03` | Subject 01 | 5.0 s |

Once dropped in, re-open Godot (or run `--headless --import`) so `.import` files are generated and playtest!
