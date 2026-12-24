class_name InventoryDrops
extends RefCounted

# Handles dropping individual consumable/salvage items and setting down or
# re-shouldering the rucksack and duffel bags while preserving stashed items.


static func drop_item(inv: SurvivalInventory, item_id: String) -> Dictionary:
	match item_id:
		"ration":
			if inv.rations <= 0:
				SurvivalController.emit_result(inv, false, "No rations to drop.", ItemRegistry.get_sfx("ration", "fail"))
				return {}
			inv.rations -= 1
			SurvivalController.emit_result(inv, true, "Dropped 1 Field Ration.", "pickup")
			return {"item_id": "ration", "qty": 1.0}
		"medkit":
			if inv.medkits <= 0:
				SurvivalController.emit_result(inv, false, "No medkits to drop.", ItemRegistry.get_sfx("medkit", "fail"))
				return {}
			inv.medkits -= 1
			SurvivalController.emit_result(inv, true, "Dropped 1 Trauma Medkit.", "pickup")
			return {"item_id": "medkit", "qty": 1.0}
		"battery":
			if inv.batteries <= 0:
				SurvivalController.emit_result(inv, false, "No spare batteries to drop.", ItemRegistry.get_sfx("battery", "fail"))
				return {}
			inv.batteries -= 1
			SurvivalController.emit_result(inv, true, "Dropped 1 Spare 6V Battery.", "pickup")
			return {"item_id": "battery", "qty": 1.0}
		"flare":
			if inv.road_flares <= 0:
				SurvivalController.emit_result(inv, false, "No road flares to drop.", ItemRegistry.get_sfx("flare", "fail"))
				return {}
			inv.road_flares -= 1
			SurvivalController.emit_result(inv, true, "Dropped 1 Road Flare.", "pickup")
			return {"item_id": "flare", "qty": 1.0}
		"diesel":
			if inv.diesel_liters < 1.0:
				SurvivalController.emit_result(inv, false, "No diesel carried to drop.", ItemRegistry.get_sfx("diesel", "fail"))
				return {}
			var drop_l: float = minf(5.0, inv.diesel_liters)
			inv.diesel_liters = maxf(0.0, inv.diesel_liters - drop_l)
			SurvivalController.emit_result(inv, true, "Set down %.0fL Diesel Can." % drop_l, "pickup")
			return {"item_id": "diesel", "qty": drop_l}
		"spark_plug":
			if inv.spark_plugs <= 0:
				SurvivalController.emit_result(inv, false, "No spark plugs to drop.", ItemRegistry.get_sfx("spark_plug", "fail"))
				return {}
			inv.spark_plugs -= 1
			SurvivalController.emit_result(inv, true, "Dropped 1 Spare Spark Plug.", "ui_drop")
			return {"item_id": "spark_plug", "qty": 1.0}
		"repair_kit":
			if inv.repair_kits <= 0:
				SurvivalController.emit_result(inv, false, "No Repair Kits to drop.", ItemRegistry.get_sfx("repair_kit", "fail"))
				return {}
			inv.repair_kits -= 1
			SurvivalController.emit_result(inv, true, "Dropped 1 Field Patch Kit.", "ui_drop")
			return {"item_id": "repair_kit", "qty": 1.0}

	var spec: Dictionary = ItemRegistry.get_spec(item_id)
	if not bool(spec.get("droppable", true)):
		SurvivalController.emit_result(inv, false, "%s is essential Forestry gear and cannot be dropped." % ItemRegistry.get_display_name(item_id), "ui_error")
	else:
		SurvivalController.emit_result(inv, false, "Cannot drop %s individually here." % ItemRegistry.get_display_name(item_id), "ui_error")
	return {}


static func drop_bag(inv: SurvivalInventory, kind: String) -> bool:
	if kind == "rucksack" and inv.has_rucksack:
		inv.has_rucksack = false
		var orig_rations: int = inv.rations
		var orig_batteries: int = inv.batteries
		var orig_diesel: float = inv.diesel_liters
		inv.rations = mini(inv.rations, 1)
		inv.batteries = mini(inv.batteries, 1)
		inv.diesel_liters = 0.0
		inv.stash_bag_contents("rucksack", {
			"rations": orig_rations - inv.rations,
			"diesel": orig_diesel,
			"batteries": orig_batteries - inv.batteries,
		})
		return SurvivalController.emit_result(inv, true, "Set down Large Rucksack (%.1f kg lighter)." % (InventoryCapacity.get_max_carry_weight_kg(inv) * 0.25), "ui_drop")
	elif kind == "duffel" and inv.has_duffel:
		inv.has_duffel = false
		var stashed_flares: int = maxi(0, inv.road_flares - 1)
		var stashed_plugs: int = inv.spark_plugs
		inv.road_flares = mini(inv.road_flares, 1)
		inv.spark_plugs = 0
		inv.stash_bag_contents("duffel", {
			"flares": stashed_flares,
			"spark_plugs": stashed_plugs,
		})
		return SurvivalController.emit_result(inv, true, "Set down Duffel Bag (hands free for USGS Map [M]).", "ui_drop")
	return false


static func pickup_bag(inv: SurvivalInventory, kind: String) -> bool:
	if kind == "rucksack" and not inv.has_rucksack:
		inv.has_rucksack = true
		var stashed: Dictionary = inv.take_bag_contents("rucksack")
		inv.rations += int(stashed.get("rations", 0))
		inv.batteries += int(stashed.get("batteries", 0))
		inv.diesel_liters += float(stashed.get("diesel", 0.0))
		return SurvivalController.emit_result(inv, true, "Shouldered Large Rucksack.", "pickup")
	elif kind == "duffel" and not inv.has_duffel:
		inv.has_duffel = true
		var stashed: Dictionary = inv.take_bag_contents("duffel")
		inv.road_flares += int(stashed.get("flares", 0))
		inv.spark_plugs += int(stashed.get("spark_plugs", 0))
		return SurvivalController.emit_result(inv, true, "Picked up Gear Duffel Bag.", "pickup")
	return false
