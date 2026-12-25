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
		"pistol":
			return {"ok": true, "reason": ""}
		"rifle":
			return {"ok": true, "reason": ""}
		"ammo_9mm":
			add_qty = 12.0 if add_qty <= 0.0 else add_qty
			if float(inv.ammo_9mm) >= ItemRegistry.get_max_qty("ammo_9mm"):
				return {"ok": false, "reason": "9mm ammo pouch full."}
		"ammo_762":
			add_qty = 5.0 if add_qty <= 0.0 else add_qty
			if float(inv.ammo_762) >= ItemRegistry.get_max_qty("ammo_762"):
				return {"ok": false, "reason": "7.62mm ammo pouch full."}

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

	var chk: Dictionary = can_accept_pickup(inv, loot_kind, qty_override)
	if not bool(chk.get("ok", true)):
		SurvivalController.emit_result(inv, false, String(chk.get("reason", "Cannot carry more.")), ItemRegistry.get_sfx(loot_kind, "fail"))
		return ""

	var q_int: int = 0 if qty_override <= 0.0 else maxi(1, int(round(qty_override)))
	var msg: String = ""
	match loot_kind:
		"repair_kit":
			var q: int = 1 if q_int == 0 else q_int
			inv.repair_kits += q
			msg = "+%d Field Repair Kit%s" % [q, "s" if q > 1 else ""]
		"canned_stew":
			var q: int = 1 if q_int == 0 else q_int
			inv.canned_stew += q
			msg = "+%d Hearty Camp Stew" % q
		"trail_mix":
			var q: int = 2 if q_int == 0 else q_int
			inv.trail_mix += q
			msg = "+%d Pemmican & Trail Mix" % q
		"alpine_meal":
			var q: int = 1 if q_int == 0 else q_int
			inv.alpine_meals += q
			msg = "+%d Freeze-Dried Alpine Meal%s" % [q, "s" if q > 1 else ""]
		"purification_tabs":
			var q: int = 4 if q_int == 0 else q_int
			inv.purification_tabs = mini(24, inv.purification_tabs + q)
			msg = "+%d Iodine Purification Tablets" % q
		"water_filter":
			inv.has_water_filter = true
			inv.water_filter_uses = 15
			msg = "Equipped Backcountry Pump Filter (15L cartridge)"
		"camp_stove":
			inv.has_camp_stove = true
			inv.stove_fuel_burns = mini(32, inv.stove_fuel_burns + 4)
			msg = "Picked up Pocket Camp Stove (+4 fuel burns)"
		"stove_fuel":
			var q: int = 1 if q_int == 0 else q_int
			inv.stove_fuel_burns = mini(32, inv.stove_fuel_burns + q * 4)
			msg = "+%d Isobutane Fuel Canister%s (+%d burns)" % [q, "s" if q > 1 else "", q * 4]
		"bandage":
			var q: int = 2 if q_int == 0 else q_int
			inv.bandages = mini(12, inv.bandages + q)
			msg = "+%d Hemostatic Field Bandage%s" % [q, "s" if q > 1 else ""]
		"splint":
			var q: int = 1 if q_int == 0 else q_int
			inv.splints = mini(4, inv.splints + q)
			msg = "+%d SAM Malleable Ankle Splint%s" % [q, "s" if q > 1 else ""]
		"antibiotics":
			var q: int = 2 if q_int == 0 else q_int
			inv.antibiotics = mini(8, inv.antibiotics + q)
			msg = "+%d Antibiotics & Charcoal Tabs" % q
		"electrolytes":
			var q: int = 2 if q_int == 0 else q_int
			inv.electrolytes = mini(10, inv.electrolytes + q)
			msg = "+%d Electrolytes & Painkillers" % q
		"hand_warmer":
			var q: int = 2 if q_int == 0 else q_int
			inv.hand_warmers = mini(10, inv.hand_warmers + q)
			msg = "+%d Chemical Hand Warmer%s" % [q, "s" if q > 1 else ""]
		"bivvy_sack":
			inv.has_bivvy_sack = true
			msg = "Packed Emergency Thermal Bivvy Sack (rest outdoors in [Tab])"
		"sleeping_bag":
			inv.has_sleeping_bag = true
			msg = "Strapped 4-Season -20C Alpine Sleeping Bag to pack"
		"compass":
			inv.has_compass = true
			msg = "Upgraded to Lensatic Field Compass — true damped bearing!"
		"medkit":
			var q: int = 1 if q_int == 0 else q_int
			inv.medkits += q
			msg = "Recovered %d Trauma Medkit%s." % [q, "s" if q > 1 else ""]
		"diesel":
			var qd: float = 5.0 if qty_override <= 0.0 else qty_override
			inv.diesel_liters += qd
			msg = "Filled %.0fL Diesel Can (%.0fL total)." % [qd, inv.diesel_liters]
		"spark_plug":
			var qp: int = 1 if q_int == 0 else q_int
			inv.spark_plugs += qp
			msg = "Found %d Spare Spark Plug%s." % [qp, "s" if qp > 1 else ""]
		"ration":
			var qr: int = 2 if q_int == 0 else q_int
			inv.rations += qr
			msg = "Salvaged %d Field Ration%s." % [qr, "s" if qr > 1 else ""]
		"battery":
			var qb: int = 1 if q_int == 0 else q_int
			inv.batteries += qb
			msg = "Found %d Heavy 6V Flashlight Cell%s." % [qb, "s" if qb > 1 else ""]
		"flare":
			var qf: int = 2 if q_int == 0 else q_int
			inv.road_flares += qf
			msg = "Recovered %d Magnesium Road Flare%s." % [qf, "s" if qf > 1 else ""]
		"pistol":
			var had_p: bool = inv.has_pistol
			inv.has_pistol = true
			inv.ammo_9mm = mini(120, inv.ammo_9mm + (12 if had_p else 12))
			msg = "Recovered 9mm Service Pistol (+12 rds)." if not had_p else "Stripped +12 9mm rounds from spare pistol."
		"rifle":
			var had_r: bool = inv.has_rifle
			inv.has_rifle = true
			inv.ammo_762 = mini(60, inv.ammo_762 + 5)
			if not had_r and inv.quick_slots.size() > 2 and inv.quick_slots[2] == "ration":
				inv.quick_slots[2] = "rifle"
				inv.hotbar_changed.emit()
			msg = "Recovered 7.62mm Bolt-Action Rifle (+5 rds)." if not had_r else "Stripped +5 7.62mm rounds from spare rifle."
		"ammo_9mm":
			var q9: int = 12 if q_int == 0 else q_int
			inv.ammo_9mm = mini(120, inv.ammo_9mm + q9)
			msg = "+%d 9mm Parabellum rounds (%d reserve)." % [q9, inv.ammo_9mm]
		"ammo_762":
			var q7: int = 5 if q_int == 0 else q_int
			inv.ammo_762 = mini(60, inv.ammo_762 + q7)
			msg = "+%d 7.62mm Rifle cartridges (%d reserve)." % [q7, inv.ammo_762]

	if msg != "":
		SurvivalController.emit_result(inv, true, msg, ItemRegistry.get_sfx(loot_kind, "pickup"))
	return msg
