class_name UIFocusManager
extends RefCounted

# Connects keyboard/controller focus neighbor graphs and UI button SFX hooks across sheets.


static func wire_sheet_graphs(
	root_node: Node,
	tab_map_btn: Button,
	tab_inv_btn: Button,
	tab_files_btn: Button,
	inv_refs: Dictionary,
	map_refs: Dictionary,
	radio_refs: Dictionary,
	sfx_cb: Callable
) -> void:
	UIFocusNavigation.wire_focus_row([tab_map_btn, tab_inv_btn, tab_files_btn], true)

	# 1. Inventory matrix, action bar, medical bar, gear column, D-Pad, and campcraft grid
	var grid_slots: Array = inv_refs.get("grid_slots", [])
	var cell_mat: Array = [[null, null, null, null], [null, null, null, null], [null, null, null, null], [null, null, null, null]]
	for slot in grid_slots:
		var b: Button = slot["btn"] as Button
		b.focus_mode = Control.FOCUS_ALL
		var c: int = int(slot.get("col", 0))
		var r: int = int(slot.get("row", 0))
		var sp: int = int(slot.get("span", 1))
		for ci in range(sp):
			if r >= 0 and r < 4 and c + ci >= 0 and c + ci < 4:
				cell_mat[r][c + ci] = b

	var eq_btn: Button = inv_refs.get("eq_btn", null) as Button
	var drop_btn: Button = inv_refs.get("drop_btn", null) as Button
	var hotbar_btns: Array = inv_refs.get("hotbar_assign_btns", [])
	var act_row: Array[Button] = []
	if eq_btn != null:
		act_row.append(eq_btn)
	for sb in hotbar_btns:
		act_row.append(sb as Button)
	if drop_btn != null:
		act_row.append(drop_btn)
	UIFocusNavigation.wire_focus_row(act_row, false)

	var med_btns: Dictionary = inv_refs.get("med_btns", {})
	var med_arr: Array[Button] = []
	for mk in ["bandage", "splint", "antibiotics", "electrolytes", "hand_warmer"]:
		if med_btns.has(mk):
			med_arr.append(med_btns[mk] as Button)
	UIFocusNavigation.wire_focus_row(med_arr, false)

	for i in range(mini(act_row.size(), med_arr.size())):
		UIFocusNavigation.link_tb(act_row[i], med_arr[i])
	if act_row.size() > med_arr.size() and not med_arr.is_empty():
		act_row[act_row.size() - 1].focus_neighbor_bottom = act_row[act_row.size() - 1].get_path_to(med_arr[med_arr.size() - 1])

	var gear_btns: Dictionary = inv_refs.get("gear_slot_btns", {})
	var gear_repair_btn: Button = inv_refs.get("gear_repair_btn", null) as Button
	var gear_arr: Array[Button] = []
	for sn in ItemRegistry.GEAR_SLOTS_ORDER:
		if gear_btns.has(sn):
			var gb := gear_btns[sn] as Button
			gb.focus_mode = Control.FOCUS_ALL
			gear_arr.append(gb)
	if gear_repair_btn != null:
		gear_repair_btn.focus_mode = Control.FOCUS_ALL
		gear_arr.append(gear_repair_btn)
	for gi in range(1, gear_arr.size()):
		UIFocusNavigation.link_tb(gear_arr[gi - 1], gear_arr[gi])

	var quick_nodes: Dictionary = inv_refs.get("quick_nodes", {})
	var q_up: Button = quick_nodes.get("up", {}).get("btn", null) as Button
	var q_left: Button = quick_nodes.get("left", {}).get("btn", null) as Button
	var q_right: Button = quick_nodes.get("right", {}).get("btn", null) as Button
	var q_down: Button = quick_nodes.get("down", {}).get("btn", null) as Button
	for qb in [q_up, q_left, q_right, q_down]:
		if qb != null:
			qb.focus_mode = Control.FOCUS_ALL
	UIFocusNavigation.link_lr(q_left, q_right)
	UIFocusNavigation.link_tb(q_up, q_left)
	UIFocusNavigation.link_tb(q_left, q_down)
	if q_up != null and q_right != null:
		q_right.focus_neighbor_top = q_right.get_path_to(q_up)
	if q_down != null and q_right != null:
		q_right.focus_neighbor_bottom = q_right.get_path_to(q_down)

	var camp_btns: Dictionary = inv_refs.get("camp_btns", {})
	var camp_arr: Array[Button] = []
	for ck in ["mre", "stew", "mix", "alpine", "raw", "tabs", "filter", "stove", "bivvy2", "bivvy6"]:
		if camp_btns.has(ck):
			var cb := camp_btns[ck] as Button
			cb.focus_mode = Control.FOCUS_ALL
			camp_arr.append(cb)
	for ci in range(0, camp_arr.size(), 2):
		if ci + 1 < camp_arr.size():
			UIFocusNavigation.link_lr(camp_arr[ci], camp_arr[ci + 1])
		if ci >= 2:
			UIFocusNavigation.link_tb(camp_arr[ci - 2], camp_arr[ci])
		if ci + 1 < camp_arr.size() and ci >= 1:
			UIFocusNavigation.link_tb(camp_arr[ci - 1], camp_arr[ci + 1])
	if q_down != null and camp_arr.size() >= 2:
		q_down.focus_neighbor_bottom = q_down.get_path_to(camp_arr[0])
		camp_arr[0].focus_neighbor_top = camp_arr[0].get_path_to(q_down)
		camp_arr[1].focus_neighbor_top = camp_arr[1].get_path_to(q_down)

	for slot in grid_slots:
		var b: Button = slot["btn"] as Button
		var c: int = int(slot.get("col", 0))
		var r: int = int(slot.get("row", 0))
		var sp: int = int(slot.get("span", 1))
		if c + sp < 4 and cell_mat[r][c + sp] != null:
			b.focus_neighbor_right = b.get_path_to(cell_mat[r][c + sp])
		elif q_left != null:
			b.focus_neighbor_right = b.get_path_to(q_left)
		if c > 0 and cell_mat[r][c - 1] != null:
			b.focus_neighbor_left = b.get_path_to(cell_mat[r][c - 1])
		elif not gear_arr.is_empty():
			b.focus_neighbor_left = b.get_path_to(gear_arr[mini(r, gear_arr.size() - 1)])
		if r < 3 and cell_mat[r + 1][c] != null:
			b.focus_neighbor_bottom = b.get_path_to(cell_mat[r + 1][c])
		elif not act_row.is_empty():
			b.focus_neighbor_bottom = b.get_path_to(act_row[mini(c, act_row.size() - 1)])
		if r > 0 and cell_mat[r - 1][c] != null:
			b.focus_neighbor_top = b.get_path_to(cell_mat[r - 1][c])
		elif tab_inv_btn != null:
			b.focus_neighbor_top = b.get_path_to(tab_inv_btn)

	for ai in range(act_row.size()):
		var bot_col: int = mini(ai, 3)
		if cell_mat[3][bot_col] != null:
			act_row[ai].focus_neighbor_top = act_row[ai].get_path_to(cell_mat[3][bot_col])
	for gi in range(gear_arr.size()):
		var gr: int = mini(gi, 3)
		if cell_mat[gr][0] != null:
			gear_arr[gi].focus_neighbor_right = gear_arr[gi].get_path_to(cell_mat[gr][0])
	if q_left != null and cell_mat[0][3] != null:
		q_left.focus_neighbor_left = q_left.get_path_to(cell_mat[0][3])
	if q_down != null and cell_mat[2][3] != null:
		q_down.focus_neighbor_left = q_down.get_path_to(cell_mat[2][3])
	for ci in range(0, camp_arr.size(), 2):
		if drop_btn != null:
			camp_arr[ci].focus_neighbor_left = camp_arr[ci].get_path_to(drop_btn)
	if drop_btn != null and not camp_arr.is_empty():
		drop_btn.focus_neighbor_right = drop_btn.get_path_to(camp_arr[0])
	if eq_btn != null and gear_repair_btn != null:
		eq_btn.focus_neighbor_left = eq_btn.get_path_to(gear_repair_btn)
		gear_repair_btn.focus_neighbor_right = gear_repair_btn.get_path_to(eq_btn)
	if not med_arr.is_empty() and gear_repair_btn != null:
		med_arr[0].focus_neighbor_left = med_arr[0].get_path_to(gear_repair_btn)

	# 2. Map sidebar focus graph
	var zoom_btns: Array[Button] = map_refs.get("zoom_btns", [])
	var tool_btns: Array[Button] = map_refs.get("tool_btns", [])
	var stamp_btns: Array[Button] = map_refs.get("stamp_btns", [])
	var pencil_btns: Array[Button] = map_refs.get("pencil_btns", [])
	UIFocusNavigation.wire_focus_row(zoom_btns, false)
	UIFocusNavigation.wire_focus_row(tool_btns, false)
	UIFocusNavigation.wire_focus_row(stamp_btns, false)
	UIFocusNavigation.wire_focus_row(pencil_btns, false)
	var map_rows: Array = [zoom_btns, tool_btns, stamp_btns, pencil_btns]
	for mr_i in range(1, map_rows.size()):
		var prev_r: Array = map_rows[mr_i - 1]
		var cur_r: Array = map_rows[mr_i]
		for k in range(cur_r.size()):
			var pb := prev_r[mini(k, prev_r.size() - 1)] as Button
			var cb := cur_r[k] as Button
			cb.focus_neighbor_top = cb.get_path_to(pb)
		for k in range(prev_r.size()):
			var pb := prev_r[k] as Button
			var cb := cur_r[mini(k, cur_r.size() - 1)] as Button
			pb.focus_neighbor_bottom = pb.get_path_to(cb)
	var pos_btn: Button = map_refs.get("pos_btn", null) as Button
	var undo_btn: Button = map_refs.get("undo_btn", null) as Button
	var clr_btn: Button = map_refs.get("clr_btn", null) as Button
	if pos_btn != null:
		pos_btn.focus_mode = Control.FOCUS_ALL
		if not pencil_btns.is_empty():
			UIFocusNavigation.link_tb(pencil_btns[0], pos_btn)
		if undo_btn != null and clr_btn != null:
			UIFocusNavigation.wire_focus_row([undo_btn, clr_btn], false)
			UIFocusNavigation.link_tb(pos_btn, undo_btn)
			clr_btn.focus_neighbor_top = clr_btn.get_path_to(pos_btn)

	# 3. Radio tuner focus graph
	var tune_btns: Array[Button] = radio_refs.get("tune_btns", [])
	var toggle_btn: Button = radio_refs.get("toggle_btn", null) as Button
	UIFocusNavigation.wire_focus_row(tune_btns, false)
	if toggle_btn != null:
		toggle_btn.focus_mode = Control.FOCUS_ALL
		for tb in tune_btns:
			tb.focus_neighbor_bottom = tb.get_path_to(toggle_btn)
		if not tune_btns.is_empty():
			toggle_btn.focus_neighbor_top = toggle_btn.get_path_to(tune_btns[0])

	UIFocusNavigation.hook_buttons_in_subtree(root_node, sfx_cb)


static func hook_subtree(root_n: Node, sfx_cb: Callable) -> void:
	UIFocusNavigation.hook_buttons_in_subtree(root_n, sfx_cb)
