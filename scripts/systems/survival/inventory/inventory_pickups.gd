class_name InventoryPickups
extends RefCounted

# Validates pickup capacity limits and applies scavenged loot grants to inventory.


static func can_accept_pickup(inv: SurvivalInventory, loot_kind: String, qty_override: float = -1.0) -> Dictionary:
	if ItemRegistry.is_clothing(loot_kind):
		return {"ok": true, "reason": ""}
	var norm_id: String = loot_kind
	var add_qty: float = qty_override
	match loot_kind:
		"compass":
			if inv.has_compass:
				return {"ok": false, "reason": "Already carrying a Lensatic Compass."}
			return {"ok": true, "reason": ""}
		"medkit":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(inv.medkits) + add_qty > ItemRegistry.get_max_qty("medkit"):
				return {"ok": false, "reason": "Medkit pouch full (max %.0f)." % ItemRegistry.get_max_qty("medkit")}
		"diesel":
			add_qty = 5.0 if add_qty <= 0.0 else add_qty
			if not inv.has_rucksack:
				return {"ok": false, "reason": "Need Rucksack [G] to carry diesel cans."}
			if inv.diesel_liters + add_qty > ItemRegistry.get_max_qty("diesel"):
				return {"ok": false, "reason": "Diesel capacity full (max %.0fL)." % ItemRegistry.get_max_qty("diesel")}
		"spark_plug":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(inv.spark_plugs) + add_qty > ItemRegistry.get_max_qty("spark_plug"):
				return {"ok": false, "reason": "Spark plug pouch full."}
		"ration":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(inv.rations) + add_qty > ItemRegistry.get_max_qty("ration"):
				return {"ok": false, "reason": "Ration compartment full."}
		"battery":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(inv.batteries) + add_qty > ItemRegistry.get_max_qty("battery"):
				return {"ok": false, "reason": "Battery pouch full."}
		"flare":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(inv.road_flares) + add_qty > ItemRegistry.get_max_qty("flare"):
				return {"ok": false, "reason": "Flare sleeve full."}
		"repair_kit":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(inv.repair_kits) + add_qty > ItemRegistry.get_max_qty("repair_kit"):
				return {"ok": false, "reason": "Repair kits full."}
		"canned_stew":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(inv.canned_stew) + add_qty > ItemRegistry.get_max_qty("canned_stew"):
				return {"ok": false, "reason": "No room for more Canned Stew."}
		"trail_mix":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(inv.trail_mix) + add_qty > ItemRegistry.get_max_qty("trail_mix"):
				return {"ok": false, "reason": "Trail Mix pocket full."}
		"alpine_meal":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(inv.alpine_meals) + add_qty > ItemRegistry.get_max_qty("alpine_meal"):
				return {"ok": false, "reason": "Alpine Meal pouch full."}
		"purification_tabs":
			add_qty = 4.0 if add_qty <= 0.0 else add_qty
			if float(inv.purification_tabs) + add_qty > ItemRegistry.get_max_qty("purification_tabs"):
				return {"ok": false, "reason": "Purification tablets full."}
		"water_filter":
			return {"ok": true, "reason": ""}
		"camp_stove":
			return {"ok": true, "reason": ""}
		"stove_fuel":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if ceil(float(inv.stove_fuel_burns) / 4.0) + add_qty > ItemRegistry.get_max_qty("stove_fuel"):
				return {"ok": false, "reason": "Fuel canister pouch full."}
		"bandage":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(inv.bandages) + add_qty > ItemRegistry.get_max_qty("bandage"):
				return {"ok": false, "reason": "Bandage pouch full."}
		"splint":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(inv.splints) + add_qty > ItemRegistry.get_max_qty("splint"):
				return {"ok": false, "reason": "Splint compartment full."}
		"antibiotics":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(inv.antibiotics) + add_qty > ItemRegistry.get_max_qty("antibiotics"):
				return {"ok": false, "reason": "Antibiotics bottle full."}
		"electrolytes":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(inv.electrolytes) + add_qty > ItemRegistry.get_max_qty("electrolytes"):
				return {"ok": false, "reason": "Electrolyte packets full."}
		"hand_warmer":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(inv.hand_warmers) + add_qty > ItemRegistry.get_max_qty("hand_warmer"):
				return {"ok": false, "reason": "Hand warmer pocket full."}
		"bivvy_sack":
			return {"ok": true, "reason": ""}
		"sleeping_bag":
			return {"ok": true, "reason": ""}

	var total_kg: float = InventoryCapacity.get_total_weight_kg(inv)
	var max_kg: float = InventoryCapacity.get_max_carry_weight_kg(inv)
	var add_kg: float = ItemRegistry.get_unit_weight(norm_id) * maxf(1.0, add_qty)
	if total_kg + add_kg > max_kg + 2.5:
		return {"ok": false, "reason": "Too heavy (%.1f / %.1f kg) - drop items or shoulder pack." % [total_kg, max_kg]}
	return {"ok": true, "reason": ""}


static func grant_pickup(inv: SurvivalInventory, loot_kind: String, qty_override: float = -1.0) -> String:
	if ItemRegistry.is_clothing(loot_kind):
		var gmsg: String = EquipmentManager.grant_gear(inv, loot_kind, 92.0)
		SurvivalController.emit_result(inv, true, gmsg, "pickup")
		return gmsg
	if loot_kind == "repair_kit":
		inv.repair_kits += 1
		SurvivalController.emit_result(inv, true, "+1 Field Repair Kit", "pickup")
		return "+1 Field Repair Kit"
	if loot_kind == "canned_stew":
		inv.canned_stew += 1
		SurvivalController.emit_result(inv, true, "+1 Hearty Camp Stew", "pickup")
		return "+1 Hearty Camp Stew"
	if loot_kind == "trail_mix":
		inv.trail_mix += 2
		SurvivalController.emit_result(inv, true, "+2 Pemmican & Trail Mix", "pickup")
		return "+2 Pemmican & Trail Mix"
	if loot_kind == "alpine_meal":
		inv.alpine_meals += 1
		SurvivalController.emit_result(inv, true, "+1 Freeze-Dried Alpine Meal", "pickup")
		return "+1 Freeze-Dried Alpine Meal"
	if loot_kind == "purification_tabs":
		inv.purification_tabs = mini(24, inv.purification_tabs + 4)
		SurvivalController.emit_result(inv, true, "+4 Iodine Purification Tablets", "pickup")
		return "+4 Iodine Purification Tablets"
	if loot_kind == "water_filter":
		inv.has_water_filter = true
		inv.water_filter_uses = 15
		SurvivalController.emit_result(inv, true, "Equipped Backcountry Pump Filter (15L cartridge)", "pickup")
		return "Backcountry Pump Filter (15L)"
	if loot_kind == "camp_stove":
		inv.has_camp_stove = true
		inv.stove_fuel_burns = mini(32, inv.stove_fuel_burns + 4)
		SurvivalController.emit_result(inv, true, "Picked up Pocket Camp Stove (+4 fuel burns)", "pickup")
		return "Pocket Camp Stove (+4 burns)"
	if loot_kind == "stove_fuel":
		inv.stove_fuel_burns = mini(32, inv.stove_fuel_burns + 4)
		SurvivalController.emit_result(inv, true, "+1 Isobutane Fuel Canister (+4 burns)", "pickup")
		return "+1 Isobutane Fuel Canister"
	if loot_kind == "bandage":
		inv.bandages = mini(12, inv.bandages + 2)
		SurvivalController.emit_result(inv, true, "+2 Hemostatic Field Bandages", "pickup")
		return "+2 Hemostatic Field Bandages"
	if loot_kind == "splint":
		inv.splints = mini(4, inv.splints + 1)
		SurvivalController.emit_result(inv, true, "+1 SAM Malleable Ankle Splint", "pickup")
		return "+1 SAM Ankle Splint"
	if loot_kind == "antibiotics":
		inv.antibiotics = mini(8, inv.antibiotics + 2)
		SurvivalController.emit_result(inv, true, "+2 Antibiotics & Charcoal Tabs", "pickup")
		return "+2 Antibiotics & Charcoal Tabs"
	if loot_kind == "electrolytes":
		inv.electrolytes = mini(10, inv.electrolytes + 2)
		SurvivalController.emit_result(inv, true, "+2 Electrolytes & Painkillers", "pickup")
		return "+2 Electrolytes & Painkillers"
	if loot_kind == "hand_warmer":
		inv.hand_warmers = mini(10, inv.hand_warmers + 2)
		SurvivalController.emit_result(inv, true, "+2 Chemical Hand Warmers", "pickup")
		return "+2 Chemical Hand Warmers"
	if loot_kind == "bivvy_sack":
		inv.has_bivvy_sack = true
		SurvivalController.emit_result(inv, true, "Packed Emergency Thermal Bivvy Sack (rest outdoors in [Tab])", "pickup")
		return "Emergency Thermal Bivvy Sack"
	if loot_kind == "sleeping_bag":
		inv.has_sleeping_bag = true
		SurvivalController.emit_result(inv, true, "Strapped 4-Season -20C Alpine Sleeping Bag to pack", "pickup")
		return "4-Season Alpine Sleeping Bag"

	var chk: Dictionary = can_accept_pickup(inv, loot_kind, qty_override)
	if not bool(chk.get("ok", true)):
		SurvivalController.emit_result(inv, false, String(chk.get("reason", "Cannot carry more.")), ItemRegistry.get_sfx(loot_kind, "fail"))
		return ""

	var msg: String = ""
	match loot_kind:
		"compass":
			inv.has_compass = true
			msg = "Recovered Lensatic Compass! Press [B] to check bearing."
		"medkit":
			var q: int = 1 if qty_override <= 0.0 else int(qty_override)
			inv.medkits += q
			msg = "Recovered %d Trauma Medkit%s." % [q, "s" if q > 1 else ""]
		"diesel":
			var qd: float = 5.0 if qty_override <= 0.0 else qty_override
			inv.diesel_liters += qd
			msg = "Filled %.0fL Diesel Can (%.0fL total)." % [qd, inv.diesel_liters]
		"spark_plug":
			var qp: int = 1 if qty_override <= 0.0 else int(qty_override)
			inv.spark_plugs += qp
			msg = "Found %d Spare Spark Plug%s." % [qp, "s" if qp > 1 else ""]
		"ration":
			var qr: int = 2 if qty_override <= 0.0 else int(qty_override)
			inv.rations += qr
			msg = "Salvaged %d Field Ration%s." % [qr, "s" if qr > 1 else ""]
		"battery":
			var qb: int = 1 if qty_override <= 0.0 else int(qty_override)
			inv.batteries += qb
			msg = "Found %d Heavy 6V Flashlight Cell%s." % [qb, "s" if qb > 1 else ""]
		"flare":
			var qf: int = 2 if qty_override <= 0.0 else int(qty_override)
			inv.road_flares += qf
			msg = "Recovered %d Magnesium Road Flare%s." % [qf, "s" if qf > 1 else ""]

	if msg != "":
		inv.vitals_changed.emit()
		inv.item_action_sfx.emit(ItemRegistry.get_sfx(loot_kind, "pickup"), true)
	return msg
