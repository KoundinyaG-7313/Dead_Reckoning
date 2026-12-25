class_name StoryLoreRegistry
extends RefCounted

## Environmental Storytelling Registry — PROJECT BLACKWOOD (Alder-Vane Labs, 1998).
## 20 authored outbreak files (Km 0 + Act I / II / III radial rings) and 6 sparse
## body vignettes uncovering Strain BW-9 and Sub-Level Site 04 beneath Station HF-01.

const ACT_I_MAX_M: float = 7000.0
const ACT_II_MAX_M: float = 15000.0

const DOCUMENTS: Dictionary = {
	# KM 0: MILITARY CONVOY CRASH SCENE
	"doc_unit4_workorder": {
		"act": 1,
		"title": "FILE 01 · SEALED DISPATCH ORDER [CLASS-B]",
		"author": "Director M. Kessler (Alder-Vane / Liaison)",
		"date": "SAT, OCT 24, 1998 · 15:10",
		"medium": "TORN BIO-SEALED POUCH",
		"category": "log",
		"pin_label": "SEALED ORDER #04",
		"reveals_hf": false,
		"unit4_obs": "Hidden inside a false pocket sewn under Spc. Chen's dash clipboard. Our CO swore this was a storm-line inspection. Kessler sent us as expendable containment scouts without masks or decon suits.",
		"body": "[b]ALDER-VANE BIOSCIENCES · CLASS-B CONTAINMENT BRIEF[/b]\nTO: Transport Element HAMMER-1 (Unbriefed Escort)\nCOVER: Highway 9 Storm Outage / Forestry Relay Check\nTRUE DIRECTIVE: Confirm outer gate weld integrity. Report any mobile Stage-3 specimens beyond the creek line. Do NOT open Sub-Level HF-01 hatch.\n\n[i][Bottom margin, typed in bold red:][/i]\nNO RESCUE FLIGHTS AUTHORIZED UNTIL SITE 04 IS STERILIZED.\n[color=#a8382e][EYES ONLY — DESTROY PRIOR TO ENTRY][/color]"
	},

	# ACT I (< 7 KM): THE COVER-UP, SEALED GATES & FIRST SIGNS OF BW-9
	"doc_hollis_evac": {
		"act": 1,
		"title": "FILE 02 · SITE BLACKWOOD LOCKDOWN MEMO",
		"author": "Capt. Victor Brandt (Site Security)",
		"date": "MON, OCT 12, 1998 · 22:00",
		"medium": "STAMPED LAMINATED SHEET",
		"category": "log",
		"pin_label": "LOCKDOWN [OCT 12]",
		"reveals_hf": false,
		"unit4_obs": "Dated twelve days before our crash. Timber crews weren't evacuated for a storm — Brandt locked every civilian route to hide a lab breach.",
		"body": "[b]ALDER-VANE ANNEX · SECURITY DIRECTIVE 04-RED[/b]\nEffective 22:00 hrs, Highway 9 corridor enters total blackout.\n- Cut power to Ridge Relays 1, 2, and 3 to sever outside phone/VHF traffic.\n- Post 'SULFUR BLIGHT / DETOUR' boards at Mileposts 0–4.\n- Issue 7.62mm ball ammo to gate guards. Lethal force authorized on any staff showing pale joint elongation, hypothermia resistance, or vocal loop confusion.\n\n[i][Handwritten in black marker:][/i]\nNobody clears Gate 01 without Dr. Sato's clean blood panel. Nobody."
	},
	"doc_quarantine_gate": {
		"act": 1,
		"title": "FILE 03 · GATE 01 NIGHT SENTRY LOG",
		"author": "Guard R. Delgado",
		"date": "TUE, OCT 13, 1998 · 02:18",
		"medium": "BLOOD-SPOTTED GATE CLIPBOARD",
		"category": "warning",
		"pin_label": "GATE BREACHED INSIDE",
		"reveals_hf": false,
		"unit4_obs": "Chain weld snapped clean from the valley side. Deep curved scratch marks drag across four feet of concrete toward Highway 9.",
		"body": "23:40 — Brandt ordered us to weld the outer steel chain shut while Dr. Sato's interns were still screaming behind the inner floodgate.\n01:15 — Fog turned sour, like bleach and wet rot. Heard coughing from the trees — except it kept repeating the exact same cough every six seconds.\n02:04 — Spotlight caught one of the missing maintenance techs standing past the Jersey barrier. Arms hung past his knees. Face peeled white over the jaw.\n\nHe shoved a two-ton concrete block aside with one shoulder. Dropping my vest and running north."
	},
	"doc_worksite_sawmill": {
		"act": 1,
		"title": "FILE 04 · FUEL & INCENDIARY REQUISITION",
		"author": "Maintenance Chief O. Novak",
		"date": "WED, OCT 14, 1998 · 09:40",
		"medium": "OIL-STAINED MANIFEST",
		"category": "log",
		"pin_label": "PURGE FUEL CACHE",
		"reveals_hf": false,
		"unit4_obs": "Diesel jerrycans and dry spark plugs aren't logging supplies — they were staged here to feed the Sub-Level 04 emergency burn tanks.",
		"body": "Blackwood Annex fuel transfer (ordered by Dr. Sato):\n- Siphoned 120L #2 diesel from yarder rigs into 5L sealed cans.\n- Kept spare ignition plugs dry in oiled canvas.\n- Note to relief crew: The ochre roots spreading out of the drainage ditch die fast in flare heat and diesel flame. Do NOT step into bare mud pools without boots sealed.\n\nIf Brandt refuses to authorize the thermal purge, somebody has to fuel the ridge relays and trip the east breaker at HF-01."
	},
	"doc_lind_cores": {
		"act": 1,
		"title": "FILE 05 · PATHOLOGY BRIEF: STRAIN BW-9",
		"author": "Dr. Naomi Sato (Chief Mycologist)",
		"date": "FRI, OCT 09, 1998 · 14:20",
		"medium": "ALDER-VANE LAB BINDER",
		"category": "log",
		"pin_label": "STRAIN BW-9 BRIEF",
		"reveals_hf": false,
		"unit4_obs": "Three cracked culture vials lie in the mud beside a dried brown-ochre root crust. Whatever they grew inside Blackwood didn't stay in glass.",
		"body": "[b]ALDER-VANE PROJECT BLACKWOOD · SPECIMEN BW-9[/b]\nCLASS: Symbiotic Neuro-Mycelial Parasite (Cold-Weather Adaptation)\n\nOBSERVED EFFECTS (Trial 4):\n- Stage 1 (0–12h): Sudden chill, dark bruising around veins, mild auditory loops.\n- Stage 2 (12–36h): Loss of pain response; rapid calcified tissue growth; involuntary echoing of familiar names/phrases.\n- Stage 3 (36h+): Full neural takeover. Calcified bone elongation up to +40cm. Extreme sensitivity to direct halogen beams and magnesium flares.\n\n[i][Handwritten note pinned inside cover:][/i]\nKessler lied to the Army. BW-9 isn't a survival serum. It's rewriting the hosts."
	},
	"doc_hunter_note": {
		"act": 1,
		"title": "FILE 06 · POACHER'S NOTE [TORN SLEEVE]",
		"author": "Caleb Ward (Local Trapper)",
		"date": "THU, OCT 15, 1998 · 18:30",
		"medium": "MUD-STAINED POCKET NOTEBOOK",
		"category": "log",
		"pin_label": "INFECTED ELK HERD",
		"reveals_hf": false,
		"unit4_obs": "A handful of unfired rifle brass lies beside a broken snare line. White fungal crust flakes off the bark overhead.",
		"body": "Snared a sick bull down by the concrete culvert Monday. Never seen anything like it — ribcage split wide open with pale white roots twisting around the lungs, and the damn thing stood up and ran straight at my flashlight.\n\nI dumped three rounds in its chest and it barely flinched. Had to toss a road flare in the dirt to get clear. The timber company didn't close this valley for fire danger."
	},
	"doc_green_sanctuary": {
		"act": 1,
		"title": "FILE 07 · DR. SATO'S SAFE-CABIN PROTOCOL",
		"author": "Dr. Naomi Sato",
		"date": "WED, OCT 14, 1998 · 19:05",
		"medium": "TIN CANISTER BY WOODSTOVE",
		"category": "log",
		"pin_label": "CLEAN AIR REFUGE",
		"reveals_hf": false,
		"unit4_obs": "Woodsmoke still coats the chimney flue and the pines outside are deep normal green. My chest tightness eased the moment I stepped inside.",
		"body": "To any survivor still inside the quarantine fence:\n\nBW-9 spores go dormant in hot, dry woodsmoke and clean alpine runoff. Keep cabin stoves burning above +30C, boil creek water before drinking, and patch torn boots before crossing pale timber stands.\n\nStay out of the low sulfur gullies after dark. Don't follow voices calling your name from the trees."
	},

	# ACT II (7-15 KM): SUBJECT 01, TRIAGE HORROR & LAB COVER-UP
	"doc_hollis_flagging": {
		"act": 2,
		"title": "FILE 08 · LOOKOUT WATCHMAN'S BLOOD LEDGER",
		"author": "Orderly Marcus Bell",
		"date": "FRI, OCT 16, 1998 · 01:12",
		"medium": "SPIRAL NOTEBOOK (BLOODIED EDGE)",
		"category": "warning",
		"pin_label": "LOCKED LOOKOUT HATCH",
		"reveals_hf": false,
		"unit4_obs": "Dried crimson streaks smear the inner frame of the lookout hatch. Someone jammed an iron bolt into the latch from the inside — and bent the steel trying to hold it shut.",
		"body": "22:30 — Escaped the medical tent after Nurse Okafor locked herself in with two infected orderlies. Climbed this tower with one flare and half a canteen.\n23:50 — Heard boots hitting the steel ladder rungs below. Slow. Heavy. No flashlight.\n00:40 — Looked through the floor crack. It wore Hale's torn white lab coat, stretching past his ankles. He tapped twice on the plywood and whispered my badge number like he was reading off a clipboard.\n\n[color=#a8382e][FINAL LINE SMEARED IN DRIED BLOOD]:[/color] It's holding the door open now."
	},
	"doc_kowalski_carrier": {
		"act": 2,
		"title": "FILE 09 · BLACKWOOD COMMS INTERCEPT #19",
		"author": "Tech Sgt. H. Park (Signal Det.)",
		"date": "SAT, OCT 17, 1998 · 03:45",
		"medium": "DOT-MATRIX TRANSCRIPT SHEET",
		"category": "warning",
		"pin_label": "GHOST SIGNAL 148.42",
		"reveals_hf": false,
		"unit4_obs": "The relay shack rack was smashed open with a crowbar, yet someone carefully re-patched the red emergency cable straight to the 148.42 MHz transmitter.",
		"body": "[b]INTERCEPT — 148.42 MHz (UNASSIGNED BAND)[/b]\n03:12 [SITE 04]: \"...containment holding... send relief squad...\"\n03:14 [VOICE MATCH]: 99% spectral match to Maintenance Tech THOMAS HALE.\n\nNOTE: Medical log confirms Thomas Hale ('Subject 01') flatlined in Cold Storage B on Oct 12 at 18:10.\n\n[i][Handwritten note by Park:][/i]\nSomeone isn't faking Hale's voice. The transmitter stays live because BW-9 is nesting directly across the copper junction coil beneath HF-01."
	},
	"doc_lind_carcass": {
		"act": 2,
		"title": "FILE 10 · TRIAGE CARD #07 [NURSE OKAFOR]",
		"author": "Nurse Clara Okafor (Field Med)",
		"date": "THU, OCT 15, 1998 · 11:20",
		"medium": "WATERPROOF MEDICAL TAG",
		"category": "warning",
		"pin_label": "FAILED ANTIBIOTICS",
		"reveals_hf": false,
		"unit4_obs": "Used IV tubing and shattered amber penicillin vials litter the moss beside an empty body bag zipped open from the inside.",
		"body": "Patient: Guard D. Moss (Batch #04-A).\nTemp: 31.4°C (alive and speaking coherently).\n\nAntibiotics did zero. Wound closed cleanly in four hours — gray threadlike filaments stitched the flesh back together before my eyes. At 10:55 his eyes milked pale white and he stopped blinking entirely.\n\nDo NOT mistake infected guards for injured men. If they stare straight past your lantern without squinting, run."
	},
	"doc_helo_decoy": {
		"act": 2,
		"title": "FILE 11 · DOWNED EVAC FLIGHT LOG [CHOPPER 6]",
		"author": "Capt. R. Diaz (Air Evacuation)",
		"date": "SUN, OCT 18, 1998 · 20:05",
		"medium": "SCORCHED KNEEBOARD SHEET",
		"category": "warning",
		"pin_label": "DECOY FLARE TRAP",
		"reveals_hf": false,
		"unit4_obs": "The red flare wired to this fake landing marker was rigged to a car battery — dragging rescuers straight into the clearcut killing ground.",
		"body": "[b]EVAC FLIGHT 6 · BLACKWOOD RETRIEVAL[/b]\n19:30 — Directed to red flare perimeter by female voice claiming to be Dr. Sato.\n19:48 — Skids touched mud; cabin crew spotted six tall pale figures standing completely still just outside rotor wash.\n19:51 — Crew chief shouted abort — white strands were already climbing the rear tail boom.\n\n[i][Smeared in hydraulic oil:][/i]\nKessler didn't want us extracting anybody. We were bait."
	},
	"doc_evac_tent": {
		"act": 2,
		"title": "FILE 12 · CAMP QUARANTINE MASSACRE NOTES",
		"author": "Dr. Naomi Sato",
		"date": "FRI, OCT 16, 1998 · 21:40",
		"medium": "CHARRED FIELD NOTEBOOK",
		"category": "body",
		"pin_label": "QUARANTINE TENT",
		"reveals_hf": false,
		"unit4_obs": "Both tent zippers were sliced open outward with scalpel-clean precision. No blood trail leads away — just muddy barefoot prints ten inches too far apart.",
		"body": "We tried to quarantine the uninfected timber workers here while awaiting Army trucks.\n\nAt 21:00, Brandt ordered his men to confiscate our lanterns and bolt the perimeter gates from outside to 'preserve containment.' Twenty minutes later, three Stage-3 Vectors stepped out of the creek mist.\n\nThey walked right past the burning fire ring until I cracked a fresh road flare into the grass. Heat buys seconds — nothing else."
	},
	"doc_becker_1989": {
		"act": 2,
		"title": "FILE 13 · 1989 COLD-CASE INCIDENT [SEALED]",
		"author": "Alder-Vane Archive (Copy 2 of 2)",
		"date": "NOV 14, 1989",
		"medium": "YELLOWED CARBON DOSSIER",
		"category": "log",
		"pin_label": "PRIOR OUTBREAK (1989)",
		"reveals_hf": false,
		"unit4_obs": "Stamped CONFIDENTIAL — ALDER-VANE ARCHIVE. This isn't the first outbreak in Sector 04. They buried the 1989 deaths and kept drilling anyway.",
		"body": "[b]PRELIMINARY SITE 04 CONTAINMENT FAILURE — NOV 1989[/b]\nFour forestry surveyors entered Borehole C after heavy rain exposed dormant amber vein strata.\n\nSubject symptoms matched rapid neural-mycelial bonding. Local sheriff ruled deaths 'hypothermia / exposure.' Site flooded with concrete sealant and reopened privately in 1994 under Project Blackwood.\n\n[i][Executive stamp:][/i]\nEXCELLENT COLD-STORAGE VIABILITY. CONTINUE EXCAVATION."
	},
	"doc_nolan_1998": {
		"act": 2,
		"title": "FILE 14 · SECURITY CONFESSION [CAPT. BRANDT]",
		"author": "Capt. Victor Brandt",
		"date": "TUE, OCT 20, 1998 · 04:00",
		"medium": "FOLDED PAPER IN EMPTY MAG POUCH",
		"category": "warning",
		"pin_label": "BRANDT'S CONFESSION",
		"reveals_hf": false,
		"unit4_obs": "Left beside two spent 7.62mm shell casings and a bent brass whistle. Brandt finally realized his own men were expendable too.",
		"body": "Kessler cut our extraction channel Monday morning. Told Yakima the whole valley died in a chemical spill.\n\nIf a fresh Army squad drives past Km 0 — don't shoot blindly at silhouettes in the dark. Save flares for the roots and aim high on the pale ones. My own sergeant took four rounds center mass and kept walking until Park shattered his lantern across him.\n\nGoing down into Sub-Level 04 with the last demo charge. God forgive us."
	},
	"doc_tunnel_survey": {
		"act": 2,
		"title": "FILE 15 · SUB-LEVEL 04 DRAINAGE MAP",
		"author": "Alder-Vane Civil Eng.",
		"date": "AUG 1995",
		"medium": "WATERPROOF BLUEPRINT SCRAP",
		"category": "log",
		"pin_label": "TUNNEL BORE C",
		"reveals_hf": false,
		"unit4_obs": "Cold air carrying a sharp chemical bleach smell pours up through the steel drainage grate beneath my boots.",
		"body": "[b]SITE BLACKWOOD · DRAINAGE & VENTILATION SCHEMATIC[/b]\n- Sub-Level 01: Decontamination & Holding Cells\n- Sub-Level 02: Mycelial Culture Vats (BW-9)\n- Sub-Level 03: Cold Storage A/B (Subject 01 — T. Hale)\n- Sub-Level 04: Primary Geothermal Vent -> Exits beneath [b]Station HF-01 Surface Hatch[/b]\n\n[i][Red pencil arrow drawn through culvert:][/i]\nRupture began at Vent 04. Everything crawling up into the pines came out of that hatch."
	},

	# ACT III (> 15 KM & HF-01): GROUND ZERO, PURGE BREAKER & FINAL CHOICE
	"doc_kowalski_tape_b": {
		"act": 3,
		"title": "FILE 16 · VOICE TAPE #09 [SUBJECT 01]",
		"author": "Blackwood Lab Recorder",
		"date": "SUN, OCT 18, 1998 · 02:55",
		"medium": "CASSETTE LABEL (BLOOD PRINT)",
		"category": "triangulation",
		"pin_label": "SUBJECT 01 TAPE",
		"reveals_hf": false,
		"unit4_obs": "The spool is wet with clear resin. Pressing the label makes my thumb stick slightly — same cold sheen as the tendrils down in the ravine.",
		"body": "[b]AUDIO LOG — COLD STORAGE B (RECOVERED)[/b]\n[00:12] Metallic scraping from inside locked steel drawer #04.\n[00:44] Calm male voice (T. Hale, deceased Oct 12): 'Please send a medic. Gate is locked. It's cold.'\n[01:08] Sound of bone popping like wet cedar branches.\n[01:15] Same exact sentence repeated — pitched lower, synced with loud rhythmic breathing from the air ducts."
	},
	"doc_kowalski_parabolic": {
		"act": 3,
		"title": "FILE 17 · RELAY GRID & PURGE WIRING",
		"author": "Dr. Naomi Sato",
		"date": "WED, OCT 21, 1998 · 05:10",
		"medium": "GRAPH PAPER TEAR-SHEET",
		"category": "triangulation",
		"pin_label": "PURGE CIRCUIT MAP",
		"reveals_hf": true,
		"unit4_obs": "All three ridge towers tie straight into the high-voltage manifold buried under Station HF-01 — lighting all three powers either the outside transmitter OR the thermal incinerators.",
		"body": "Relay feed layout (014° / 322° / 248°):\nOnce all three perimeter generators run hot, Station HF-01 receives full 480V load.\n\nOPTION A — [b]KEY TRANSCEIVER[/b]: Opens direct signal out to Sector Command for evac pickup. Risks drawing whatever waits under the hatch out with you.\n\nOPTION B — [b]PULL EAST PURGE BREAKER[/b]: Shorts all 480V straight into the Sub-Level 04 diesel manifold, incinerating BW-9's root core and sealing Blackwood permanently. No evac call will survive the blast."
	},
	"doc_hf_decomm": {
		"act": 3,
		"title": "FILE 18 · KESSLER'S TERMINATION ORDER",
		"author": "Director M. Kessler",
		"date": "FRI, OCT 23, 1998 · 18:00",
		"medium": "FAX SHEET (THERMAL PAPER)",
		"category": "triangulation",
		"pin_label": "ERASE BLACKWOOD",
		"reveals_hf": true,
		"unit4_obs": "Sent the night before HAMMER-1 rolled out. Kessler wasn't saving us — he was waiting for a lone soldier to confirm whether the containment hatch stayed shut before napalming Highway 9.",
		"body": "[b]EYES ONLY — ALDER-VANE EXECUTIVE FAX[/b]\nEffective Oct 25, 06:00 hrs: Air Force conducts 'wildfire containment drop' across Highway 9 corridor.\n\nDo NOT recover Site 04 personnel. Do NOT acknowledge radio distress calls from HAMMER-1 survivors. Confirm surface hatch seal via telemetry ONLY.\n\n[i][Handwritten in thick red ink by Dr. Sato:][/i]\nDon't give Kessler his telemetry, soldier. Burn the breaker box on the east post and end this here."
	},
	"doc_hollis_final": {
		"act": 3,
		"title": "FILE 19 · DR. SATO'S FINAL RECORD",
		"author": "Dr. Naomi Sato",
		"date": "WED, OCT 21, 1998 · 22:30",
		"medium": "SEALED PLASTIC MEDICAL SLEEVE",
		"category": "triangulation",
		"pin_label": "SATO'S LAST NOTE",
		"reveals_hf": true,
		"unit4_obs": "Found beside an empty flare gun shell and a blood-stained keycard. She made it all the way to the north rim before BW-9 caught her.",
		"body": "Brandt never came back up from Sub-Level 04. His badge radio stopped transmitting an hour ago — now it just clicks softly in the fog below the vents.\n\nIf you survived the crash and reached this far: remember what BW-9 did to Hale, to Okafor, to your own squad. If your blood carries spore dust — don't take it out to Yakima.\n\nTransceiver calls the helicopter. East breaker burns the monster in its grave.\n[color=#a8382e][FINAL LINE UNREADABLE — WET WITH PALE RESIN][/color]"
	},
	"doc_hf_plate_1962": {
		"act": 3,
		"title": "FILE 20 · SITE BLACKWOOD HATCH MANIFEST",
		"author": "Alder-Vane Facility Ops",
		"date": "MAY 1994 (LOCKED OCT 12, 1998)",
		"medium": "RIVETED STEEL PLACARD",
		"category": "triangulation",
		"pin_label": "SUB-LEVEL 04 HATCH",
		"reveals_hf": true,
		"unit4_obs": "Steel studs around the surface hatch are sheared outward from beneath — bent upward by unbelievable force. Warm damp vapor curls up through the cracked gasket.",
		"body": "[b]SITE BLACKWOOD · ACCESS SHAFT HF-01 (SUB-LEVEL 04)[/b]\nPRIMARY FEED: 480V Three-Phase via Ridge Relays 01 / 02 / 03\nCONTAINMENT LOCK: SEALED 10/12/98 (FAILED — INTERIOR BREACH)\n\n[i][Stamped warning across red-painted plate:][/i]\nWEST DESK TRANSCEIVER = EXTERNAL TELEMETRY / EVAC UPLINK\nEAST CANOPY BREAKER = THERMAL MANIFOLD PURGE (IRREVERSIBLE)"
	},
}

## Sparingly composed CC0 Body & Scavenged Gear Vignettes (6 distinct roles)
const BODY_VIGNETTES: Array = [
	{
		"id": "body_ranger_desk",
		"pose": "seated_slump",
		"outfit": "ranger",
		"loot": "battery",
		"obs": "Blackwood security tech slumped across the radio rack, badge face cracked and stained pale yellow at the collar. Fresh battery tucked inside his vest pocket.",
		"tag": "Inspect Security Tech",
	},
	{
		"id": "body_lineman_fence",
		"pose": "collapsed_wall",
		"outfit": "lineman",
		"loot": "spark_plug",
		"obs": "Annex maintenance worker collapsed against the relay fence. Spare ignition plug wrapped in oily rag inside his coat; pale veins trace faintly along his wrists.",
		"tag": "Inspect Annex Worker",
	},
	{
		"id": "body_evac_treeline",
		"pose": "curled_ground",
		"outfit": "camper",
		"loot": "ration",
		"obs": "Quarantined timber worker curled beside a dead fire pit, hands clutched around a torn Alder-Vane wristband. Sealed ration pack untouched inside jacket.",
		"tag": "Inspect Quarantine Victim",
	},
	{
		"id": "body_wagon_driver",
		"pose": "collapsed_wall",
		"outfit": "ranger",
		"loot": "flare",
		"obs": "Perimeter gate guard slumped beside an open convoy wagon door. Body armor slashed diagonally through Kevlar; two magnesium flares still clipped to his belt.",
		"tag": "Inspect Fallen Guard",
	},
	{
		"id": "body_lookout_step",
		"pose": "seated_slump",
		"outfit": "camper",
		"loot": "bandage",
		"obs": "Orderly Marcus Bell slumped below the lookout ladder, bloodied medical satchel twisted across his chest. Hemostatic bandages still sealed inside.",
		"tag": "Inspect Orderly Bell",
	},
	{
		"id": "body_surveyor_culvert",
		"pose": "collapsed_wall",
		"outfit": "soils",
		"loot": "water_filter",
		"obs": "Alder-Vane bio-surveyor seated against the drainage culvert. Shattered penicillin vials beside her boot; spare water pump filter zipped dry inside her pack.",
		"tag": "Inspect Lab Surveyor",
	},
]


static func get_document(doc_id: String) -> Dictionary:
	return (DOCUMENTS.get(doc_id, {}) as Dictionary).duplicate(true)


static func get_act_for_distance(dist_m: float) -> int:
	if dist_m < ACT_I_MAX_M:
		return 1
	if dist_m < ACT_II_MAX_M:
		return 2
	return 3


static func get_document_for_site(site: Dictionary, crash_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var sid: int = int(site.get("id", -1))
	var kind: int = int(site.get("kind", -1))
	var sub: String = String(site.get("subtype", ""))
	var spos: Vector3 = site.get("pos", Vector3.ZERO)
	var dist_m: float = Vector2(spos.x - crash_pos.x, spos.z - crash_pos.z).length()
	var act: int = get_act_for_distance(dist_m)

	var doc_id: String = ""
	match kind:
		WorldBlueprint.StructureKind.CRASH_SITE:
			doc_id = "doc_unit4_workorder"
		WorldBlueprint.StructureKind.FINALE_CACHE:
			doc_id = "doc_hf_plate_1962"
		WorldBlueprint.StructureKind.RANGER_OUTPOST:
			if act == 1:
				var p1 := ["doc_hollis_evac", "doc_green_sanctuary"]
				doc_id = p1[sid % p1.size()]
			elif act == 2:
				var p2 := ["doc_hollis_flagging", "doc_hollis_evac", "doc_lind_carcass"]
				doc_id = p2[sid % p2.size()]
			else:
				var p3 := ["doc_hollis_final", "doc_hf_decomm", "doc_hollis_flagging"]
				doc_id = p3[sid % p3.size()]
		WorldBlueprint.StructureKind.RELAY_TOWER:
			if act == 1:
				doc_id = "doc_worksite_sawmill" if (sid % 2 == 0) else "doc_hollis_evac"
			elif act == 2:
				doc_id = "doc_kowalski_carrier" if (sid % 3 != 2) else "doc_tunnel_survey"
			else:
				var p3 := ["doc_kowalski_parabolic", "doc_kowalski_tape_b", "doc_hollis_final"]
				doc_id = p3[sid % p3.size()]
		WorldBlueprint.StructureKind.QUARANTINE_GATE:
			doc_id = "doc_quarantine_gate" if (act >= 2 or sid % 2 == 1) else "doc_hollis_evac"
		WorldBlueprint.StructureKind.INDUSTRIAL_HUB:
			if act == 3 and (sub == "hydro_pump" or sub == "substation"):
				doc_id = "doc_hf_decomm"
			elif sub == "quarry" or sub == "rail_yard":
				doc_id = "doc_tunnel_survey" if act >= 2 else "doc_lind_cores"
			elif sub == "hydro_pump" or sub == "substation":
				doc_id = "doc_kowalski_carrier" if act == 2 else "doc_worksite_sawmill"
			else:
				doc_id = "doc_worksite_sawmill"
		WorldBlueprint.StructureKind.FORESTRY_WORKSITE:
			doc_id = "doc_lind_cores" if (sid % 2 == 0) else "doc_worksite_sawmill"
		WorldBlueprint.StructureKind.TUNNEL_PORTAL:
			doc_id = "doc_tunnel_survey" if act >= 2 else "doc_lind_cores"
		WorldBlueprint.StructureKind.SAFE_HOUSE:
			if sub == "green_island_sanctuary":
				doc_id = "doc_green_sanctuary"
			elif sub == "fire_lookout":
				# Pair 1998 relief watchman Nolan's addendum cleanly with body_lookout_step (sid % 6 == 3)
				doc_id = "doc_nolan_1998" if (sid % 6 == 3 or (act >= 2 and sid % 2 == 1)) else "doc_becker_1989"
			elif sub == "stone_shelter":
				if act == 3:
					var p3 := ["doc_hf_decomm", "doc_kowalski_tape_b", "doc_hollis_final"]
					doc_id = p3[sid % p3.size()]
				elif act == 2:
					doc_id = "doc_hollis_flagging" if (sid % 2 == 0) else "doc_nolan_1998"
				else:
					doc_id = "doc_hunter_note"
			else:
				if sid % 3 == 1:
					doc_id = "doc_hunter_note"
				elif act == 3 and sid % 3 == 2:
					doc_id = "doc_kowalski_tape_b"
		WorldBlueprint.StructureKind.CAMPSITE_OR_DECOY:
			if sub == "decoy_beacon":
				doc_id = "doc_helo_decoy"
			elif sub == "evac_camp":
				doc_id = "doc_evac_tent"
			elif sub == "survey_tent":
				doc_id = "doc_lind_carcass" if act >= 2 else "doc_lind_cores"
			elif sid % 3 == 0:
				doc_id = "doc_hunter_note"
		WorldBlueprint.StructureKind.ABANDONED_VEHICLE:
			if sid % 3 == 0:
				doc_id = "doc_quarantine_gate"
		WorldBlueprint.StructureKind.ISOLATED_DISCOVERY:
			if act == 1:
				var p1 := ["doc_hunter_note", "doc_lind_cores"]
				doc_id = p1[sid % p1.size()]
			elif act == 2:
				var p2 := ["doc_lind_carcass", "doc_evac_tent", "doc_tunnel_survey", "doc_hunter_note"]
				doc_id = p2[sid % p2.size()]
			else:
				var p3 := ["doc_kowalski_tape_b", "doc_kowalski_parabolic", "doc_hf_decomm", "doc_hollis_final"]
				doc_id = p3[sid % p3.size()]

	if doc_id == "":
		return {}
	var doc := get_document(doc_id)
	if doc.is_empty():
		return {}
	doc["doc_id"] = doc_id
	doc["clue_key"] = "%s_%d" % [doc_id, sid]
	doc["world_act"] = act
	return doc


static func get_body_vignette_for_site(site: Dictionary) -> Dictionary:
	## Deterministic & sparse: bodies appear only at selected dramatic sites
	## (not every cabin or camp) so discoveries feel heavy and believable.
	var sid: int = int(site.get("id", -1))
	var kind: int = int(site.get("kind", -1))
	var sub: String = String(site.get("subtype", ""))

	var idx: int = -1
	match kind:
		WorldBlueprint.StructureKind.RANGER_OUTPOST:
			if sid % 3 == 1:
				idx = 0 # body_ranger_desk
		WorldBlueprint.StructureKind.RELAY_TOWER:
			if sid % 4 == 2:
				idx = 1 # body_lineman_fence
		WorldBlueprint.StructureKind.CAMPSITE_OR_DECOY:
			if sub == "evac_camp" and sid % 5 == 0:
				idx = 2 # body_evac_treeline
		WorldBlueprint.StructureKind.ABANDONED_VEHICLE:
			if sid % 4 == 1:
				idx = 3 # body_wagon_driver
		WorldBlueprint.StructureKind.SAFE_HOUSE:
			if sub == "fire_lookout" and sid % 6 == 3:
				idx = 4 # body_lookout_step (1998 relief watchman D. Nolan)
		WorldBlueprint.StructureKind.FORESTRY_WORKSITE:
			if sid % 7 == 4:
				idx = 5 # body_surveyor_culvert
		WorldBlueprint.StructureKind.TUNNEL_PORTAL:
			if sid % 4 == 2:
				idx = 5 # body_surveyor_culvert
		WorldBlueprint.StructureKind.ISOLATED_DISCOVERY:
			if sub == "fallen_patrol":
				idx = [3, 0, 1, 5][sid % 4]
			elif sid % 2 == 1:
				idx = 2 # body_evac_treeline

	if idx < 0 or idx >= BODY_VIGNETTES.size():
		return {}
	var v: Dictionary = (BODY_VIGNETTES[idx] as Dictionary).duplicate(true)
	if kind == WorldBlueprint.StructureKind.ISOLATED_DISCOVERY:
		# Open-ground discoveries have no wall behind the body; always use grounded curled pose
		v["pose"] = "curled_ground"
	v["pickup_id"] = "body_v_%s_%d" % [String(v["id"]), sid]
	return v
