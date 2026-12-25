class_name StoryLoreRegistry
extends RefCounted

## Environmental Storytelling Registry.
## Anchors 20 authored documents (Km 0 + Act I / II / III radial rings) and 6 sparse
## body vignettes onto the real 1968-1998 timeline locked in Docs/STORY_BIBLE.md.
## Unit-4's own logbook observations strictly record direct physical evidence only.

const ACT_I_MAX_M: float = 7000.0
const ACT_II_MAX_M: float = 15000.0

const DOCUMENTS: Dictionary = {
	# KM 0: MILITARY CONVOY CRASH SCENE
	"doc_unit4_workorder": {
		"act": 1,
		"title": "OPORD #98-412 · TASK FORCE HAMMER-1 RECON",
		"author": "Sector Command Yakima",
		"date": "SAT, OCT 24, 1998 · 19:30",
		"medium": "BLOOD-STAINED TACTICAL CLIPBOARD",
		"category": "log",
		"pin_label": "OPORD #98-412",
		"reveals_hf": false,
		"unit4_obs": "Recovered beside Spc. Chen's rig outside our overturned armored transport. Routing authorization is missing a command signature. Four-man squad sent blind into a blackout zone.",
		"body": "[b]CASCADE SECTOR 04 · CONTAINMENT RECON ORDER[/b]\nUNIT: Squad Hammer-1 (4x Personnel, Armored Transport)\nROUTE: Highway 9 Exclusion Corridor — Mileposts 0 to 12\nMISSION: Establish contact with District 4 Relay Station, confirm generator power status, report any biological anomaly.\n\n[i][Printed footer, faded ink:][/i]\nROE: Defensive fire authorized against hostile wildlife or unidentified threats. Preserve ammunition.\n\n[color=#5c4b3b][COMMAND SIGNATURE: BLANK  ·  EXTRACTION WINDOW: UNCONFIRMED][/color]"
	},

	# ACT I (< 7 KM): PULLOUT, OUTWARD BARRICADES & MINDLESS BLIGHT
	"doc_hollis_evac": {
		"act": 1,
		"title": "USFS DIRECTIVE 98-104 · DISTRICT 4 PULLOUT",
		"author": "Chief Ranger Arthur Hollis",
		"date": "SUN, OCT 18, 1998 · 16:20",
		"medium": "LAMINATED STATION CLIPBOARD",
		"category": "log",
		"pin_label": "EVAC ORDER [OCT 18]",
		"reveals_hf": false,
		"unit4_obs": "Outpost desk cleared in a hurry. Closure bulletin is dated six days before my Highway 9 work order was even typed.",
		"body": "[b]U.S. FOREST SERVICE · CASCADE DISTRICT 4[/b]\nTO: All Gate Watch, Trail & Timber Crew\n\nEffective 18:00 PDT gates 01–10 move to sulfur-blight lockdown; final inner sweep convoy exits Monday evening before padlocks and chains are welded shut. Proceed to Helipad Clearing or North Highway exit. Leave stove flues shut and rack 7.62mm rifles unloaded.\n\n[i][Handwritten red grease-pencil margin, neat block print:][/i]\nRadio SOP Reminder: Regional dispatch ALWAYS keys handset twice (*click-click*) before voice traffic. Do not copy single-click ghosts on 148.42 MHz."
	},
	"doc_quarantine_gate": {
		"act": 1,
		"title": "PERIMETER GATE WATCH LOG · SHIFT 3",
		"author": "Seasonal Guard T. Garza",
		"date": "TUE, OCT 20, 1998 · 00:45",
		"medium": "WET CLIPBOARD UNDER BARRIER",
		"category": "warning",
		"pin_label": "GATE DRAGGED OUTWARD",
		"reveals_hf": false,
		"unit4_obs": "Scrapes in wet asphalt under the concrete Jersey barrier run toward the outer highway, not into the valley. Detour horses at Km 0 were smashed the same way.",
		"body": "22:30 (Mon) — Welded final perimeter gate chain per Hollis order after Convoy #2 cleared northbound.\n00:15 — Heard gravel crunching *inside* the valley fog — sounded like a heavy forestry truck dragging chains toward our barricade.\n00:40 — Stepped out with shotgun; fog light only caught four-ton concrete blocks slid four feet sideways across wet tarmac toward Highway 9.\n\nLeaving key tag on gantry hook and heading uphill on foot. Radio keeps clicking once every forty seconds."
	},
	"doc_worksite_sawmill": {
		"act": 1,
		"title": "LOGGING FOREMAN INVENTORY · FUEL & PLUGS",
		"author": "Foreman W. Briggs",
		"date": "FRI, OCT 16, 1998 · 15:00",
		"medium": "GREASE-STAINED TIMBER TALLY",
		"category": "log",
		"pin_label": "TIMBER WORKSITE CACHE",
		"reveals_hf": false,
		"unit4_obs": "Spare generator plugs and diesel cans were hauled behind the yarder sled before the crew pulled out. Dry canvas wrap still tight.",
		"body": "Shutdown checklist ahead of dry storm front:\n- Skidder & yarder tanks siphoned into 5L jerrycans for Hollis's relay shutdown run.\n- Spark plugs bagged in dry oiled canvas.\n- Sulfur rot already ate through south culvert sill in 48 hours.\n\nIf you're reading this looking for generator juice, check timber crates north of the landing."
	},
	"doc_lind_cores": {
		"act": 1,
		"title": "SOIL ASSAY LOG 14-C · FAULT VENTING",
		"author": "Dr. Maren Lind (USFS Soils)",
		"date": "WED, OCT 14, 1998 · 11:30",
		"medium": "WATERTIGHT SURVEY BINDER",
		"category": "log",
		"pin_label": "FAULT BLIGHT ASSAY",
		"reveals_hf": false,
		"unit4_obs": "Core crates stand open against the culvert headwall. Vacuum foil rations inside the lid weren't touched, though sixteen glass sample vials are standing upright in descending height order on the gravel.",
		"body": "[b]CASCADE BASIN SOIL & MYCORRHIZAL LOG[/b]\nBorehole depth 18m above Sulfur Ravine fissure.\n\nConclusion #1: White/ochre fungal bloom travels strictly along hydrothermal fault brine. Dies rapidly above 35C dry stove ash or clean woodsmoke.\nConclusion #2: [i]Chalk Stands[/i] (Pale Bonewood) predate this month's tremors — core compression shows first ring scar in 1984, spiking sharply in 1988–89.\n\n[i][Pencil postscript, cramped:][/i]\nSomething tall pried the galvanized crate latches last night. Ate zero MREs. Left sixteen sample vials standing upright in height order on the gravel."
	},
	"doc_hunter_note": {
		"act": 1,
		"title": "BACKCOUNTRY HUNTER'S JOURNAL · SCRATCHED COVER",
		"author": "Anonymous Elk Hunter",
		"date": "SAT, OCT 17, 1998 · 17:10",
		"medium": "WAXED POCKET MEMO",
		"category": "log",
		"pin_label": "SILENT RIDGE STAND",
		"reveals_hf": false,
		"unit4_obs": "Brass .30-06 cartridges sit unfired inside the dry tin next to a compass bezel with a cracked glass face.",
		"body": "Followed a six-point bull down off the ridge until the green pines turned bone-white.\n\nNo bugling, no jays, no wind rattle — just dead timber white as chalk. Two elk tracks stopped mid-stride in clean mud, turned 180, and bolted back uphill past me at dusk.\n\nCompass pointed straight south when I knew sunset was on my left shoulder. Packing stove out at first light."
	},
	"doc_green_sanctuary": {
		"act": 1,
		"title": "FORESTRY REFUGE MARKER · CLEAN SPRING LOG",
		"author": "Chief Ranger Arthur Hollis",
		"date": "THU, OCT 15, 1998 · 12:10",
		"medium": "TIN CANISTER ON STOVE SHELF",
		"category": "log",
		"pin_label": "GREEN ISLAND REFUGE",
		"reveals_hf": false,
		"unit4_obs": "Woodstove flue draws clean here, and pine needles outside are still bright sap-green. Jays audible in the upper canopy.",
		"body": "Marked every healthy Green Island refuge on District quads.\n\nCold mountain spring keeps the rot fungus back; chimney smoke clears sulfur spores from wool in twenty minutes. Rest here if storms roll in, boil snowpack, and patch wet layers before crossing any chalk stands."
	},

	# ACT II (7-15 KM): IMPOSSIBLE RADIO, 1989/1998 MIRROR & FALSE STROBES
	"doc_hollis_flagging": {
		"act": 2,
		"title": "RANGER SHIFT LEDGER · PAGE 14 [TORN BOTTOM]",
		"author": "Chief Ranger Arthur Hollis",
		"date": "MON, OCT 19, 1998 · 21:05",
		"medium": "SPIRAL NOTEBOOK (INK + PENCIL SHIFT)",
		"category": "warning",
		"pin_label": "MOVED TRAIL TAPE",
		"reveals_hf": false,
		"unit4_obs": "Bottom third of page ripped clean along the perforation. Boots on the porch are lined up in neat pairs, toes facing out toward the hemlock stand.",
		"body": "20:10 — Trail crew swears nobody went east of Milepost 4 today, yet all twelve orange flagging ribbons on Switchback C were untied and re-hung leading straight toward the dry sinkhole rim.\n\n20:45 — Thought it was panicking campers until Garza checked the tape and pointed out the ribbons are tied eight feet up the trunks. Above elk reach.\n\n[i][Shaky graphite pencil replaces fountain ink:][/i]\n21:05 — Heard someone whistling my morning muster tune across the creek. Three times, exact pitch. Nobody out there holds a torch.\n\n[color=#a8382e][LOWER HALF OF PAGE TORN AWAY][/color]"
	},
	"doc_kowalski_carrier": {
		"act": 2,
		"title": "FCC / TELECOM TROUBLE TICKET #44-B",
		"author": "Lineman Dale Kowalski",
		"date": "TUE, OCT 20, 1998 · 03:18",
		"medium": "YELLOW CARBON MAINTENANCE FORM",
		"category": "warning",
		"pin_label": "UNPOWERED CARRIER",
		"reveals_hf": false,
		"unit4_obs": "Coax patch cable inside the relay housing wasn't burned or chewed — someone unscrewed the BNC collar by hand and coiled the lead neatly under the stool.",
		"body": "[b]CASCADE TELECOM · RELAY INSPECTION[/b]\nSITE STATUS: Generator cold. Diesel drained to 0L. Both spark plugs pulled and pocketed.\n\nFAULT NOTE: District 4 FCC grid steps in 50 kHz channels (148.20..151.85). Yet with breaker open and battery rack disconnected, scope reads clean carrier spiking off-grid at [b]148.42 MHz[/b] (+20 kHz above Ch. 5). Signal originates *inside* the valley bowl.\n\n[i][Margin note in grease pencil:][/i]\nUnplugged booth handset before locking up. Voices coming through the dead speaker don't breathe between sentences."
	},
	"doc_lind_carcass": {
		"act": 2,
		"title": "FIELD CARD 19 · NECROPSY OBSERVATION",
		"author": "Dr. Maren Lind (USFS Soils)",
		"date": "MON, OCT 19, 1998 · 09:45",
		"medium": "INDEX CARD CLIPPED TO TAPE",
		"category": "warning",
		"pin_label": "UNTOUCHED KILLS",
		"reveals_hf": false,
		"unit4_obs": "Thermometer in the canvas pouch reads +2.5C. Soil nearby shows normal damp forest moss — no yellow sulfur crust.",
		"body": "Two mature blacktail deer and one timber wolf found 90m west of Healthy Green Island #4.\n\nNo fungal hyphae in lungs. No gunshots, no broken necks, no bite wounds. Most troubling: not a single raven, coyote, or carrion beetle has touched any of the three carcasses after ~30 hours at +3C.\n\nDon't know what killed them, and I don't know what keeps scavengers off fresh meat, except it isn't the fault blight."
	},
	"doc_helo_decoy": {
		"act": 2,
		"title": "FLIGHT MANIFEST & STROBE BEARINGS · HELO 6B",
		"author": "Pilot R. Miller / Air Support",
		"date": "MON, OCT 19, 1998 · 19:52",
		"medium": "WEATHERPROOF KNEEBOARD SHEET",
		"category": "warning",
		"pin_label": "FALSE STROBE CAMP",
		"reveals_hf": false,
		"unit4_obs": "Battery pack wired to the red tent strobe shows zero forestry stamp — spliced from scavenged truck alternator wire.",
		"body": "[b]AIR SUPPORT LOG — HELO 6B (BELL 206)[/b]\n19:15 — Inbound from Yakima under low 400ft ceiling to extract District 4 from Outpost Helipad.\n19:38 — Visual on red emergency strobe 2.4km off-bearing inside clearcut basin. Keyed 148.42 twice; received single dull click.\n19:46 — Descending through mist toward strobe.\n\n[i][Handwritten beneath smeared rotor-oil thumbprint:][/i]\nStrobe isn't Hollis's LZ. Wires lead straight down into old logging sump. Rotor ice or—"
	},
	"doc_evac_tent": {
		"act": 2,
		"title": "CAMPER / EVACUEE TALLY SHEET [HALF BURNED]",
		"author": "Trail Crew Lead J. Mercer",
		"date": "MON, OCT 19, 1998 · 22:15",
		"medium": "CHARRED NOTEBOOK BEHIND FIRE PIT",
		"category": "body",
		"pin_label": "EVAC CAMP · CUT LINES",
		"reveals_hf": false,
		"unit4_obs": "Leeward guy-lines on both expedition tents weren't snapped by storm gusts — clean angled knife cuts six inches above the stakes.",
		"body": "Eight hikers/surveyors accounted for at Camp Basin by 18:00. Fog rolled up the creek too thick to follow road markers.\n\n21:40 — Someone out in the rain called 'District Four — follow the flare south' in a flat monotone voice. Never stepped into lantern light.\n22:00 — Half the crew unzipped the rear flap and walked after the voice without boots on. Trying to hold fire with two flares left."
	},
	"doc_becker_1989": {
		"act": 2,
		"title": "ARCHIVAL LOOKOUT LOG · NOV 1989 [YELLOWED]",
		"author": "Fire Watchman Earl Becker",
		"date": "TUE, NOV 14, 1989 · 04:10",
		"medium": "FADED CLOTHBOUND LEDGER",
		"category": "log",
		"pin_label": "1989 LOOKOUT FILE",
		"reveals_hf": false,
		"unit4_obs": "Pages from November 15 onward are blank. Stove ash inside the cast-iron firebox was packed cold and dry — no rainwater got down the chimney.",
		"body": "01:30 — Barometer plunged below 29.10. Wind dead calm. Could hear quarry echoes below though timber mill closed in August.\n03:00 — Counted four figures standing motionless past the lower clearing gate, tall as pine saplings. No flashlights.\n04:10 — They started tapping the steel lookout guy-wires in threes. Setting my boots by the south hatch to step out and tell whoever's playing tricks to pack off before frost.\n\n[i][Final notation added by District Search Chief, Fri, Nov 17, 1989:][/i]\nFound stove warm, wool cap on rail, Becker's boots beside hatch facing south. Six inches of fresh powder around tower piers — zero outgoing tracks."
	},
	"doc_nolan_1998": {
		"act": 2,
		"title": "RELIEF LOOKOUT ADDENDUM · NEW MOON NIGHT",
		"author": "Relief Watchman D. Nolan",
		"date": "WED, OCT 21, 1998 · 01:40",
		"medium": "PENCIL SHEET SLIPPED IN 1989 FILE",
		"category": "warning",
		"pin_label": "1998 LOOKOUT ECHO",
		"reveals_hf": false,
		"unit4_obs": "Tucked inside the laminated copy of Becker's 1989 entry. Below the ladder, a wool cap sits neatly folded beside two unlaced boots.",
		"body": "00:30 — No moon tonight. Rain stopped flat, wind went dead off the ridge.\n01:05 — Checked the lower clearing with binoculars after steel guy-wires vibrated three times in a row. Three slow taps, quiet, three slow taps.\n01:40 — Left stove banked and radio dark after 148.42 clicked once on its own. Stepping down to check the anchor pin before the frost locks it."
	},
	"doc_tunnel_survey": {
		"act": 2,
		"title": "SUBSURFACE BORE LOG · 1968 ARCHIVE REPRINT",
		"author": "USGS Hydro-Seismic Team",
		"date": "FRI, AUG 09, 1968",
		"medium": "PLASTIC SLEEVE IN CULVERT BOX",
		"category": "log",
		"pin_label": "GEOMAGNETIC BOREHOLE",
		"reveals_hf": false,
		"unit4_obs": "My lensatic compass needle swings 32 degrees east as soon as I crouch beside the culvert steel grate.",
		"body": "[b]CASCADE FAULT INSTRUMENTATION — BOREHOLE GROUP B (GEO-68-14)[/b]\nMagnetic compass deflection peaks +/-38 deg within 200m of sulfur conduits — NOT magnetite ore. Appears tied to deep basalt strain conductivity.\n\n[i][Typed addendum stamped INTERNAL:][/i]\nNight crew pulled from Rail Bore #3 after reporting rhythmic acoustic tones rising up vertical vent pipes 30 minutes prior to fog bank formation."
	},

	# ACT III (> 15 KM & HF-01): FULL RECONTEXTUALIZATION
	"doc_kowalski_tape_b": {
		"act": 3,
		"title": "CASSETTE SIDE-B J-CARD · SPLICED CADENCE",
		"author": "Lineman Dale Kowalski",
		"date": "TUE, OCT 20, 1998 · 18:20",
		"medium": "SCRAWLED MAXELL J-CARD",
		"category": "triangulation",
		"pin_label": "SPLICED TAPE 148.42",
		"reveals_hf": false,
		"unit4_obs": "Taped beside a dead dictation spool. Magnetic tape was spooled out flat on the table and cut clean every three inches with no scissors nearby.",
		"body": "[b]TAPE LOG — OCT 19/20 MONITOR (148.42 MHz)[/b]\nRewound Yakima trunk backup from Mon 19:15 before north crest iced out.\n\nSgt. Cal Halvorsen says 'North Switchback' with the same wet static pop at 19:12 Monday. At 18:05 tonight, 148.42 played that exact word glued onto Sunday's pullout line — zero inhale, zero handset release, zero double-click.\n\n[i][Red grease underline:][/i]\nWhatever is keying 148.42 only owns pieces of Monday's tape. It didn't know we shut down."
	},
	"doc_kowalski_parabolic": {
		"act": 3,
		"title": "LINEMAN TRIANGULATION SCRATCHPAD",
		"author": "Lineman Dale Kowalski",
		"date": "TUE, OCT 20, 1998 · 14:40",
		"medium": "GRAPH PAPER TEAR-SHEET",
		"category": "triangulation",
		"pin_label": "PARABOLIC BEARING",
		"reveals_hf": true,
		"unit4_obs": "Graph bearings trace three valley ridge repeaters intersecting inside the northern sulfur bowl instead of pointing out toward Highway 9.",
		"body": "Check azimuths before shutting down north feeder:\n- Ridge Lattice -> 014 deg\n- Cliff Dish -> 322 deg\n- Bunkered Repeater -> 248 deg\n\nAll three horns focus DEAD CENTER down into the old 1962 concrete basin (USGS Station HF-01), NOT over the Cascade crest toward Yakima Air Guard.\n\nPulling plugs on the way north. Hope Hollis already pulled the HF bunker fuse."
	},
	"doc_hf_decomm": {
		"act": 3,
		"title": "USFS ARCHIVE MEMO 96-HF-04 · DECOMMISSIONED",
		"author": "District 4 Facilities Div.",
		"date": "FRI, MAY 10, 1996",
		"medium": "STAMPED MIMEOGRAPH IN RUSTED CABINET",
		"category": "triangulation",
		"pin_label": "HF-01 CONDEMNED (1996)",
		"reveals_hf": true,
		"unit4_obs": "Heavy red ink stamp across the top margin: DECOMMISSIONED — OFF AIR GRID 05/96. Whoever gave me extraction orders on 148.42 sent me toward a condemned station.",
		"body": "[b]NOTICE OF FACILITY RETIREMENT — USGS STATION HF-01[/b]\nEffective May 1996, the Emergency HF Survey Cache in the North Anomaly Bowl is [b]PERMANENTLY DECOMMISSIONED[/b]. Coaxial antenna feeds cut; HF air-rescue crystal pulled; steel inspection hatch bolted and tacked shut.\n\nDO NOT ROUTE EMERGENCY EVACUATION CREWS TO THIS SITE.\n\n[i][Marginal note added Tue, Oct 20, 1998 — 20:10, Hollis's hand:][/i]\nHeavy 1962 hex bolts were unscrewed cleanly by hand and laid in descending size order on the concrete. Outer padlock is still snapped shut. Compressor dead."
	},
	"doc_hollis_final": {
		"act": 3,
		"title": "FOLDED POCKET NOTE · INTERRUPTED",
		"author": "Chief Ranger Arthur Hollis",
		"date": "WED, OCT 21, 1998 · 02:14",
		"medium": "SOAKED FIELD CARD (SMEARED GRAPHITE)",
		"category": "triangulation",
		"pin_label": "STOP 148.42 WARNING",
		"reveals_hf": true,
		"unit4_obs": "Tucked inside an empty brass flare sleeve. Handwriting trails off mid-letter; no scorch marks nearby, though three unfired 7.62 cartridges sit upright beside it.",
		"body": "Helo 6B never cleared the ridge. That strobe on the east slope wasn't Coast Guard.\n\n148.42 answered us at 02:00 — Sgt. Halvorsen's exact Monday evening wording, down to the static pop on 'switchback.' No double-click. Halvorsen dropped off net 30 hours ago.\n\nWhoever finds this desk: don't light Station HF-01 in the north bowl. Nobody at Yakima is left on this band — they need three relays throwing carrier into—\n\n[color=#a8382e][ENTRY INTERRUPTED — PENCIL LEAD SNAPPED ACROSS PAPER][/color]"
	},
	"doc_hf_plate_1962": {
		"act": 3,
		"title": "USGS STATION HF-01 · 1962 BASIN SPEC PLATE",
		"author": "USGS Geodetic / Telluric Div.",
		"date": "AUG 1962 (RETIRED MAY 10, 1996)",
		"medium": "WEATHERED ALUMINUM SPEC SHEET",
		"category": "triangulation",
		"pin_label": "HF-01 TELLURIC BOWL",
		"reveals_hf": true,
		"unit4_obs": "Bolted beside the dead transceiver console. Outside the steel inspection hatch, six heavy hex bolts lie in descending size order on damp concrete; the outer padlock remains latched shut.",
		"body": "[b]U.S. GEOLOGICAL SURVEY · STATION HF-01 (CONSTRUCTED 1962)[/b]\nPURPOSE: Recessed parabolic concrete basin measuring deep-basalt telluric drift beneath Cascade Ridge.\nGEOMETRY: Sightline-aligned beneath three high-ridge relay horns (014 / 322 / 248 deg).\n\n[i][Stamped red over black print:][/i]\nRESCUE CRYSTAL REMOVED 05/10/96 · NO HELICOPTER PAD · NO LIVE AIR-GROUND FEED.\n\n[i][Scratched beneath bolts in graphite:][/i]\nThree horns make it ring like a bell."
	},
}

## Sparingly composed CC0 Body & Scavenged Gear Vignettes (6 distinct roles)
const BODY_VIGNETTES: Array = [
	{
		"id": "body_ranger_desk",
		"pose": "seated_slump",
		"outfit": "ranger",
		"loot": "battery",
		"obs": "Found an unresponsive District 4 ranger slumped forward over his radio desk. Rigor already cold; coat buttons fastened unevenly, hand resting beside an unplugged coax plug.",
		"tag": "Inspect Fallen Ranger",
	},
	{
		"id": "body_lineman_fence",
		"pose": "collapsed_wall",
		"outfit": "lineman",
		"loot": "spark_plug",
		"obs": "Deceased telecom technician seated against the relay perimeter base. Dry spark plug wrapped in oiled rag inside his breast pocket; no external lacerations visible.",
		"tag": "Inspect Fallen Lineman",
	},
	{
		"id": "body_evac_treeline",
		"pose": "curled_ground",
		"outfit": "camper",
		"loot": "ration",
		"obs": "Frozen backcountry evacuee curled beside an extinguished fire ring, facing into the dark timber rather than back toward the road. Half-eaten ration sealed in pocket.",
		"tag": "Inspect Frozen Evacuee",
	},
	{
		"id": "body_wagon_driver",
		"pose": "collapsed_wall",
		"outfit": "ranger",
		"loot": "flare",
		"obs": "Deceased forestry driver slumped beside the open station wagon door. Map case unbuckled on the gravel; two unused road flares clipped to his belt.",
		"tag": "Inspect Fallen Driver",
	},
	{
		"id": "body_lookout_step",
		"pose": "seated_slump",
		"outfit": "camper",
		"loot": "bandage",
		"obs": "Remains of 1998 relief watchman D. Nolan slumped below the fire lookout ladder, wool cap folded neatly beside both unlaced boots — mirroring the 1989 Becker file.",
		"tag": "Inspect Watchman Remains",
	},
	{
		"id": "body_surveyor_culvert",
		"pose": "collapsed_wall",
		"outfit": "soils",
		"loot": "water_filter",
		"obs": "Deceased soils surveyor seated against the culvert headwall. Canvas sample bag open with no spilled rations; spare backcountry water filter taped neatly inside the pocket.",
		"tag": "Inspect Soils Surveyor",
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
			if sid % 3 == 1:
				idx = 2 # body_evac_treeline

	if idx < 0 or idx >= BODY_VIGNETTES.size():
		return {}
	var v: Dictionary = (BODY_VIGNETTES[idx] as Dictionary).duplicate(true)
	v["pickup_id"] = "body_v_%s_%d" % [String(v["id"]), sid]
	return v
