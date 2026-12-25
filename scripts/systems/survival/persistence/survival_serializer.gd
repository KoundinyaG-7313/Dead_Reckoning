class_name SurvivalSerializer
extends RefCounted

# Handles validated save-state serialization and deserialization for SurvivalInventory.
# Guards numeric fields against NaN/Inf and clamps vitals and counts to legal ranges.


static func export_dict(inv: SurvivalInventory) -> Dictionary:
	return {
		"health": inv.health,
		"hunger": inv.hunger,
		"thirst": inv.thirst,
		"energy": inv.energy,
		"warmth": inv.warmth,
		"hours_awake": inv.hours_awake,
		"clothing_condition": inv.clothing_condition,
		"wetness": inv.wetness,
		"repair_kits": inv.repair_kits,
		"equipped_gear": inv.equipped_gear.duplicate(true),
		"owned_gear": inv.owned_gear.duplicate(true),
		"has_rucksack": inv.has_rucksack,
		"has_duffel": inv.has_duffel,
		"active_tool": inv.active_tool,
		"rations": inv.rations,
		"canned_stew": inv.canned_stew,
		"trail_mix": inv.trail_mix,
		"alpine_meals": inv.alpine_meals,
		"purification_tabs": inv.purification_tabs,
		"has_water_filter": inv.has_water_filter,
		"water_filter_uses": inv.water_filter_uses,
		"has_camp_stove": inv.has_camp_stove,
		"stove_fuel_burns": inv.stove_fuel_burns,
		"has_bivvy_sack": inv.has_bivvy_sack,
		"has_sleeping_bag": inv.has_sleeping_bag,
		"comfort_bonus_hours": inv.comfort_bonus_hours,
		"waterborne_illness_hours": inv.waterborne_illness_hours,
		"clean_water_liters": inv.clean_water_liters,
		"raw_water_liters": inv.raw_water_liters,
		"medkits": inv.medkits,
		"bandages": inv.bandages,
		"splints": inv.splints,
		"antibiotics": inv.antibiotics,
		"electrolytes": inv.electrolytes,
		"hand_warmers": inv.hand_warmers,
		"bleeding_severity": inv.bleeding_severity,
		"sprain_hours": inv.sprain_hours,
		"hypothermia_stage": inv.hypothermia_stage,
		"painkiller_hours": inv.painkiller_hours,
		"warmer_hours": inv.warmer_hours,
		"batteries": inv.batteries,
		"flashlight_battery": inv.flashlight_battery,
		"road_flares": inv.road_flares,
		"diesel_liters": inv.diesel_liters,
		"spark_plugs": inv.spark_plugs,
		"has_compass": inv.has_compass,
		"has_starter_compass": inv.has_starter_compass,
		"has_utility_knife": inv.has_utility_knife,
		"has_mechanic_tools": inv.has_mechanic_tools,
		"has_pistol": inv.has_pistol,
		"has_rifle": inv.has_rifle,
		"ammo_9mm": inv.ammo_9mm,
		"mag_9mm": inv.mag_9mm,
		"ammo_762": inv.ammo_762,
		"mag_762": inv.mag_762,
		"has_radio": inv.has_radio,
		"has_usgs_map": inv.has_usgs_map,
		"has_logbook": inv.has_logbook,
		"active_pencil_color": inv.active_pencil_color,
		"radio_freq_mhz": inv.radio_freq_mhz,
		"radio_enabled": inv.radio_enabled,
		"radio_battery": inv.radio_battery,
		"radio_volume": inv.radio_volume,
		"radio_muted": inv.radio_muted,
		"has_portable_radio_box": inv.has_portable_radio_box,
		"collected_documents": inv.collected_documents.duplicate(),
		"quick_slots": inv.quick_slots.duplicate(),
		"equipped_item_id": inv.equipped_item_id,
		"active_hotbar_slot": inv.active_hotbar_slot,
	}


static func export_snapshot(inv: SurvivalInventory) -> InventorySnapshot:
	return InventorySnapshot.from_dict(export_dict(inv))


static func _read_float(ps: Dictionary, key: String, fallback: float, min_val: float, max_val: float) -> float:
	if not ps.has(key):
		return fallback
	var raw: Variant = ps[key]
	if typeof(raw) != TYPE_FLOAT and typeof(raw) != TYPE_INT:
		return fallback
	var val: float = float(raw)
	if not is_finite(val):
		return fallback
	return clampf(val, min_val, max_val)


static func _read_int(ps: Dictionary, key: String, fallback: int, min_val: int, max_val: int) -> int:
	if not ps.has(key):
		return fallback
	var raw: Variant = ps[key]
	if typeof(raw) != TYPE_FLOAT and typeof(raw) != TYPE_INT:
		return fallback
	var fval: float = float(raw)
	if not is_finite(fval):
		return fallback
	return clampi(int(round(fval)), min_val, max_val)


static func _read_bool(ps: Dictionary, key: String, fallback: bool) -> bool:
	if not ps.has(key):
		return fallback
	var raw: Variant = ps[key]
	return bool(raw) if typeof(raw) == TYPE_BOOL else fallback


static func apply_dict(inv: SurvivalInventory, ps: Dictionary) -> void:
	if ps.is_empty():
		return
	inv.health = _read_float(ps, "health", inv.health, 0.0, 100.0)
	inv.hunger = _read_float(ps, "hunger", inv.hunger, 0.0, 100.0)
	inv.thirst = _read_float(ps, "thirst", inv.thirst, 0.0, 100.0)
	inv.energy = _read_float(ps, "energy", inv.energy, 0.0, 100.0)
	inv.warmth = _read_float(ps, "warmth", inv.warmth, 0.0, 100.0)
	inv.hours_awake = _read_float(ps, "hours_awake", inv.hours_awake, 0.0, 10000.0)
	inv.repair_kits = _read_int(ps, "repair_kits", inv.repair_kits, 0, 999)
	inv.has_rucksack = _read_bool(ps, "has_rucksack", inv.has_rucksack)
	inv.has_duffel = _read_bool(ps, "has_duffel", inv.has_duffel)
	inv.active_tool = _read_int(ps, "active_tool", inv.active_tool, 0, 16)
	inv.rations = _read_int(ps, "rations", inv.rations, 0, 999)
	inv.canned_stew = _read_int(ps, "canned_stew", inv.canned_stew, 0, 999)
	inv.trail_mix = _read_int(ps, "trail_mix", inv.trail_mix, 0, 999)
	inv.alpine_meals = _read_int(ps, "alpine_meals", inv.alpine_meals, 0, 999)
	inv.purification_tabs = _read_int(ps, "purification_tabs", inv.purification_tabs, 0, 999)
	inv.has_water_filter = _read_bool(ps, "has_water_filter", inv.has_water_filter)
	inv.water_filter_uses = _read_int(ps, "water_filter_uses", inv.water_filter_uses, 0, 999)
	inv.has_camp_stove = _read_bool(ps, "has_camp_stove", inv.has_camp_stove)
	inv.stove_fuel_burns = _read_int(ps, "stove_fuel_burns", inv.stove_fuel_burns, 0, 999)
	inv.has_bivvy_sack = _read_bool(ps, "has_bivvy_sack", inv.has_bivvy_sack)
	inv.has_sleeping_bag = _read_bool(ps, "has_sleeping_bag", inv.has_sleeping_bag)
	inv.comfort_bonus_hours = _read_float(ps, "comfort_bonus_hours", inv.comfort_bonus_hours, 0.0, 48.0)
	inv.waterborne_illness_hours = _read_float(ps, "waterborne_illness_hours", inv.waterborne_illness_hours, 0.0, 240.0)
	inv.clean_water_liters = _read_float(ps, "clean_water_liters", inv.clean_water_liters, 0.0, 20.0)
	inv.raw_water_liters = _read_float(ps, "raw_water_liters", inv.raw_water_liters, 0.0, 20.0)
	inv.medkits = _read_int(ps, "medkits", inv.medkits, 0, 999)
	inv.bandages = _read_int(ps, "bandages", inv.bandages, 0, 999)
	inv.splints = _read_int(ps, "splints", inv.splints, 0, 999)
	inv.antibiotics = _read_int(ps, "antibiotics", inv.antibiotics, 0, 999)
	inv.electrolytes = _read_int(ps, "electrolytes", inv.electrolytes, 0, 999)
	inv.hand_warmers = _read_int(ps, "hand_warmers", inv.hand_warmers, 0, 999)
	inv.bleeding_severity = _read_float(ps, "bleeding_severity", inv.bleeding_severity, 0.0, 100.0)
	inv.sprain_hours = _read_float(ps, "sprain_hours", inv.sprain_hours, 0.0, 240.0)
	inv.hypothermia_stage = _read_int(ps, "hypothermia_stage", inv.hypothermia_stage, 0, 3)
	inv.painkiller_hours = _read_float(ps, "painkiller_hours", inv.painkiller_hours, 0.0, 72.0)
	inv.warmer_hours = _read_float(ps, "warmer_hours", inv.warmer_hours, 0.0, 72.0)
	inv.batteries = _read_int(ps, "batteries", inv.batteries, 0, 999)
	inv.flashlight_battery = _read_float(ps, "flashlight_battery", inv.flashlight_battery, 0.0, 100.0)
	inv.road_flares = _read_int(ps, "road_flares", inv.road_flares, 0, 999)
	inv.diesel_liters = _read_float(ps, "diesel_liters", inv.diesel_liters, 0.0, 500.0)
	inv.spark_plugs = _read_int(ps, "spark_plugs", inv.spark_plugs, 0, 999)
	inv.has_compass = _read_bool(ps, "has_compass", inv.has_compass)
	inv.has_starter_compass = _read_bool(ps, "has_starter_compass", inv.has_starter_compass)
	inv.has_utility_knife = _read_bool(ps, "has_utility_knife", inv.has_utility_knife)
	inv.has_mechanic_tools = _read_bool(ps, "has_mechanic_tools", inv.has_mechanic_tools)
	inv.has_pistol = _read_bool(ps, "has_pistol", inv.has_pistol)
	inv.has_rifle = _read_bool(ps, "has_rifle", inv.has_rifle)
	inv.ammo_9mm = _read_int(ps, "ammo_9mm", inv.ammo_9mm, 0, 240)
	inv.mag_9mm = _read_int(ps, "mag_9mm", inv.mag_9mm, 0, 12)
	inv.ammo_762 = _read_int(ps, "ammo_762", inv.ammo_762, 0, 120)
	inv.mag_762 = _read_int(ps, "mag_762", inv.mag_762, 0, 5)
	inv.has_radio = _read_bool(ps, "has_radio", inv.has_radio)
	inv.has_usgs_map = _read_bool(ps, "has_usgs_map", inv.has_usgs_map)
	inv.has_logbook = _read_bool(ps, "has_logbook", inv.has_logbook)
	inv.active_pencil_color = _read_int(ps, "active_pencil_color", inv.active_pencil_color, 0, 10)
	inv.radio_freq_mhz = _read_float(ps, "radio_freq_mhz", inv.radio_freq_mhz, 50.0, 300.0)
	inv.radio_enabled = _read_bool(ps, "radio_enabled", inv.radio_enabled)
	inv.radio_battery = _read_float(ps, "radio_battery", inv.radio_battery, 0.0, 100.0)
	inv.radio_volume = _read_float(ps, "radio_volume", inv.radio_volume, 0.0, 1.0)
	inv.radio_muted = _read_bool(ps, "radio_muted", inv.radio_muted)
	inv.has_portable_radio_box = _read_bool(ps, "has_portable_radio_box", inv.has_portable_radio_box)

	if ps.has("collected_documents") and ps["collected_documents"] is Array:
		inv.collected_documents.clear()
		for doc_id in ps["collected_documents"]:
			inv.collected_documents.append(String(doc_id))
	if ps.has("quick_slots") and ps["quick_slots"] is Array:
		var qs: Array = ps["quick_slots"]
		if qs.size() == inv.quick_slots.size():
			for qi in range(qs.size()):
				inv.quick_slots[qi] = String(qs[qi])
	if ps.has("equipped_item_id"):
		inv.equipped_item_id = String(ps["equipped_item_id"])
	inv.active_hotbar_slot = _read_int(ps, "active_hotbar_slot", inv.active_hotbar_slot, -1, inv.quick_slots.size() - 1)

	if ps.has("owned_gear") and ps["owned_gear"] is Dictionary:
		var clean_owned: Dictionary = {}
		var src_owned: Dictionary = ps["owned_gear"]
		for gid_key in src_owned:
			var gid: String = String(gid_key)
			if typeof(src_owned[gid_key]) == TYPE_DICTIONARY:
				var raw_st: Dictionary = src_owned[gid_key]
				clean_owned[gid] = {
					"condition": _read_float(raw_st, "condition", 100.0, 0.0, 100.0),
					"wetness": _read_float(raw_st, "wetness", 0.0, 0.0, 100.0),
				}
		inv.owned_gear = clean_owned
	if ps.has("equipped_gear") and ps["equipped_gear"] is Dictionary:
		var clean_eq: Dictionary = {}
		var src_eq: Dictionary = ps["equipped_gear"]
		for slot_key in src_eq:
			clean_eq[String(slot_key)] = String(src_eq[slot_key])
		inv.equipped_gear = clean_eq

	ClothingCondition.sync_legacy_stats(inv)
	inv.clothing_condition = _read_float(ps, "clothing_condition", inv.clothing_condition, 0.0, 100.0)
	inv.wetness = _read_float(ps, "wetness", inv.wetness, 0.0, 100.0)
