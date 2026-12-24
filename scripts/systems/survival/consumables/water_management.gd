class_name WaterManagement
extends RefCounted

# Manages clean and raw canteen reserves, creek refills, iodine purification,
# pump filtering, stove boiling, and waterborne illness risk.


static func drink_water(inv: SurvivalInventory) -> bool:
	if inv.clean_water_liters < 0.25:
		if inv.raw_water_liters >= 0.25:
			return SurvivalController.emit_result(inv, false, "Only untreated water left - boil, filter, use tabs, or Drink Raw in [Tab].", ItemRegistry.get_sfx("canteen", "fail"))
		return SurvivalController.emit_result(inv, false, "Canteen empty - refill at any creek/river or melt snow with Camp Stove.", ItemRegistry.get_sfx("canteen", "fail"))
	if inv.thirst >= 98.0:
		return SurvivalController.emit_result(inv, false, "Already hydrated.", ItemRegistry.get_sfx("canteen", "fail"))
	inv.clean_water_liters = maxf(0.0, inv.clean_water_liters - 0.5)
	inv.thirst = minf(100.0, inv.thirst + 44.0)
	return SurvivalController.emit_result(inv, true, "Drank 0.5L clean water (%.1fL clean left)." % inv.clean_water_liters, ItemRegistry.get_sfx("canteen", "use"))


static func drink_raw_water(inv: SurvivalInventory) -> bool:
	if inv.raw_water_liters < 0.25:
		return SurvivalController.emit_result(inv, false, "No untreated water in canteen.", ItemRegistry.get_sfx("canteen", "fail"))
	inv.raw_water_liters = maxf(0.0, inv.raw_water_liters - 0.5)
	inv.thirst = minf(100.0, inv.thirst + 32.0)
	if inv.roll_survival_chance() < 0.42:
		inv.waterborne_illness_hours = maxf(inv.waterborne_illness_hours, 6.0)
		return SurvivalController.emit_result(inv, true, "Drank untreated water - stomach cramps! Contracted Waterborne Illness.", ItemRegistry.get_sfx("canteen", "fail"))
	return SurvivalController.emit_result(inv, true, "Drank 0.5L untreated water (risky - avoided illness this time).", ItemRegistry.get_sfx("canteen", "use"))


static func purify_with_tabs(inv: SurvivalInventory) -> bool:
	if inv.purification_tabs <= 0:
		return SurvivalController.emit_result(inv, false, "No Iodine Purification Tablets remaining.", ItemRegistry.get_sfx("purification_tabs", "fail"))
	if inv.raw_water_liters <= 0.05:
		return SurvivalController.emit_result(inv, false, "No untreated water in canteen to purify.", ItemRegistry.get_sfx("purification_tabs", "fail"))
	inv.purification_tabs -= 1
	var treated: float = minf(inv.raw_water_liters, 2.0)
	inv.raw_water_liters = maxf(0.0, inv.raw_water_liters - treated)
	inv.clean_water_liters = minf(5.0, inv.clean_water_liters + treated)
	return SurvivalController.emit_result(inv, true, "Purified %.1fL water with tablet (%d tabs left)." % [treated, inv.purification_tabs], ItemRegistry.get_sfx("purification_tabs", "use"))


static func purify_with_filter(inv: SurvivalInventory) -> bool:
	if not inv.has_water_filter:
		return SurvivalController.emit_result(inv, false, "No Backcountry Pump Filter in pack.", ItemRegistry.get_sfx("water_filter", "fail"))
	if inv.water_filter_uses <= 0:
		return SurvivalController.emit_result(inv, false, "Water Filter cartridge clogged - scavenge a fresh filter.", ItemRegistry.get_sfx("water_filter", "fail"))
	if inv.raw_water_liters <= 0.05:
		return SurvivalController.emit_result(inv, false, "No untreated water to pump-filter.", ItemRegistry.get_sfx("water_filter", "fail"))
	var treated: float = minf(inv.raw_water_liters, 1.0)
	inv.raw_water_liters = maxf(0.0, inv.raw_water_liters - treated)
	inv.clean_water_liters = minf(5.0, inv.clean_water_liters + treated)
	inv.water_filter_uses = max(0, inv.water_filter_uses - 1)
	return SurvivalController.emit_result(inv, true, "Pump-filtered %.1fL clean water (%dL cartridge life left)." % [treated, inv.water_filter_uses], ItemRegistry.get_sfx("water_filter", "use"))


static func refill_raw_creek_water(inv: SurvivalInventory) -> bool:
	if inv.clean_water_liters + inv.raw_water_liters >= 4.95:
		return SurvivalController.emit_result(inv, false, "Water canteen is already full (5.0L).", ItemRegistry.get_sfx("canteen", "fail"))
	var space: float = 5.0 - (inv.clean_water_liters + inv.raw_water_liters)
	var added: float = minf(2.0, space)
	inv.raw_water_liters += added
	return SurvivalController.emit_result(inv, true, "Collected %.1fL untreated creek water (boil at stove)." % added, ItemRegistry.get_sfx("canteen", "pickup"))


static func boil_raw_water(inv: SurvivalInventory) -> bool:
	if inv.raw_water_liters <= 0.05:
		return false
	var boiled: float = inv.raw_water_liters
	inv.clean_water_liters = minf(5.0, inv.clean_water_liters + boiled)
	inv.raw_water_liters = 0.0
	return SurvivalController.emit_result(inv, true, "Boiled %.1fL creek water clean over stove." % boiled, ItemRegistry.get_sfx("canteen", "use"))
