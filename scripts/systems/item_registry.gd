class_name ItemRegistry
extends RefCounted

## Phase 4A Unified Data-Driven Item & Clothing/Alpine Gear Catalog for Dead Reckoning.
## Single source of truth for item names, weights, stack/container rules,
## hand restrictions, 6-slot + peak accessory gear stats, examine text, and SFX tags.

enum Category {
	FOOD,
	WATER,
	MEDICAL,
	POWER_FUEL,
	TOOL,
	NAVIGATION,
	CONTAINER,
	CLOTHING,
	DOCUMENT,
}

const GEAR_SLOTS_ORDER: Array[String] = [
	"head",
	"outer",
	"mid",
	"pants",
	"gloves",
	"boots",
	"accessory",
]

const GEAR_SLOT_LABELS: Dictionary = {
	"head": "HEAD",
	"outer": "OUTER SHELL",
	"mid": "MID-LAYER",
	"pants": "PANTS",
	"gloves": "GLOVES",
	"boots": "BOOTS",
	"accessory": "PEAK GEAR",
}

static var _SPECS: Dictionary = {}
static var _GEAR_SPECS: Dictionary = {}


static func _make(
	p_id: String,
	p_name: String,
	p_cat: int,
	p_weight_kg: float,
	p_max_qty: float,
	p_container: String,
	p_hands: int,
	p_usable: bool,
	p_droppable: bool,
	p_examine: String,
	p_pickup_sfx: String = "pickup",
	p_use_sfx: String = "pickup",
	p_fail_sfx: String = "compass_click"
) -> Dictionary:
	return {
		"id": p_id,
		"name": p_name,
		"category": p_cat,
		"weight_kg": p_weight_kg,
		"max_qty": p_max_qty,
		"container": p_container,
		"hands": p_hands,
		"usable": p_usable,
		"droppable": p_droppable,
		"examine": p_examine,
		"pickup_sfx": p_pickup_sfx,
		"use_sfx": p_use_sfx,
		"fail_sfx": p_fail_sfx,
	}


static func _make_gear(
	p_id: String,
	p_name: String,
	p_slot: String,
	p_tier: String,
	p_weight_kg: float,
	p_warmth_c: float,
	p_windproof: float,
	p_waterproof: float,
	p_traction: float,
	p_max_climb_deg: float,
	p_wet_retain: float,
	p_tint: Color,
	p_roughness: float,
	p_examine: String
) -> Dictionary:
	var base: Dictionary = _make(
		p_id, p_name, Category.CLOTHING, p_weight_kg, 1.0, "coat", 1, true, false,
		p_examine, "pickup", "pickup", "compass_click"
	)
	_GEAR_SPECS[p_id] = {
		"id": p_id,
		"name": p_name,
		"slot": p_slot,
		"tier": p_tier,
		"weight_kg": p_weight_kg,
		"warmth_c": p_warmth_c,
		"windproof": p_windproof,
		"waterproof": p_waterproof,
		"slope_traction": p_traction,
		"max_climb_deg": p_max_climb_deg,
		"wet_warmth_retain": p_wet_retain,
		"tint": p_tint,
		"roughness": p_roughness,
	}
	return base


static func _ensure_init() -> void:
	if not _SPECS.is_empty():
		return
	var defs: Array[Dictionary] = [
		_make("canned_stew", "Hearty Camp Stew (Tin)", Category.FOOD, 0.68, 12.0, "rucksack", 1, true, true,
			"Heavy tin of venison-and-potato stew. Restores +38% hunger and +10% thirst (+10% warmth if heated).",
			"pickup", "pickup"),
		_make("trail_mix", "Pemmican & Trail Mix", Category.FOOD, 0.22, 18.0, "coat", 1, true, true,
			"Ultralight salted nuts, jerky, and dried berries. +22% hunger, +16% energy, -6% thirst.",
			"pickup", "pickup"),
		_make("alpine_meal", "Freeze-Dried Alpine Meal", Category.FOOD, 0.16, 12.0, "rucksack", 1, true, true,
			"Featherweight mountaineering pouch. Requires 0.35L clean water + stove heat: +58% hunger, +18% energy, +16% warmth.",
			"pickup", "pickup"),
		_make("purification_tabs", "Iodine Purification Tablets", Category.WATER, 0.04, 24.0, "coat", 1, true, true,
			"Military chlorine-dioxide tablets. Purifies up to 2.0L of untreated creek or snowmelt water instantly.",
			"pickup", "pickup"),
		_make("water_filter", "Backcountry Pump Water Filter", Category.WATER, 0.34, 1.0, "rucksack", 2, true, false,
			"Ceramic micro-filter pump (15L cartridge). Filters 1.0L of raw creek water per use without fuel.",
			"pickup", "pickup"),
		_make("bivvy_sack", "Emergency Thermal Bivvy Sack", Category.TOOL, 0.38, 1.0, "rucksack", 2, true, false,
			"Waterproof reflective emergency shelter. Pitch anywhere outdoors to rest 2-6h; colder than a cabin cot.",
			"pickup", "pickup"),
		_make("sleeping_bag", "4-Season -20C Alpine Sleeping Bag", Category.TOOL, 1.45, 1.0, "rucksack", 2, true, false,
			"Expedition goose-down sleeping bag. Enables warm outdoor recovery even in freezing Cascade snowstorms.",
			"pickup", "pickup"),
		_make("camp_stove", "Pocket Isobutane Camp Stove", Category.TOOL, 0.42, 1.0, "rucksack", 2, true, false,
			"Compact fold-out expedition burner. Boil raw water, melt snow, or cook Freeze-Dried Alpine Meals anywhere.",
			"pickup", "breaker_throw"),
		_make("stove_fuel", "Isobutane Fuel Canister", Category.POWER_FUEL, 0.22, 8.0, "rucksack", 1, false, true,
			"Pressurized alpine fuel canister (4 burns per can) for the Pocket Camp Stove.",
			"pickup", "pickup"),
		_make("ration", "Vacuum-Sealed Field Ration", Category.FOOD, 0.55, 16.0, "rucksack", 1, true, true,
			"High-calorie Forestry MRE pack. Restores 44% hunger and 8% energy.",
			"pickup", "pickup"),
		_make("canteen", "Potable Water Canteen", Category.WATER, 1.0, 5.0, "rucksack", 1, true, false,
			"5L collapsible field bladder. Drink clean water directly; boil creek water at any lit cabin stove.",
			"pickup", "pickup"),
		_make("bandage", "Hemostatic Field Bandage", Category.MEDICAL, 0.08, 12.0, "coat", 1, true, true,
			"Sterile pressure dressing. Immediately stops active bleeding and restores +12% HP.",
			"pickup", "pickup"),
		_make("splint", "SAM Malleable Ankle Splint", Category.MEDICAL, 0.16, 4.0, "rucksack", 2, true, true,
			"Aluminum-foam wilderness splint. Stabilizes a Sprained Ankle immediately and restores sprinting.",
			"pickup", "pickup"),
		_make("antibiotics", "Antibiotics & Charcoal Tabs", Category.MEDICAL, 0.06, 8.0, "coat", 1, true, true,
			"Broad-spectrum tablets + activated charcoal. Cures Waterborne Illness immediately.",
			"pickup", "pickup"),
		_make("electrolytes", "Electrolytes & Painkillers", Category.MEDICAL, 0.05, 10.0, "coat", 1, true, true,
			"Rehydration salts + ibuprofen. +28% thirst, +14% energy, masks sprain/pain slowdown for 2h.",
			"pickup", "pickup"),
		_make("hand_warmer", "Chemical Hand Warmers", Category.MEDICAL, 0.06, 10.0, "coat", 1, true, true,
			"Air-activated iron-powder heat packs. Instant +28% warmth and slows cold loss for 1.5h.",
			"pickup", "pickup"),
		_make("medkit", "Emergency Trauma Medkit", Category.MEDICAL, 0.65, 8.0, "rucksack", 2, true, true,
			"Field pressure bandages, antiseptic swabs, and splints. Restores 42% health.",
			"pickup", "pickup"),
		_make("flashlight", "Halogen Field Torch", Category.TOOL, 0.45, 1.0, "coat", 1, true, false,
			"Weather-sealed USFS halogen beam. Beam shifts amber and flickers below 20% charge.",
			"pickup", "flashlight_click"),
		_make("battery", "Heavy-Duty 6V Battery", Category.POWER_FUEL, 0.22, 10.0, "rucksack", 1, true, true,
			"Rubberized 6V D-cell pack for the halogen torch (~4.5 hours of continuous beam).",
			"pickup", "flashlight_click"),
		_make("flare", "Magnesium Road Flare", Category.POWER_FUEL, 0.30, 12.0, "duffel", 1, true, true,
			"30-minute red highway flare. Cuts through dense valley fog and marks trails at night.",
			"pickup", "breaker_throw"),
		_make("diesel", "Diesel Fuel (1L)", Category.POWER_FUEL, 0.85, 15.0, "rucksack", 2, false, true,
			"Siphoned #2 diesel fuel for Safe House and Relay Tower backup generators.",
			"pickup", "generator_start"),
		_make("spark_plug", "Spare Spark Plug", Category.TOOL, 0.25, 6.0, "duffel", 1, false, true,
			"Heavy-duty ignition plug required to restore seized backup generators.",
			"pickup", "breaker_throw"),
		_make("compass", "Lensatic Field Compass", Category.NAVIGATION, 0.18, 1.0, "coat", 1, true, false,
			"Liquid-damped military sighting compass. Needle drifts inside magnetic anomalies.",
			"compass_click", "compass_click"),
		_make("knife", "Carbon-Steel Utility Knife", Category.TOOL, 0.22, 1.0, "coat", 1, true, false,
			"Fixed-blade forestry knife. Press [X] near timber trunks to carve permanent trail blazes.",
			"pickup", "pickup"),
		_make("mechanic_tools", "Mechanic's Tool Roll", Category.TOOL, 1.15, 1.0, "duffel", 2, false, false,
			"Wrenches, wire strippers, and socket set for servicing valley generators and relays.",
			"pickup", "breaker_throw"),
		_make("repair_kit", "Field Sewing & Gore-Tex Patch Kit", Category.TOOL, 0.18, 8.0, "rucksack", 1, true, true,
			"Waxed thread, seam tape, and ripstop patches. Restores +35% condition to any worn garment.",
			"pickup", "pickup"),
		_make("radio", "HF/VHF Cassette Transceiver", Category.NAVIGATION, 0.65, 1.0, "coat", 1, true, false,
			"Portable Forestry band transceiver (146-152 MHz). Press [R] to sweep active relay beacons.",
			"radio_squelch", "radio_squelch"),
		_make("usgs_map", "Cascade Quadrangle USGS Map", Category.NAVIGATION, 0.12, 1.0, "coat", 2, true, false,
			"1998 64km topographic quad. Requires both hands - set down the Duffel Bag [H] before unfolding [M].",
			"paper_turn", "paper_turn"),
		_make("logbook", "Forestry Field Logbook", Category.DOCUMENT, 0.25, 1.0, "coat", 1, true, false,
			"Waterproof survey notebook recording timestamps, relay frequencies, and recovered clues.",
			"paper_turn", "paper_turn"),
		_make("rucksack", "Expedition Rucksack", Category.CONTAINER, 2.40, 1.0, "rucksack", 2, true, true,
			"65L frame pack holding rations, water, batteries, and diesel. Press [G] to drop or shoulder.",
			"pickup", "pickup"),
		_make("duffel", "Heavy Gear Duffel", Category.CONTAINER, 1.80, 1.0, "duffel", 1, true, true,
			"Off-hand canvas duffel carrying flares, spark plugs, and tools. Blocks two-handed map use while carried ([H]).",
			"pickup", "pickup"),
		_make("document", "Recovered Field Document", Category.DOCUMENT, 0.02, 99.0, "coat", 1, true, false,
			"Archival forestry memo, evacuation order, or relay maintenance sheet logged in [J] Files.",
			"paper_turn", "paper_turn"),

		# --- HEAD ---
		_make_gear("knit_beanie", "Wool Forestry Beanie", "head", "STANDARD", 0.12,
			2.0, 0.30, 0.15, 1.0, 46.0, 0.60, Color(0.24, 0.26, 0.22, 1.0), 0.88,
			"Heavy knit watch cap. Cuts light valley chill; soaks quickly in downpours."),
		_make_gear("thermal_balaclava", "Merino Thermal Balaclava", "head", "BACKCOUNTRY", 0.16,
			4.0, 0.65, 0.35, 1.0, 46.0, 0.72, Color(0.18, 0.20, 0.23, 1.0), 0.82,
			"Full-face merino wool hood. Blocks ridge gusts and retains warmth even when damp."),
		_make_gear("alpine_hood", "Gore-Tex Expedition Storm Hood", "head", "PEAK ALPINE", 0.22,
			5.5, 0.92, 0.95, 1.0, 46.0, 0.85, Color(0.72, 0.28, 0.14, 1.0), 0.42,
			"Seam-sealed high-altitude storm hood with wired brim. Built for whiteout Cascade ridges."),

		# --- OUTER SHELL (Cloth_jacket) ---
		_make_gear("coat", "Waxed Forestry Parka", "outer", "STANDARD", 1.40,
			6.0, 0.70, 0.72, 1.0, 46.0, 0.55, Color(0.24, 0.30, 0.24, 1.0), 0.54,
			"Standard-issue waxed canvas USFS parka. Balanced rain protection and forest durability."),
		_make_gear("storm_shell", "3-Layer Gore-Tex Storm Shell", "outer", "BACKCOUNTRY", 0.85,
			5.0, 0.95, 0.96, 1.0, 46.0, 0.80, Color(0.68, 0.30, 0.14, 1.0), 0.38,
			"Search-and-rescue hardshell. Virtually impervious to freezing Cascade rain and gale windchill."),
		_make_gear("alpine_down_parka", "800-Fill Expedition Down Parka", "outer", "PEAK ALPINE", 1.35,
			11.5, 0.88, 0.82, 1.0, 46.0, 0.48, Color(0.48, 0.14, 0.14, 1.0), 0.46,
			"Sub-zero baffled goose-down expedition parka. Unmatched warmth on alpine summits; keep dry."),

		# --- MID-LAYER (Cloth_shirt) ---
		_make_gear("flannel_shirt", "Heavy Forestry Flannel", "mid", "STANDARD", 0.45,
			2.5, 0.25, 0.10, 1.0, 46.0, 0.35, Color(0.40, 0.43, 0.46, 1.0), 0.85,
			"Brushed cotton-wool work shirt. Comfortable under a shell; loses loft if soaked."),
		_make_gear("grid_fleece", "Polartec Thermal Grid Fleece", "mid", "BACKCOUNTRY", 0.38,
			4.8, 0.45, 0.20, 1.0, 46.0, 0.70, Color(0.22, 0.32, 0.40, 1.0), 0.78,
			"Lofted technical mid-layer that traps warm air while venting moisture on steep climbs."),
		_make_gear("merino_base_pro", "Expedition Merino Thermal Layer", "mid", "PEAK ALPINE", 0.34,
			6.5, 0.55, 0.30, 1.0, 46.0, 0.82, Color(0.20, 0.22, 0.24, 1.0), 0.74,
			"Heavyweight 320gsm alpine merino. Retains over 80% of its insulating power even when wet."),

		# --- PANTS (Cloth_jeans) ---
		_make_gear("field_trousers", "Canvas Forestry Trousers", "pants", "STANDARD", 0.65,
			2.5, 0.40, 0.30, 1.0, 46.0, 0.40, Color(0.22, 0.28, 0.38, 1.0), 0.78,
			"Reinforced double-knee brush pants. Tough against timberline scrub, moderate weather seal."),
		_make_gear("softshell_pants", "Alpine Softshell Trekking Pants", "pants", "BACKCOUNTRY", 0.55,
			4.5, 0.75, 0.70, 1.04, 47.0, 0.70, Color(0.24, 0.25, 0.23, 1.0), 0.58,
			"DWR-treated stretch mountaineering pants. Sheds sleet and moves freely on steep switchbacks."),
		_make_gear("insulated_bibs", "Insulated Gore-Tex Alpine Bibs", "pants", "PEAK ALPINE", 1.05,
			7.5, 0.94, 0.95, 1.05, 48.0, 0.82, Color(0.16, 0.17, 0.19, 1.0), 0.40,
			"Full-coverage expedition snow bibs with reinforced crampon cuffs. Seals out deep snowpack."),

		# --- GLOVES ---
		_make_gear("work_gloves", "Leather Forestry Gloves", "gloves", "STANDARD", 0.18,
			1.5, 0.50, 0.40, 1.0, 46.0, 0.45, Color(0.36, 0.26, 0.16, 1.0), 0.62,
			"Supple cowhide utility gloves. Protects hands on timber and tools; mild cold protection."),
		_make_gear("insulated_mitts", "Primaloft Mountaineering Mitts", "gloves", "PEAK ALPINE", 0.28,
			4.5, 0.90, 0.92, 1.0, 46.0, 0.80, Color(0.15, 0.16, 0.18, 1.0), 0.44,
			"Waterproof expedition gauntlets built for sub-zero ridgelines and wet snow handling."),

		# --- BOOTS (Cloth_boots) ---
		_make_gear("hiking_boots", "Leather Forestry Boots", "boots", "STANDARD", 1.35,
			2.0, 0.65, 0.65, 1.05, 46.0, 0.60, Color(0.18, 0.14, 0.11, 1.0), 0.44,
			"Lug-soled USFS logging boots. Reliable ankle support across muddy forest roads."),
		_make_gear("alpine_boots", "Gore-Tex Mountaineering Boots", "boots", "PEAK ALPINE", 1.65,
			5.0, 0.92, 0.96, 1.24, 50.0, 0.85, Color(0.14, 0.16, 0.18, 1.0), 0.36,
			"Rigid insulated alpine boots with Vibram crampon welts. Boosts steep-slope traction and warmth."),

		# --- PEAK ACCESSORY (Footwear / Slope Attachment) ---
		_make_gear("snow_gaiters", "Waterproof Scree & Snow Gaiters", "accessory", "BACKCOUNTRY", 0.28,
			1.5, 0.70, 0.92, 1.08, 48.0, 0.80, Color(0.18, 0.20, 0.22, 1.0), 0.42,
			"Cordura leg gaiters sealing boots to trousers. Cuts lower-body wetness gain by 45% in rain/snow."),
		_make_gear("steel_crampons", "12-Point Steel Alpine Crampons", "accessory", "PEAK ALPINE", 0.88,
			0.0, 0.0, 0.0, 1.45, 55.0, 1.0, Color(0.62, 0.66, 0.70, 1.0), 0.25,
			"Chromoly steel mountaineering spikes. Lets you climb steep icy/rocky ridges up to 55 deg with firm grip."),

		# --- EXPANDED HEAD ---
		_make_gear("trucker_cap", "USFS Mesh Field Cap", "head", "STANDARD", 0.09,
			0.8, 0.18, 0.20, 1.0, 46.0, 0.45, Color(0.22, 0.34, 0.20, 1.0), 0.78,
			"Faded Cascade Ranger District cap. Keeps drizzle off your brow; minimal warmth."),
		_make_gear("trapper_hat", "Fur-Lined Ushanka Trapper Hat", "head", "BACKCOUNTRY", 0.24,
			4.6, 0.78, 0.55, 1.0, 46.0, 0.62, Color(0.32, 0.22, 0.16, 1.0), 0.86,
			"Shearling ear-flap winter cap built for sub-freezing Cascade nights."),
		_make_gear("waxed_bush_hat", "Oilskin Rain Bush Hat", "head", "BACKCOUNTRY", 0.18,
			2.4, 0.70, 0.92, 1.0, 46.0, 0.75, Color(0.26, 0.22, 0.16, 1.0), 0.44,
			"Wide-brimmed waxed cotton rain hat. Sheds steady valley downpours cleanly."),

		# --- EXPANDED OUTER SHELL ---
		_make_gear("denim_chore_coat", "Blanket-Lined Chore Jacket", "outer", "STANDARD", 1.30,
			5.2, 0.58, 0.38, 1.0, 46.0, 0.42, Color(0.28, 0.34, 0.42, 1.0), 0.76,
			"Heavy duck-canvas work jacket with wool blanket lining. Tough, but soaks in rain."),
		_make_gear("rain_poncho", "Heavy PVC Forestry Rain Slicker", "outer", "STANDARD", 0.72,
			2.8, 0.88, 0.98, 1.0, 46.0, 0.85, Color(0.76, 0.64, 0.14, 1.0), 0.26,
			"High-vis yellow rubberized slicker. Totally waterproof, though light on insulation."),
		_make_gear("m65_field_jacket", "Surplus M-65 Field Jacket", "outer", "BACKCOUNTRY", 1.50,
			7.4, 0.80, 0.68, 1.0, 46.0, 0.60, Color(0.25, 0.29, 0.21, 1.0), 0.64,
			"Quilted-liner military field coat with storm cuffs. Rugged all-weather valley gear."),
		_make_gear("oilskin_duster", "Heavy Cascade Oilskin Coat", "outer", "BACKCOUNTRY", 1.65,
			7.0, 0.90, 0.94, 1.0, 46.0, 0.72, Color(0.19, 0.16, 0.13, 1.0), 0.40,
			"Long waxed drover coat built for Pacific Northwest logging camps and gale rain."),
		_make_gear("belay_anorak", "High-Altitude Synthetic Belay Anorak", "outer", "PEAK ALPINE", 1.15,
			10.2, 0.94, 0.92, 1.0, 46.0, 0.88, Color(0.18, 0.38, 0.56, 1.0), 0.38,
			"Climashield summit pullover engineered to keep insulating even in freezing sleet."),

		# --- EXPANDED MID-LAYER ---
		_make_gear("thermal_henley", "Waffle-Knit Cotton Henley", "mid", "STANDARD", 0.36,
			2.0, 0.20, 0.08, 1.0, 46.0, 0.30, Color(0.56, 0.54, 0.48, 1.0), 0.88,
			"Classic long-sleeve thermal shirt. Comfortable dry base layer; chills fast when wet."),
		_make_gear("wool_mackinaw", "Cruiser Wool Mackinaw Vest", "mid", "BACKCOUNTRY", 0.62,
			5.4, 0.62, 0.45, 1.0, 46.0, 0.78, Color(0.46, 0.16, 0.14, 1.0), 0.82,
			"Dense 24oz Pacific Northwest virgin wool cruiser vest. Warm even in damp timber."),
		_make_gear("down_mid_vest", "Packable 650-Fill Down Vest", "mid", "BACKCOUNTRY", 0.32,
			5.8, 0.55, 0.35, 1.0, 46.0, 0.42, Color(0.22, 0.25, 0.28, 1.0), 0.48,
			"Ultralight core-warmer layer that packs tiny under any shell."),

		# --- EXPANDED PANTS ---
		_make_gear("carpenter_jeans", "Fleece-Lined Denim Jeans", "pants", "STANDARD", 0.78,
			3.4, 0.45, 0.22, 1.0, 46.0, 0.32, Color(0.20, 0.26, 0.36, 1.0), 0.80,
			"Warm fleece-backed work jeans. Cozy in dry cold, heavy when soaked."),
		_make_gear("bdu_cargo_pants", "Ripstop Surplus Cargo Pants", "pants", "BACKCOUNTRY", 0.68,
			3.8, 0.65, 0.52, 1.02, 46.5, 0.60, Color(0.27, 0.29, 0.22, 1.0), 0.68,
			"Reinforced ripstop field trousers that dry quickly after creek crossings."),
		_make_gear("rain_overpants", "Seam-Sealed Rain Overpants", "pants", "BACKCOUNTRY", 0.46,
			3.2, 0.90, 0.97, 1.0, 46.0, 0.84, Color(0.18, 0.20, 0.22, 1.0), 0.34,
			"Full-zip waterproof shell trousers. Stops soaking brush and sideways rain cold."),

		# --- EXPANDED GLOVES ---
		_make_gear("fingerless_wool", "Ragg Wool Fingerless Gloves", "gloves", "STANDARD", 0.12,
			1.2, 0.25, 0.15, 1.0, 46.0, 0.65, Color(0.42, 0.40, 0.36, 1.0), 0.88,
			"Knit camp gloves for fine compass and radio work in chilly weather."),
		_make_gear("neoprene_gloves", "Waterproof Neoprene Creek Gloves", "gloves", "BACKCOUNTRY", 0.20,
			2.6, 0.85, 0.98, 1.0, 46.0, 0.90, Color(0.14, 0.16, 0.18, 1.0), 0.36,
			"Sealed 3mm neoprene gloves built for freezing stream crossings and sleet."),
		_make_gear("goretex_gloves", "Gore-Tex Ski & Patrol Gloves", "gloves", "BACKCOUNTRY", 0.24,
			3.6, 0.86, 0.90, 1.0, 46.0, 0.78, Color(0.22, 0.24, 0.26, 1.0), 0.46,
			"Articulated mountain patrol gloves balancing warmth and tool dexterity."),

		# --- EXPANDED BOOTS ---
		_make_gear("muck_boots", "Vulcanized Rubber Mud Boots", "boots", "STANDARD", 1.55,
			2.8, 0.85, 0.99, 1.02, 46.0, 0.92, Color(0.16, 0.22, 0.16, 1.0), 0.32,
			"Knee-high waterproof rubber boots. Impervious to bog water and slush."),
		_make_gear("combat_boots", "Surplus Insulated Cold Boots", "boots", "BACKCOUNTRY", 1.50,
			3.8, 0.80, 0.82, 1.12, 48.0, 0.74, Color(0.15, 0.15, 0.14, 1.0), 0.48,
			"Thinsulate-lined surplus boots with deep lug soles for steep gravel grades."),
		_make_gear("trail_runners_gtx", "Gore-Tex Trail Approach Boots", "boots", "BACKCOUNTRY", 0.95,
			2.6, 0.78, 0.88, 1.18, 49.0, 0.78, Color(0.24, 0.28, 0.30, 1.0), 0.50,
			"Lightweight rocky-approach footwear with sticky rubber grip on wet basalt."),

		# --- EXPANDED PEAK ACCESSORIES ---
		_make_gear("wool_scarf", "Heavy Merino Neck Gaiter", "accessory", "STANDARD", 0.14,
			2.2, 0.55, 0.25, 1.0, 46.0, 0.75, Color(0.32, 0.24, 0.20, 1.0), 0.86,
			"Seals the collar gap against icy Cascade drafts. Simple, warm, and light."),
		_make_gear("microspikes", "Stainless Trail Microspikes", "accessory", "BACKCOUNTRY", 0.42,
			0.0, 0.0, 0.0, 1.28, 51.0, 1.0, Color(0.55, 0.58, 0.62, 1.0), 0.30,
			"Slip-on stainless traction chains for icy logging roads and frozen switchbacks."),
	]
	for d in defs:
		_SPECS[String(d["id"])] = d


static func get_spec(item_id: String) -> Dictionary:
	_ensure_init()
	return _SPECS.get(item_id, {})


static func has_item(item_id: String) -> bool:
	_ensure_init()
	return _SPECS.has(item_id)


static func is_clothing(item_id: String) -> bool:
	_ensure_init()
	return _GEAR_SPECS.has(item_id)


static func get_gear_spec(item_id: String) -> Dictionary:
	_ensure_init()
	return _GEAR_SPECS.get(item_id, {})


static func get_gear_ids_for_slot(slot_name: String) -> Array[String]:
	_ensure_init()
	var out: Array[String] = []
	for k in _GEAR_SPECS.keys():
		var gs: Dictionary = _GEAR_SPECS[k]
		if String(gs.get("slot", "")) == slot_name:
			out.append(String(k))
	return out


static func get_all_ids() -> Array[String]:
	_ensure_init()
	var out: Array[String] = []
	for k in _SPECS.keys():
		out.append(String(k))
	return out


static func get_display_name(item_id: String) -> String:
	var s: Dictionary = get_spec(item_id)
	return String(s.get("name", item_id.capitalize()))


static func get_unit_weight(item_id: String) -> float:
	var s: Dictionary = get_spec(item_id)
	return float(s.get("weight_kg", 0.25))


static func get_max_qty(item_id: String) -> float:
	var s: Dictionary = get_spec(item_id)
	return float(s.get("max_qty", 10.0))


static func get_examine_text(item_id: String) -> String:
	var s: Dictionary = get_spec(item_id)
	return String(s.get("examine", "Standard forestry field equipment."))


static func get_sfx(item_id: String, kind: String = "pickup") -> String:
	var s: Dictionary = get_spec(item_id)
	var key: String = kind + "_sfx"
	return String(s.get(key, "pickup"))
