class_name EquipmentRepairs
extends RefCounted

# Handles field repair kit application for specific slots or the most worn item.


static func repair_gear_slot(inv: SurvivalInventory, slot_name: String) -> bool:
	if inv.repair_kits <= 0:
		return SurvivalController.emit_result(inv, false, "No Field Repair Kits remaining.", "compass_click")
	var gid: String = String(inv.equipped_gear.get(slot_name, ""))
	if gid == "" or not inv.owned_gear.has(gid):
		return SurvivalController.emit_result(inv, false, "Nothing equipped in that slot.", "compass_click")
	var st: Dictionary = inv.owned_gear[gid]
	var cond: float = float(st.get("condition", 100.0))
	if cond >= 98.0:
		return SurvivalController.emit_result(inv, false, "%s is already in prime condition." % ItemRegistry.get_display_name(gid), "compass_click")
	inv.repair_kits -= 1
	st["condition"] = minf(100.0, cond + 35.0)
	inv.owned_gear[gid] = st
	ClothingCondition.sync_legacy_stats(inv)
	inv.clothing_changed.emit()
	return SurvivalController.emit_result(inv, true, "Patched %s (+35%% condition)." % ItemRegistry.get_display_name(gid), "pickup")


static func repair_most_worn_gear(inv: SurvivalInventory) -> bool:
	var worst_slot: String = ""
	var worst_cond: float = 98.0
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		var gid: String = String(inv.equipped_gear.get(slot_name, ""))
		if gid == "" or not inv.owned_gear.has(gid):
			continue
		var c: float = float(inv.owned_gear[gid].get("condition", 100.0))
		if c < worst_cond:
			worst_cond = c
			worst_slot = slot_name
	if worst_slot == "":
		return SurvivalController.emit_result(inv, false, "All equipped gear is already in good condition.", "compass_click")
	return repair_gear_slot(inv, worst_slot)
