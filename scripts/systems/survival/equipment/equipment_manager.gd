class_name EquipmentManager
extends RefCounted

# Handles starting apparel grants, slot ownership queries, equipping,
# slot cycling, and upgrading/stowing scavenged clothing items.


static func init_starting_gear(inv: SurvivalInventory) -> void:
	inv.owned_gear.clear()
	var starter_ids: Array[String] = [
		"knit_beanie", "coat", "flannel_shirt", "field_trousers", "work_gloves", "hiking_boots",
		"storm_shell",
	]
	for gid in starter_ids:
		inv.owned_gear[gid] = {"condition": 100.0, "wetness": 0.0}
	ClothingCondition.sync_legacy_stats(inv)


static func get_owned_gear_for_slot(inv: SurvivalInventory, slot_name: String) -> Array[String]:
	var out: Array[String] = []
	for gid in ItemRegistry.get_gear_ids_for_slot(slot_name):
		if inv.owned_gear.has(gid):
			out.append(gid)
	return out


static func equip_gear_item(inv: SurvivalInventory, item_id: String) -> bool:
	if item_id == "":
		return false
	if not ItemRegistry.is_clothing(item_id):
		return SurvivalController.emit_result(inv, false, "Not wearable equipment.", "compass_click")
	if not inv.owned_gear.has(item_id):
		return SurvivalController.emit_result(inv, false, "You do not own %s." % ItemRegistry.get_display_name(item_id), "compass_click")
	var gs: Dictionary = ItemRegistry.get_gear_spec(item_id)
	var slot_name: String = String(gs.get("slot", ""))
	if slot_name == "":
		return false
	inv.equipped_gear[slot_name] = item_id
	ClothingCondition.sync_legacy_stats(inv)
	inv.clothing_changed.emit()
	return SurvivalController.emit_result(inv, true, "Equipped %s (%s)." % [ItemRegistry.get_display_name(item_id), String(gs.get("tier", ""))], "pickup")


static func cycle_gear_slot(inv: SurvivalInventory, slot_name: String) -> bool:
	var owned: Array[String] = get_owned_gear_for_slot(inv, slot_name)
	if slot_name == "accessory":
		if owned.is_empty():
			return SurvivalController.emit_result(inv, false, "No peak attachments scavenged yet (Gaiters / Crampons).", "compass_click")
		var cur_a: String = String(inv.equipped_gear.get("accessory", ""))
		var opts: Array[String] = [""]
		opts.append_array(owned)
		var idx_a: int = opts.find(cur_a)
		var next_a: String = opts[(idx_a + 1) % opts.size()]
		inv.equipped_gear["accessory"] = next_a
		ClothingCondition.sync_legacy_stats(inv)
		inv.clothing_changed.emit()
		if next_a == "":
			return SurvivalController.emit_result(inv, true, "Stowed peak attachment.", "pickup")
		return SurvivalController.emit_result(inv, true, "Attached %s." % ItemRegistry.get_display_name(next_a), "pickup")
	if owned.size() <= 1:
		return SurvivalController.emit_result(inv, false, "No spare %s gear in pack." % String(ItemRegistry.GEAR_SLOT_LABELS.get(slot_name, slot_name)), "compass_click")
	var cur: String = String(inv.equipped_gear.get(slot_name, ""))
	var idx: int = owned.find(cur)
	var next_id: String = owned[(idx + 1) % owned.size()]
	return equip_gear_item(inv, next_id)


static func grant_gear(inv: SurvivalInventory, item_id: String, condition: float = 92.0) -> String:
	if not ItemRegistry.is_clothing(item_id):
		return ""
	var gs: Dictionary = ItemRegistry.get_gear_spec(item_id)
	var dname: String = ItemRegistry.get_display_name(item_id)
	if inv.owned_gear.has(item_id):
		var cur_c: float = float(inv.owned_gear[item_id].get("condition", 100.0))
		if condition > cur_c:
			inv.owned_gear[item_id]["condition"] = condition
			ClothingCondition.sync_legacy_stats(inv)
			inv.clothing_changed.emit()
			return "Replaced %s with better condition (%.0f%%)" % [dname, condition]
		return "Already own %s" % dname
	inv.owned_gear[item_id] = {"condition": clampf(condition, 30.0, 100.0), "wetness": 0.0}
	var slot_name: String = String(gs.get("slot", ""))
	var cur_eq: String = String(inv.equipped_gear.get(slot_name, ""))
	var cur_warmth: float = float(ItemRegistry.get_gear_spec(cur_eq).get("warmth_c", -1.0)) if cur_eq != "" else -1.0
	var new_warmth: float = float(gs.get("warmth_c", 0.0))
	if cur_eq == "" or new_warmth > cur_warmth:
		inv.equipped_gear[slot_name] = item_id
		ClothingCondition.sync_legacy_stats(inv)
		inv.clothing_changed.emit()
		return "Picked up & equipped %s (%s)" % [dname, String(gs.get("tier", ""))]
	inv.clothing_changed.emit()
	return "Stowed %s in pack (swap in [Tab] Gear)" % dname
