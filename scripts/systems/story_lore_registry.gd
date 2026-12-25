class_name StoryLoreRegistry
extends RefCounted

## Environmental Storytelling Registry.
## Anchors 20 authored documents (Km 0 + Act I / II / III radial rings) and 6 sparse
## body vignettes along the unified 1962-1998 timeline for Recon Squad HAMMER-1.
## Cpl. D. Vance's observations record direct physical evidence only.

const ACT_I_MAX_M: float = 7000.0
const ACT_II_MAX_M: float = 15000.0

const DOCUMENTS: Dictionary = {
	# KM 0: MILITARY CONVOY CRASH SCENE
	"doc_unit4_workorder": {
		"act": 1,
		"title": "OPORD #98-412 · HAMMER-1 VERIFICATION",
		"author": "Sector Command Yakima",
		"date": "SAT, OCT 24, 1998 · 16:05",
		"medium": "RAIN-SOAKED TACTICAL CLIPBOARD",
		"category": "log",
		"pin_label": "OPORD #98-412",
		"reveals_hf": false,
		"unit4_obs": "Pulled from Chen's spilled map case beside our overturned truck. Command recycled an unsigned 1996 clearance slip and stamped today's date over the bottom line. They didn't know District 4 had already evacuated — or they knew, and sent us anyway.",
		"body": "[b]CASCADE SECTOR 04 · RECON & ROLL-CALL VERIFICATION[/b]\nUNIT: HAMMER-1 (Sgt. C. Miller, Cpl. E. Reyes, Cpl. D. Vance, Spc. T. Chen)\nROUTE: Highway 9 Exclusion Corridor — Mileposts 0 to 12\nMISSION: Verify automated check-in replies logged nightly on 148.42 MHz from District 4 Relay Grid. Inspect Station HF-01 status if repeaters show live carrier.\n\n[i][Stamped footer, blurred rain ink:][/i]\nROE: Defensive fire authorized. Preserve 7.62mm stock. Two-click handset discipline mandatory.\n\n[color=#5c4b3b][AUTH: BLANK  ·  PRIOR ELEMENT DISPATCHED: HAMMER-0 (NO RETURN LOG)][/color]"
	},

	# ACT I (< 7 KM): THE LIE, OUTWARD BARRICADES & PURPOSEFUL SHUTDOWN
	"doc_hollis_evac": {
		"act": 1,
		"title": "USFS DIRECTIVE 98-104 · DISTRICT 4 PULLOUT",
		"author": "Chief Ranger Arthur Hollis",
		"date": "SUN, OCT 18, 1998 · 16:20",
		"medium": "LAMINATED STATION CLIPBOARD",
		"category": "log",
		"pin_label": "EVAC ORDER [OCT 18]",
		"reveals_hf": false,
		"unit4_obs": "The whole valley was ordered welded shut six days before Yakima typed our roll-call order. Whoever kept signing off nightly checks for District 4 wasn't Chief Hollis.",
		"body": "[b]U.S. FOREST SERVICE · CASCADE DISTRICT 4[/b]\nTO: All Gate Watch, Lookout & Timber Personnel\n\nEffective 18:00 PDT gates 01–10 seal for sulfur-fault lockdown. Drain all relay diesel drums and pull spark plugs before clearing Highway 9 — repeaters must NOT stay powered overnight. Rack 7.62mm rifles dry.\n\n[i][Neat red grease-pencil margin:][/i]\nRoll-call rule: District 4 & Yakima ALWAYS double-key (*click-click*) before voice. Never acknowledge a single dull click on 148.42 MHz. Leave no names on open bands."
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
		"unit4_obs": "Gouges in the wet asphalt under the Jersey barrier run OUT toward Highway 9 — not in from the highway. Something inside tested the seal after the convoy left.",
		"body": "22:30 (Mon) — Welded final perimeter chain per Hollis order once Convoy #2 cleared northbound.\n00:15 — Heard gravel shift *inside* the fog wall, slow and rhythmic, like a winch chain paying out.\n00:40 — Stepped out with shotgun. Floodlight caught four-ton concrete blocks slid four feet sideways across wet tarmac toward the outer road.\n\nHeading uphill on foot before morning. My belt radio clicked once at 00:42 and read back my own shift number in Hollis's voice."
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
		"unit4_obs": "They didn't run out of fuel — Briggs deliberately drained every relay skidder to keep the towers dark. Still left dry plugs and 5L cans wrapped tight behind the landing.",
		"body": "Shutdown tally ahead of storm lockdown:\n- Drained all ridge repeaters down to dry tanks on Hollis's direct word: 'Do not leave a watt on the horns.'\n- Bagged spare ignition plugs in oiled canvas.\n- Sulfur rot ate through south culvert timbers in under two days.\n\nIf you're crazy enough to need juice out here, look behind the north timber sled. Just think twice before lighting a horn."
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
		"unit4_obs": "Core crates sit open against the culvert. Foil rations inside weren't touched, though sixteen glass sample vials stand upright in exact descending height order across the gravel.",
		"body": "[b]CASCADE BASIN SOIL & MYCORRHIZAL LOG[/b]\nBorehole depth 18m above Sulfur Ravine fissure.\n\nConclusion #1: Ochre tendril blight follows hydrothermal fault brine and retreats fast from dry woodsmoke, stove ash, and road flares.\nConclusion #2: Pale Bonewood stands predate this autumn's quakes — core scars start in 1984 and peak sharply in 1988–89.\n\n[i][Cramped pencil postscript:][/i]\nSomething pried the steel crate latches without bending them. Ignored every ration pack. Lined sixteen vials upright by height on the road gravel."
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
		"unit4_obs": "Unfired .30-06 brass sits neatly in a dry tin beside a cracked pocket compass bezel. Its glass shattered right across north.",
		"body": "Tracked a six-point bull off the west ridge until the firs turned chalk-white.\n\nWind died flat. No jays, no squirrels, no creek echo — just dead bone-white trunks. Two fresh elk tracks stopped cold in soft mud, spun 180, and tore straight uphill past my blind without making a sound.\n\nEven my backup compass swung south while the red sun sat right on my left cheek."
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
		"unit4_obs": "Woodstove draws cleanly here and the needles outside are still deep sap-green. Real birds moving overhead — first normal woods I've heard since Km 0.",
		"body": "Flagged every untouched Green Island cabin on District quads.\n\nCold mountain spring water pushes sulfur blight back; dry chimney smoke clears spore dust out of wool in twenty minutes. Rest inside when the wind turns dead calm, boil meltwater, and patch worn boots before pushing into any chalk stands."
	},

	# ACT II (7-15 KM): PERSONAL MIMICRY, HAMMER-0 & SPLICED SQUAD AUDIO
	"doc_hollis_flagging": {
		"act": 2,
		"title": "RANGER SHIFT LEDGER · PAGE 14 [TORN BOTTOM]",
		"author": "Chief Ranger Arthur Hollis",
		"date": "MON, OCT 19, 1998 · 21:05",
		"medium": "SPIRAL NOTEBOOK (INK + PENCIL SHIFT)",
		"category": "warning",
		"pin_label": "MOVED TRAIL TAPE",
		"reveals_hf": false,
		"unit4_obs": "Bottom third ripped clean along the perforation. Two forestry boots sit neatly side by side on the porch step, toes lined up flush toward the hemlock edge.",
		"body": "20:10 — Nobody left east of Milepost 4 today, yet every orange flagging strip along Switchback C was untied and re-hung leading straight toward the dry sinkhole rim.\n\n20:45 — Garza shined his mag-lite up and froze. The ribbons are knotted eight feet off the ground. Above elk reach.\n\n[i][Shaky graphite replaces fountain ink:][/i]\n21:05 — Heard someone whistling my own morning muster tune across the creek. Three slow notes. Nobody out there carries a torch.\n\n[color=#a8382e][LOWER HALF OF PAGE TORN AWAY][/color]"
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
		"unit4_obs": "The BNC coax collar inside this cabinet wasn't sheared or melted — someone unscrewed it by hand and coiled the shield wire in a tight spiral beneath the operator stool.",
		"body": "[b]CASCADE TELECOM · RELAY INSPECTION[/b]\nSITE STATUS: Generator cold. Tank drained dry. Spark plugs pulled and sealed.\n\nFAULT NOTE: District 4 FCC grid uses 50 kHz steps (148.20..151.85). Yet with breaker open and battery rack dropped, my scope reads a sharp off-grid carrier at [b]148.42 MHz[/b]. Originating *inside* the valley bowl.\n\n[i][Margin note, grease pencil:][/i]\nIt learned Hollis's double-click gap wrong. Always waits a beat too long — and whoever answered me just read back a line Sgt. Miller won't even say until Saturday."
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
		"unit4_obs": "Pocket thermometer reads +2.5C. Soil underneath is normal damp moss — zero sulfur crust, zero claw marks, zero scavengers.",
		"body": "Two blacktail deer and one timber wolf lying 90m west of Green Island #4.\n\nNo fungal hyphae in lungs. No gunshots, no bite wounds, no broken ribs. Worst part: after ~30 hours at +3C, not a single raven, coyote, or beetle has come near fresh meat.\n\nWhatever walks these ridgelines doesn't eat. It clears the noise out of the woods so it can listen."
	},
	"doc_helo_decoy": {
		"act": 2,
		"title": "FLIGHT MANIFEST & STROBE LOG · HELO 6B",
		"author": "Pilot R. Novak / Air Support",
		"date": "MON, OCT 19, 1998 · 19:52",
		"medium": "WEATHERPROOF KNEEBOARD SHEET",
		"category": "warning",
		"pin_label": "FALSE STROBE CAMP",
		"reveals_hf": false,
		"unit4_obs": "The battery driving this red decoy strobe carries no USFS stamp — it's wired off a sheared truck alternator harness identical to HAMMER-1's.",
		"body": "[b]AIR SUPPORT LOG — HELO 6B (BELL 206)[/b]\n19:15 — Inbound from Yakima under 400ft ceiling to pull District 4 off Outpost Helipad.\n19:38 — Visual on red strobe 2.4km off-bearing inside clearcut basin. Keyed 148.42 twice; received one dull click.\n19:46 — Dropping through fog toward strobe.\n\n[i][Handwritten beneath smeared rotor oil:][/i]\nNot Hollis's LZ. Wires lead straight down into old drainage sump. Waiting for voice confirmation — they just gave me my own tail number before I called it—"
	},
	"doc_evac_tent": {
		"act": 2,
		"title": "HAMMER-0 / EVACUEE TALLY [HALF BURNED]",
		"author": "Trail Crew Lead J. Mercer",
		"date": "MON, OCT 19, 1998 · 22:15",
		"medium": "CHARRED NOTEBOOK BEHIND FIRE PIT",
		"category": "body",
		"pin_label": "CUT GUY-LINES",
		"reveals_hf": false,
		"unit4_obs": "Leeward guy-lines on both tents weren't snapped by storm gusts — clean angled knife cuts six inches above every stake. Half the camp left their boots neatly unzipped inside.",
		"body": "Eight hikers and two advance recon troopers (HAMMER-0) sheltered at Camp Basin by 18:00.\n\n21:40 — Voice out past the flare ring called 'Reyes — Chen — roll-call check' flat and calm. I checked the roster twice. Nobody named Reyes or Chen was on my sheet.\n22:00 — Both troopers walked out into the mist without coats after one single click on their handheld. Holding fire with two flares left."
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
		"unit4_obs": "Every page past November 15 is blank. Ash inside the cast-iron stove stayed dry and cold — chimney flue never let rain in.",
		"body": "01:30 — Barometer dropped below 29.10. Wind stopped dead. Faint turbine hum rising out of the north quarry even though logging closed in August.\n03:00 — Counted four figures standing motionless past the lower clearing gate, narrow and tall as young cedars. No lights.\n04:10 — They tapped the steel guy-wires in slow threes. Leaving my boots inside the hatch to step down and run whoever's out there off before frost.\n\n[i][District Search Chief addendum, Nov 17, 1989:][/i]\nStove still warm. Wool cap folded on rail. Boots lined beside south hatch facing outward. Six inches of untouched snow around all four piers — zero outgoing prints."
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
		"unit4_obs": "Folded directly inside Becker's 1989 ledger. Below the ladder, a wool cap sits neatly centered between two unlaced leather boots.",
		"body": "00:30 — New moon. Rain cut clean off; wind dropped flat off the ridge.\n01:05 — Guy-wires rang three slow taps, paused, rang three slow taps again.\n01:40 — Banked the stove after 148.42 clicked once by itself and played back my wife's Tuesday phone greeting without breath between words. Stepping down to check the anchor pin."
	},
	"doc_tunnel_survey": {
		"act": 2,
		"title": "SUBSURFACE BORE LOG · 1968 ARCHIVE REPRINT",
		"author": "USGS Hydro-Seismic Team",
		"date": "FRI, AUG 09, 1968",
		"medium": "PLASTIC SLEEVE IN CULVERT BOX",
		"category": "log",
		"pin_label": "TELLURIC BOREHOLE",
		"reveals_hf": false,
		"unit4_obs": "My compass needle swings 32 degrees east the instant I crouch near the culvert steel grate.",
		"body": "[b]CASCADE FAULT INSTRUMENTATION — BOREHOLE GROUP B (GEO-68-14)[/b]\nMagnetic deflection peaks +/-38 deg within 200m of sulfur conduits — NOT iron ore. Matches deep-basalt telluric conductivity.\n\n[i][Typed INTERNAL addendum:][/i]\nNight crew pulled from Rail Bore #3 after logging rhythmic low-frequency resonance ascending vent pipes 30 minutes before dense fog formation. Project rolled into Station HF-01 (1962 basin)."
	},

	# ACT III (> 15 KM & HF-01): THE THIRD CLICK & CLOSED-LOOP PARABOLA
	"doc_kowalski_tape_b": {
		"act": 3,
		"title": "CASSETTE SIDE-B J-CARD · SPLICED CADENCE",
		"author": "Lineman Dale Kowalski",
		"date": "TUE, OCT 20, 1998 · 18:20",
		"medium": "SCRAWLED MAXELL J-CARD",
		"category": "triangulation",
		"pin_label": "SPLICED TAPE 148.42",
		"reveals_hf": false,
		"unit4_obs": "Magnetic spool unwound flat across the table and cut cleanly every three inches — no blade anywhere in the shack. The last four seconds on side B match Sgt. Miller's 17:40 cab check-in word for word.",
		"body": "[b]TAPE LOG — OCT 19/20 MONITOR (148.42 MHz)[/b]\nRewound Yakima trunk backup from Mon 19:15 before north crest iced shut.\n\nIt doesn't speak. It splices syllables from old calls and tests what makes a squad drive deeper into the bowl — a dead guard's muster, a decoy strobe, an unconfirmed evac window.\n\n[i][Red grease underline:][/i]\nNotice how every call only had one click before? Tonight it almost nailed the second click. If it learns the double-click, Yakima won't ever tell us apart from the valley again."
	},
	"doc_kowalski_parabolic": {
		"act": 3,
		"title": "LINEMAN TRIANGULATION SCRATCHPAD",
		"author": "Lineman Dale Kowalski",
		"date": "TUE, OCT 20, 1998 · 14:40",
		"medium": "GRAPH PAPER TEAR-SHEET",
		"category": "triangulation",
		"pin_label": "CLOSED-LOOP HORNS",
		"reveals_hf": true,
		"unit4_obs": "All three valley relay azimuths intersect dead center inside the northern concrete bowl — not out over the Cascade crest toward Yakima Air Guard.",
		"body": "Check horn azimuths before pulling north feeder:\n- Ridge Lattice -> 014 deg\n- Cliff Dish -> 322 deg\n- Bunkered Repeater -> 248 deg\n\nThose three towers aren't pointed at Yakima. They're aimed straight back down into the 1962 basin (Station HF-01) — a closed-loop parabolic amplifier fed by basalt strain.\n\nIf someone lights all three horns, they aren't calling rescue. They're turning the bowl on."
	},
	"doc_hf_decomm": {
		"act": 3,
		"title": "USFS ARCHIVE MEMO 96-HF-04 · DECOMMISSIONED",
		"author": "District 4 Facilities Div.",
		"date": "FRI, MAY 10, 1996",
		"medium": "STAMPED MIMEOGRAPH IN RUSTED CABINET",
		"category": "triangulation",
		"pin_label": "HF-01 PURGE BREAKER",
		"reveals_hf": true,
		"unit4_obs": "Stamped across the margin: DECOMMISSIONED 05/96. Beneath Hollis's handwritten note sits a circled diagram of the canopy power box — pulling the main overload breaker with all three relays live burns out the parabolic feed permanently.",
		"body": "[b]NOTICE OF FACILITY RETIREMENT — STATION HF-01[/b]\nEffective May 1996, the deep-basin HF cache is [b]PERMANENTLY CONDEMNED[/b]. Air-rescue crystal removed; hatch bolted shut.\n\nDO NOT ROUTE EVACUATION ELEMENTS TO THIS SITE.\n\n[i][Hollis's hand, Tue Oct 20, 1998:][/i]\nSomeone unscrewed the 1962 hatch bolts by hand and laid them largest to smallest on wet concrete. Padlock still snapped shut. If you brought all three horns up to call for help — DON'T key the transceiver. Pull the main canopy [b]PURGE BREAKER[/b] on the northeast post and burn the carrier flat."
	},
	"doc_hollis_final": {
		"act": 3,
		"title": "FOLDED POCKET NOTE · INTERRUPTED",
		"author": "Chief Ranger Arthur Hollis",
		"date": "WED, OCT 21, 1998 · 02:14",
		"medium": "SOAKED FIELD CARD (SMEARED GRAPHITE)",
		"category": "triangulation",
		"pin_label": "DO NOT KEY HF-01",
		"reveals_hf": true,
		"unit4_obs": "Tucked inside an empty brass flare sleeve beside three unfired 7.62 rounds standing upright on their rims. Hollis knew Yakima wouldn't believe him — so he cut every line he could before vanishing.",
		"body": "Helo 6B never cleared the ridge. HAMMER-0 never drove back out past Gate 01.\n\n148.42 answered my last call with my own Tuesday morning cough — down to the wet pause before 'copy.' It's learning.\n\nTo whatever soldier Yakima sends next: leave the transceiver dead. Use the [b]PURGE BREAKER[/b] on the east canopy post if all three relays are hot, or walk back out the mountain pass before it gets the third click right—\n\n[color=#a8382e][ENTRY INTERRUPTED — PENCIL LEAD SNAPPED ACROSS PAPER][/color]"
	},
	"doc_hf_plate_1962": {
		"act": 3,
		"title": "STATION HF-01 · 1962 BASIN SPEC PLATE",
		"author": "USGS Geodetic / Telluric Div.",
		"date": "AUG 1962 (RETIRED MAY 10, 1996)",
		"medium": "WEATHERED ALUMINUM SPEC SHEET",
		"category": "triangulation",
		"pin_label": "HF-01 TELLURIC BOWL",
		"reveals_hf": true,
		"unit4_obs": "Riveted beside the transceiver desk. Outside the hatch, six hex bolts lie largest to smallest on wet concrete. East post holds the steel overload breaker box Hollis circled.",
		"body": "[b]U.S. GEOLOGICAL SURVEY · STATION HF-01 (1962)[/b]\nPURPOSE: Recessed parabolic concrete resonator coupling deep-basalt acoustic drift with three ridge horns (014 / 322 / 248 deg).\n\n[i][Stamped red over black print:][/i]\nRESCUE CRYSTAL REMOVED 05/10/96 · NO HELICOPTER PAD · NO LIVE YAKIMA UPLINK.\n\n[i][Scratched beneath the hatch bolts in graphite:][/i]\nTRANSCEIVER = CALL IT OUT.  BREAKER = BURN IT SHUT."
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
