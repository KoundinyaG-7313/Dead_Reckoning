class_name FoodConsumption
extends RefCounted

# Handles edible rations, camp cooking, portable stove heating, and cabin or
# outdoor camp resting recovery rules.


static func eat_ration(inv: SurvivalInventory) -> bool:
	if inv.rations <= 0:
		return SurvivalController.emit_result(inv, false, "No field rations left.", ItemRegistry.get_sfx("ration", "fail"))
	if inv.hunger >= 98.0:
		return SurvivalController.emit_result(inv, false, "Not hungry right now.", ItemRegistry.get_sfx("ration", "fail"))
	inv.rations -= 1
	inv.hunger = minf(100.0, inv.hunger + 44.0)
	inv.energy = minf(100.0, inv.energy + 8.0)
	return SurvivalController.emit_result(inv, true, "Consumed sealed field ration (%d left)." % inv.rations, ItemRegistry.get_sfx("ration", "use"))


static func eat_canned_stew(inv: SurvivalInventory, heated: bool = false) -> bool:
	if inv.canned_stew <= 0:
		return SurvivalController.emit_result(inv, false, "No Canned Stew remaining.", ItemRegistry.get_sfx("canned_stew", "fail"))
	if inv.hunger >= 98.0:
		return SurvivalController.emit_result(inv, false, "Not hungry right now.", ItemRegistry.get_sfx("canned_stew", "fail"))
	inv.canned_stew -= 1
	inv.hunger = minf(100.0, inv.hunger + 38.0)
	inv.thirst = minf(100.0, inv.thirst + 10.0)
	inv.energy = minf(100.0, inv.energy + 6.0)
	var is_warm: bool = heated or inv.near_heat_source_now
	if is_warm:
		inv.warmth = minf(100.0, inv.warmth + 10.0)
		return SurvivalController.emit_result(inv, true, "Ate hot Camp Stew (+38%% hunger, +10%% thirst, +10%% warmth).", ItemRegistry.get_sfx("canned_stew", "use"))
	return SurvivalController.emit_result(inv, true, "Ate cold Camp Stew (+38%% hunger, +10%% thirst). (%d left)" % inv.canned_stew, ItemRegistry.get_sfx("canned_stew", "use"))


static func eat_trail_mix(inv: SurvivalInventory) -> bool:
	if inv.trail_mix <= 0:
		return SurvivalController.emit_result(inv, false, "No Pemmican & Trail Mix left.", ItemRegistry.get_sfx("trail_mix", "fail"))
	if inv.hunger >= 98.0:
		return SurvivalController.emit_result(inv, false, "Not hungry right now.", ItemRegistry.get_sfx("trail_mix", "fail"))
	inv.trail_mix -= 1
	inv.hunger = minf(100.0, inv.hunger + 22.0)
	inv.energy = minf(100.0, inv.energy + 16.0)
	inv.thirst = maxf(0.0, inv.thirst - 6.0)
	return SurvivalController.emit_result(inv, true, "Ate Trail Mix (+22%% hunger, +16%% energy, -6%% thirst). (%d left)" % inv.trail_mix, ItemRegistry.get_sfx("trail_mix", "use"))


static func cook_alpine_meal(inv: SurvivalInventory, at_lit_stove: bool = false) -> bool:
	if inv.alpine_meals <= 0:
		return SurvivalController.emit_result(inv, false, "No Freeze-Dried Alpine Meals remaining.", ItemRegistry.get_sfx("alpine_meal", "fail"))
	if inv.clean_water_liters < 0.35:
		return SurvivalController.emit_result(inv, false, "Need 0.35L clean water to rehydrate Alpine Meal.", ItemRegistry.get_sfx("alpine_meal", "fail"))
	var use_portable: bool = false
	if not at_lit_stove and not inv.near_heat_source_now:
		if inv.has_camp_stove and inv.stove_fuel_burns > 0:
			use_portable = true
		else:
			return SurvivalController.emit_result(inv, false, "Needs boiling water - use a lit cabin stove or Pocket Camp Stove with fuel.", ItemRegistry.get_sfx("alpine_meal", "fail"))
	inv.alpine_meals -= 1
	inv.clean_water_liters = maxf(0.0, inv.clean_water_liters - 0.35)
	if use_portable:
		inv.stove_fuel_burns = max(0, inv.stove_fuel_burns - 1)
	inv.hunger = minf(100.0, inv.hunger + 58.0)
	inv.energy = minf(100.0, inv.energy + 18.0)
	inv.warmth = minf(100.0, inv.warmth + 16.0)
	var src_str: String = "on Pocket Camp Stove" if use_portable else "at cabin stove"
	return SurvivalController.emit_result(inv, true, "Cooked Alpine Meal %s (+58%% hunger, +18%% energy, +16%% warmth)." % src_str, ItemRegistry.get_sfx("alpine_meal", "use"))


static func use_camp_stove(inv: SurvivalInventory, snow_available: bool = false) -> bool:
	if not inv.has_camp_stove:
		return SurvivalController.emit_result(inv, false, "No Pocket Camp Stove in pack.", ItemRegistry.get_sfx("camp_stove", "fail"))
	if inv.stove_fuel_burns <= 0:
		return SurvivalController.emit_result(inv, false, "Camp Stove out of fuel - scavenge an Isobutane Fuel Canister.", ItemRegistry.get_sfx("camp_stove", "fail"))
	if inv.raw_water_liters > 0.05:
		inv.stove_fuel_burns -= 1
		var amt: float = inv.raw_water_liters
		inv.clean_water_liters = minf(5.0, inv.clean_water_liters + amt)
		inv.raw_water_liters = 0.0
		inv.warmth = minf(100.0, inv.warmth + 10.0)
		return SurvivalController.emit_result(inv, true, "Boiled %.1fL water on Camp Stove (+10%% warmth, %d burns left)." % [amt, inv.stove_fuel_burns], ItemRegistry.get_sfx("camp_stove", "use"))
	if snow_available and (inv.clean_water_liters + inv.raw_water_liters) < 4.9:
		inv.stove_fuel_burns -= 1
		var space: float = maxf(0.0, 5.0 - inv.clean_water_liters - inv.raw_water_liters)
		var melted: float = minf(1.5, space)
		inv.clean_water_liters += melted
		inv.warmth = minf(100.0, inv.warmth + 10.0)
		return SurvivalController.emit_result(inv, true, "Melted & boiled %.1fL snow into clean water (%d burns left)." % [melted, inv.stove_fuel_burns], ItemRegistry.get_sfx("camp_stove", "use"))
	if inv.alpine_meals > 0 and inv.clean_water_liters >= 0.35:
		return cook_alpine_meal(inv, false)
	inv.stove_fuel_burns -= 1
	inv.warmth = minf(100.0, inv.warmth + 18.0)
	inv.wetness = maxf(0.0, inv.wetness - 12.0)
	return SurvivalController.emit_result(inv, true, "Warmed hands over Pocket Camp Stove (+18%% warmth, %d burns left)." % inv.stove_fuel_burns, ItemRegistry.get_sfx("camp_stove", "use"))


static func rest_sleep(inv: SurvivalInventory, hours: float) -> void:
	inv.hours_awake = maxf(0.0, inv.hours_awake - hours * 2.5)
	inv.energy = minf(100.0, inv.energy + hours * 18.5)
	inv.health = minf(100.0, inv.health + hours * 5.0)
	inv.warmth = minf(100.0, inv.warmth + hours * 16.0)
	inv.hunger = maxf(0.0, inv.hunger - hours * 3.2)
	inv.thirst = maxf(0.0, inv.thirst - hours * 4.5)
	inv.sprain_hours = maxf(0.0, inv.sprain_hours - hours * 1.4)
	inv.comfort_bonus_hours = maxf(inv.comfort_bonus_hours, minf(4.0, hours * 0.65))
	ClothingCondition.dry_equipped_gear(inv, hours * 18.0)
	inv.clothing_changed.emit()
	SurvivalController.emit_result(inv, true, "Slept %.0fh on cabin cot - warm, dry & Well-Rested (%.1fh buffer)." % [hours, inv.comfort_bonus_hours], "pickup")


static func rest_outdoor_camp(inv: SurvivalInventory, hours: float, ambient_cold: float = 1.6, is_precip: bool = false) -> bool:
	if not inv.has_sleeping_bag and not inv.has_bivvy_sack:
		return SurvivalController.emit_result(inv, false, "Need an Emergency Bivvy Sack or 4-Season Sleeping Bag to rest outdoors.", "ui_error")
	if inv.bleeding_severity > 0.5:
		return SurvivalController.emit_result(inv, false, "Stop active bleeding with a Bandage before attempting to sleep!", "ui_error")
	var using_bag: bool = inv.has_sleeping_bag
	var gear_sum: Dictionary = ClothingCondition.get_summary(inv)
	var total_warmth_c: float = float(gear_sum.get("total_warmth_c", 14.0))
	var bag_bonus: float = 16.0 if using_bag else 7.0
	var net_cold: float = maxf(0.0, (ambient_cold * (1.35 if is_precip else 1.0)) - ((total_warmth_c + bag_bonus) / 14.0))
	inv.hours_awake = maxf(0.0, inv.hours_awake - hours * (2.1 if using_bag else 1.55))
	inv.energy = minf(100.0, inv.energy + hours * (15.0 if using_bag else 10.5))
	inv.health = minf(100.0, inv.health + hours * (3.2 if using_bag else 1.2))
	inv.hunger = maxf(0.0, inv.hunger - hours * 3.8)
	inv.thirst = maxf(0.0, inv.thirst - hours * 5.0)
	inv.sprain_hours = maxf(0.0, inv.sprain_hours - hours * 0.9)
	if using_bag:
		inv.warmth = clampf(inv.warmth + hours * 4.0 - net_cold * hours * 5.0, 12.0, 96.0)
	else:
		inv.warmth = clampf(inv.warmth - net_cold * hours * 9.5, 8.0, 88.0)
	if is_precip:
		var wet_gain: float = (3.5 if using_bag else 9.0) * hours
		for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
			var gid: String = String(inv.equipped_gear.get(slot_name, ""))
			if gid != "" and inv.owned_gear.has(gid):
				var wp: float = float(ItemRegistry.get_gear_spec(gid).get("waterproof", 0.3))
				inv.owned_gear[gid]["wetness"] = minf(100.0, float(inv.owned_gear[gid].get("wetness", 0.0)) + wet_gain * (1.0 - wp * 0.75))
		ClothingCondition.sync_legacy_stats(inv)
		inv.clothing_changed.emit()
	var gear_name: String = "4-Season Sleeping Bag" if using_bag else "Emergency Bivvy Sack"
	return SurvivalController.emit_result(inv, true, "Rested %.0fh in %s (Energy %.0f%%, Warmth %.0f%%)." % [hours, gear_name, inv.energy, inv.warmth], "pickup")
