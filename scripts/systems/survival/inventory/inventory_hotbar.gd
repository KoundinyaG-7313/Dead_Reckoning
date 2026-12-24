class_name InventoryHotbar
extends RefCounted

# Handles quick-slot assignment, duplicate stripping, equipping, and holstering.


static func assign_hotbar_slot(inv: SurvivalInventory, slot_idx: int, item_id: String) -> bool:
	if slot_idx < 0 or slot_idx >= inv.quick_slots.size() or item_id == "" or item_id in ["rucksack", "duffel"]:
		return false
	for i in range(inv.quick_slots.size()):
		if i != slot_idx and inv.quick_slots[i] == item_id:
			inv.quick_slots[i] = ""
	inv.quick_slots[slot_idx] = item_id
	inv.hotbar_changed.emit()
	inv.item_action_sfx.emit("compass_click", true)
	inv.item_feedback.emit("Mapped %s to Hotbar [%d]." % [ItemRegistry.get_display_name(item_id), slot_idx + 1])
	return true


static func equip_item(inv: SurvivalInventory, item_id: String, slot_idx: int = -1) -> bool:
	if item_id == "":
		inv.equipped_item_id = ""
		inv.active_hotbar_slot = -1
		inv.equipped_changed.emit("", -1)
		return true
	if not InventoryManager.has_item_available(inv, item_id):
		SurvivalController.emit_result(inv, false, "No %s available to equip." % ItemRegistry.get_display_name(item_id), "compass_click")
		return false
	inv.equipped_item_id = item_id
	inv.active_hotbar_slot = slot_idx
	inv.equipped_changed.emit(inv.equipped_item_id, inv.active_hotbar_slot)
	inv.item_action_sfx.emit(ItemRegistry.get_sfx(item_id, "pickup"), true)
	return true


static func equip_hotbar_slot(inv: SurvivalInventory, slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= inv.quick_slots.size():
		return false
	var iid: String = inv.quick_slots[slot_idx]
	if iid == "":
		SurvivalController.emit_result(inv, false, "Hotbar [%d] is empty - map an item in [Tab] Inventory." % (slot_idx + 1), "compass_click")
		return false
	if inv.active_hotbar_slot == slot_idx and inv.equipped_item_id == iid:
		return equip_item(inv, "", -1)
	return equip_item(inv, iid, slot_idx)
