class_name InventoryManager
extends RefCounted

# Read-only item availability checks and formatted inspection text.


static func has_item_available(inv: SurvivalInventory, item_id: String) -> bool:
	match item_id:
		"flashlight": return true
		"ration": return inv.rations > 0
		"water", "canteen": return (inv.clean_water_liters + inv.raw_water_liters) > 0.05
		"medkit": return inv.medkits > 0
		"battery": return inv.batteries > 0
		"flare": return inv.road_flares > 0
		"compass": return inv.has_compass
		"radio": return inv.has_radio
		"knife": return inv.has_utility_knife
		"pistol": return inv.has_pistol
		"rifle": return inv.has_rifle
		"ammo_9mm": return inv.ammo_9mm > 0
		"ammo_762": return inv.ammo_762 > 0
		"tools", "mechanic_tools": return inv.has_mechanic_tools
		"diesel": return inv.diesel_liters > 0.1
		"repair_kit": return inv.repair_kits > 0
		"canned_stew": return inv.canned_stew > 0
		"trail_mix": return inv.trail_mix > 0
		"alpine_meal": return inv.alpine_meals > 0
		"purification_tabs": return inv.purification_tabs > 0
		"water_filter": return inv.has_water_filter and inv.water_filter_uses > 0
		"camp_stove": return inv.has_camp_stove and inv.stove_fuel_burns > 0
		"stove_fuel": return inv.stove_fuel_burns > 0
		"bandage": return inv.bandages > 0
		"splint": return inv.splints > 0
		"antibiotics": return inv.antibiotics > 0
		"electrolytes": return inv.electrolytes > 0
		"hand_warmer": return inv.hand_warmers > 0
		"bivvy_sack": return inv.has_bivvy_sack
		"sleeping_bag": return inv.has_sleeping_bag
		"usgs_map": return inv.has_usgs_map
		"logbook": return inv.has_logbook
	return false


static func examine_item(item_id: String) -> String:
	var base: String = ItemRegistry.get_examine_text(item_id)
	var wt: float = ItemRegistry.get_unit_weight(item_id)
	return "%s  [%.2f kg]" % [base, wt]
