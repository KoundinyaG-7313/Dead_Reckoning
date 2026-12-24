class_name InventorySerializer
extends RefCounted

# Handles save-state serialization and validated deserialization for SurvivalInventory.
# Keeps schema field contracts separate from live gameplay mutation methods.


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
		"has_utility_knife": inv.has_utility_knife,
		"has_mechanic_tools": inv.has_mechanic_tools,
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


static func apply_dict(inv: SurvivalInventory, ps: Dictionary) -> void:
	if ps.is_empty():
		return
	inv.health = float(ps.get("health", inv.health))
	inv.hunger = float(ps.get("hunger", inv.hunger))
	inv.thirst = float(ps.get("thirst", inv.thirst))
	inv.energy = float(ps.get("energy", inv.energy))
	inv.warmth = float(ps.get("warmth", inv.warmth))
	inv.hours_awake = float(ps.get("hours_awake", inv.hours_awake))
	inv.repair_kits = int(ps.get("repair_kits", inv.repair_kits))
	inv.has_rucksack = bool(ps.get("has_rucksack", inv.has_rucksack))
	inv.has_duffel = bool(ps.get("has_duffel", inv.has_duffel))
	inv.active_tool = int(ps.get("active_tool", inv.active_tool))
	inv.rations = int(ps.get("rations", inv.rations))
	inv.canned_stew = int(ps.get("canned_stew", inv.canned_stew))
	inv.trail_mix = int(ps.get("trail_mix", inv.trail_mix))
	inv.alpine_meals = int(ps.get("alpine_meals", inv.alpine_meals))
	inv.purification_tabs = int(ps.get("purification_tabs", inv.purification_tabs))
	inv.has_water_filter = bool(ps.get("has_water_filter", inv.has_water_filter))
	inv.water_filter_uses = int(ps.get("water_filter_uses", inv.water_filter_uses))
	inv.has_camp_stove = bool(ps.get("has_camp_stove", inv.has_camp_stove))
	inv.stove_fuel_burns = int(ps.get("stove_fuel_burns", inv.stove_fuel_burns))
	inv.has_bivvy_sack = bool(ps.get("has_bivvy_sack", inv.has_bivvy_sack))
	inv.has_sleeping_bag = bool(ps.get("has_sleeping_bag", inv.has_sleeping_bag))
	inv.comfort_bonus_hours = float(ps.get("comfort_bonus_hours", inv.comfort_bonus_hours))
	inv.waterborne_illness_hours = float(ps.get("waterborne_illness_hours", inv.waterborne_illness_hours))
	inv.clean_water_liters = float(ps.get("clean_water_liters", inv.clean_water_liters))
	inv.raw_water_liters = float(ps.get("raw_water_liters", inv.raw_water_liters))
	inv.medkits = int(ps.get("medkits", inv.medkits))
	inv.bandages = int(ps.get("bandages", inv.bandages))
	inv.splints = int(ps.get("splints", inv.splints))
	inv.antibiotics = int(ps.get("antibiotics", inv.antibiotics))
	inv.electrolytes = int(ps.get("electrolytes", inv.electrolytes))
	inv.hand_warmers = int(ps.get("hand_warmers", inv.hand_warmers))
	inv.bleeding_severity = float(ps.get("bleeding_severity", inv.bleeding_severity))
	inv.sprain_hours = float(ps.get("sprain_hours", inv.sprain_hours))
	inv.hypothermia_stage = int(ps.get("hypothermia_stage", inv.hypothermia_stage))
	inv.painkiller_hours = float(ps.get("painkiller_hours", inv.painkiller_hours))
	inv.warmer_hours = float(ps.get("warmer_hours", inv.warmer_hours))
	inv.batteries = int(ps.get("batteries", inv.batteries))
	inv.flashlight_battery = float(ps.get("flashlight_battery", inv.flashlight_battery))
	inv.road_flares = int(ps.get("road_flares", inv.road_flares))
	inv.diesel_liters = float(ps.get("diesel_liters", inv.diesel_liters))
	inv.spark_plugs = int(ps.get("spark_plugs", inv.spark_plugs))
	inv.has_compass = bool(ps.get("has_compass", inv.has_compass))
	inv.has_utility_knife = bool(ps.get("has_utility_knife", inv.has_utility_knife))
	inv.has_mechanic_tools = bool(ps.get("has_mechanic_tools", inv.has_mechanic_tools))
	inv.has_radio = bool(ps.get("has_radio", inv.has_radio))
	inv.has_usgs_map = bool(ps.get("has_usgs_map", inv.has_usgs_map))
	inv.has_logbook = bool(ps.get("has_logbook", inv.has_logbook))
	inv.active_pencil_color = int(ps.get("active_pencil_color", inv.active_pencil_color))
	inv.radio_freq_mhz = float(ps.get("radio_freq_mhz", inv.radio_freq_mhz))
	inv.radio_enabled = bool(ps.get("radio_enabled", inv.radio_enabled))
	inv.radio_battery = float(ps.get("radio_battery", inv.radio_battery))
	inv.radio_volume = float(ps.get("radio_volume", inv.radio_volume))
	inv.radio_muted = bool(ps.get("radio_muted", inv.radio_muted))
	inv.has_portable_radio_box = bool(ps.get("has_portable_radio_box", inv.has_portable_radio_box))
	if ps.has("collected_documents") and ps["collected_documents"] is Array:
		inv.collected_documents.clear()
		for doc_id in ps["collected_documents"]:
			inv.collected_documents.append(String(doc_id))
	if ps.has("quick_slots") and ps["quick_slots"] is Array:
		var qs: Array = ps["quick_slots"]
		if qs.size() == inv.quick_slots.size():
			for qi in range(qs.size()):
				inv.quick_slots[qi] = String(qs[qi])
	inv.equipped_item_id = String(ps.get("equipped_item_id", inv.equipped_item_id))
	inv.active_hotbar_slot = int(ps.get("active_hotbar_slot", inv.active_hotbar_slot))

	if ps.has("owned_gear") and ps["owned_gear"] is Dictionary:
		inv.owned_gear = (ps["owned_gear"] as Dictionary).duplicate(true)
	if ps.has("equipped_gear") and ps["equipped_gear"] is Dictionary:
		inv.equipped_gear = (ps["equipped_gear"] as Dictionary).duplicate(true)
	inv._sync_legacy_clothing_stats()
	inv.clothing_condition = float(ps.get("clothing_condition", inv.clothing_condition))
	inv.wetness = float(ps.get("wetness", inv.wetness))
