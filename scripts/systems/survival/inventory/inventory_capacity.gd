class_name InventoryCapacity
extends RefCounted

# Computes carried weight, maximum carry capacity across coat/rucksack/duffel,
# overload state, and one-handed carry restrictions.


static func get_max_carry_weight_kg(inv: SurvivalInventory) -> float:
	var cap: float = SurvivalInventory.BASE_COAT_CAP_KG
	if inv.has_rucksack:
		cap += SurvivalInventory.RUCKSACK_CAP_KG
	if inv.has_duffel:
		cap += SurvivalInventory.DUFFEL_CAP_KG
	return cap


static func get_total_weight_kg(inv: SurvivalInventory) -> float:
	var gear_kg: float = 0.0
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		var gid: String = String(inv.equipped_gear.get(slot_name, ""))
		if gid != "":
			gear_kg += ItemRegistry.get_unit_weight(gid) * 0.55
	var kg: float = (
		gear_kg
		+ float(inv.repair_kits) * ItemRegistry.get_unit_weight("repair_kit")
		+ ItemRegistry.get_unit_weight("flashlight")
		+ ItemRegistry.get_unit_weight("knife")
		+ ItemRegistry.get_unit_weight("radio")
		+ ItemRegistry.get_unit_weight("usgs_map")
		+ ItemRegistry.get_unit_weight("logbook")
	)
	if inv.has_compass:
		kg += ItemRegistry.get_unit_weight("compass")
	if inv.has_pistol:
		kg += ItemRegistry.get_unit_weight("pistol")
	if inv.has_rifle:
		kg += ItemRegistry.get_unit_weight("rifle")
	if inv.has_rucksack:
		kg += (
			ItemRegistry.get_unit_weight("rucksack")
			+ float(inv.rations) * ItemRegistry.get_unit_weight("ration")
			+ float(inv.canned_stew) * ItemRegistry.get_unit_weight("canned_stew")
			+ float(inv.trail_mix) * ItemRegistry.get_unit_weight("trail_mix")
			+ float(inv.alpine_meals) * ItemRegistry.get_unit_weight("alpine_meal")
			+ float(inv.purification_tabs) * ItemRegistry.get_unit_weight("purification_tabs")
			+ (ItemRegistry.get_unit_weight("water_filter") if inv.has_water_filter else 0.0)
			+ (ItemRegistry.get_unit_weight("camp_stove") if inv.has_camp_stove else 0.0)
			+ (ItemRegistry.get_unit_weight("bivvy_sack") if inv.has_bivvy_sack else 0.0)
			+ (ItemRegistry.get_unit_weight("sleeping_bag") if inv.has_sleeping_bag else 0.0)
			+ ceil(float(inv.stove_fuel_burns) / 4.0) * ItemRegistry.get_unit_weight("stove_fuel")
			+ (inv.clean_water_liters + inv.raw_water_liters) * ItemRegistry.get_unit_weight("canteen")
			+ float(inv.medkits) * ItemRegistry.get_unit_weight("medkit")
			+ float(inv.bandages) * ItemRegistry.get_unit_weight("bandage")
			+ float(inv.splints) * ItemRegistry.get_unit_weight("splint")
			+ float(inv.antibiotics) * ItemRegistry.get_unit_weight("antibiotics")
			+ float(inv.electrolytes) * ItemRegistry.get_unit_weight("electrolytes")
			+ float(inv.hand_warmers) * ItemRegistry.get_unit_weight("hand_warmer")
			+ float(inv.batteries) * ItemRegistry.get_unit_weight("battery")
			+ inv.diesel_liters * ItemRegistry.get_unit_weight("diesel")
		)
	else:
		kg += float(inv.rations) * ItemRegistry.get_unit_weight("ration") + float(inv.batteries) * ItemRegistry.get_unit_weight("battery")
	if inv.has_duffel:
		kg += (
			ItemRegistry.get_unit_weight("duffel")
			+ ItemRegistry.get_unit_weight("mechanic_tools")
			+ float(inv.road_flares) * ItemRegistry.get_unit_weight("flare")
			+ float(inv.spark_plugs) * ItemRegistry.get_unit_weight("spark_plug")
		)
	else:
		kg += float(inv.road_flares) * ItemRegistry.get_unit_weight("flare")
	return kg


static func is_overloaded(inv: SurvivalInventory) -> bool:
	return get_total_weight_kg(inv) > get_max_carry_weight_kg(inv) * 0.78


static func is_one_handed_restricted(inv: SurvivalInventory) -> bool:
	return inv.has_duffel
