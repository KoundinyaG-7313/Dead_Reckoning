class_name ItemRegistry
extends RefCounted

## Phase 3 Unified Data-Driven Item Catalog for Dead Reckoning.
## Single source of truth for item names, weights, stack/container rules,
## hand restrictions, examine descriptions, and sourced SFX tags.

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

static var _SPECS: Dictionary = {}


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


static func _ensure_init() -> void:
	if not _SPECS.is_empty():
		return
	var defs: Array[Dictionary] = [
		_make("ration", "Vacuum-Sealed Field Ration", Category.FOOD, 0.55, 16.0, "rucksack", 1, true, true,
			"High-calorie Forestry MRE pack. Restores 44% hunger and 8% energy.",
			"pickup", "pickup"),
		_make("canteen", "Potable Water Canteen", Category.WATER, 1.0, 5.0, "rucksack", 1, true, false,
			"5L collapsible field bladder. Drink clean water directly; boil creek water at any lit cabin stove.",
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
		_make("radio", "HF/VHF Cassette Transceiver", Category.NAVIGATION, 0.65, 1.0, "coat", 1, true, false,
			"Portable Forestry band transceiver (146–152 MHz). Press [R] to sweep active relay beacons.",
			"radio_squelch", "radio_squelch"),
		_make("usgs_map", "Cascade Quadrangle USGS Map", Category.NAVIGATION, 0.12, 1.0, "coat", 2, true, false,
			"1998 64km topographic quad. Requires both hands — set down the Duffel Bag [H] before unfolding [M].",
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
		_make("coat", "Waxed Forestry Parka", Category.CLOTHING, 1.40, 1.0, "coat", 1, false, false,
			"Insulated storm coat with chest torch clip. Protects against Cascade rain and mountain windchill.",
			"pickup", "pickup"),
		_make("document", "Recovered Field Document", Category.DOCUMENT, 0.02, 99.0, "coat", 1, true, false,
			"Archival forestry memo, evacuation order, or relay maintenance sheet logged in [J] Files.",
			"paper_turn", "paper_turn"),
	]
	for d in defs:
		_SPECS[String(d["id"])] = d


static func get_spec(item_id: String) -> Dictionary:
	_ensure_init()
	return _SPECS.get(item_id, {})


static func has_item(item_id: String) -> bool:
	_ensure_init()
	return _SPECS.has(item_id)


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
