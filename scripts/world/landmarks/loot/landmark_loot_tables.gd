class_name LandmarkLootTables
extends RefCounted

# Deterministic loot and garment distribution pools for Cascade landmarks.

const CAMP_GEAR_POOL: Array[String] = [
	"trapper_hat", "thermal_balaclava", "waxed_bush_hat", "trucker_cap",
	"denim_chore_coat", "rain_poncho", "m65_field_jacket", "oilskin_duster", "storm_shell",
	"thermal_henley", "wool_mackinaw", "grid_fleece", "down_mid_vest",
	"carpenter_jeans", "bdu_cargo_pants", "rain_overpants", "softshell_pants",
	"fingerless_wool", "neoprene_gloves", "goretex_gloves",
	"muck_boots", "combat_boots", "trail_runners_gtx",
	"wool_scarf", "snow_gaiters", "microspikes",
]

const MEDICAL_LOOT_POOL: Array[String] = [
	"bandage", "splint", "antibiotics", "electrolytes", "hand_warmer",
]

const CAMPCRAFT_LOOT_POOL: Array[String] = [
	"canned_stew", "trail_mix", "alpine_meal", "purification_tabs", "water_filter", "stove_fuel", "camp_stove", "bivvy_sack", "sleeping_bag",
]

const ALPINE_GEAR_POOL: Array[String] = [
	"alpine_hood", "thermal_balaclava", "alpine_down_parka", "belay_anorak", "storm_shell",
	"merino_base_pro", "grid_fleece", "wool_mackinaw",
	"insulated_bibs", "softshell_pants", "rain_overpants",
	"insulated_mitts", "goretex_gloves", "neoprene_gloves",
	"alpine_boots", "combat_boots", "trail_runners_gtx",
	"steel_crampons", "snow_gaiters", "microspikes",
]


static func pick_gear(pool: Array[String], seed_int: int) -> String:
	if pool.is_empty():
		return "storm_shell"
	return pool[abs(seed_int) % pool.size()]
