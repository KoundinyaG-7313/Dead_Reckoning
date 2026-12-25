class_name UIInventoryGrid
extends RefCounted

# 4x4 translucent item grid and D-Pad quick-slot assignment cross.

signal item_selected(item_id: String)
signal item_activated(item_id: String)
signal hotbar_assign_requested(slot_idx: int)

const CELL_W: int = 80
const CELL_H: int = 80
const GAP: int = 5

var grid_slots: Array[Dictionary] = []
var quick_nodes: Dictionary = {}


func build(inv_root: Control) -> void:
	var grid_center := CenterContainer.new()
	grid_center.anchor_left = 0.305
	grid_center.anchor_right = 0.695
	grid_center.anchor_top = 0.115
	grid_center.anchor_bottom = 0.525
	inv_root.add_child(grid_center)

	var grid_holder := Control.new()
	grid_holder.custom_minimum_size = Vector2(float(4 * CELL_W + 3 * GAP), float(4 * CELL_H + 3 * GAP))
	grid_center.add_child(grid_holder)

	var layout_defs: Array[Dictionary] = [
		{"col": 0, "row": 0, "span": 2, "id": "flashlight", "quick_act": "toggle_flashlight"},
		{"col": 2, "row": 0, "span": 1, "id": "ration"},
		{"col": 3, "row": 0, "span": 1, "id": "water"},
		{"col": 0, "row": 1, "span": 1, "id": "medkit"},
		{"col": 1, "row": 1, "span": 1, "id": "flare", "quick_act": "throw_flare"},
		{"col": 2, "row": 1, "span": 1, "id": "battery"},
		{"col": 3, "row": 1, "span": 1, "id": "compass", "quick_act": "toggle_compass"},
		{"col": 0, "row": 2, "span": 2, "id": "radio", "quick_act": "toggle_radio"},
		{"col": 2, "row": 2, "span": 1, "id": "knife"},
		{"col": 3, "row": 2, "span": 1, "id": "tools"},
		{"col": 0, "row": 3, "span": 1, "id": "rucksack"},
		{"col": 1, "row": 3, "span": 1, "id": "duffel"},
		{"col": 2, "row": 3, "span": 1, "id": "diesel"},
		{"col": 3, "row": 3, "span": 1, "id": "repair_kit"},
	]

	grid_slots.clear()
	for spec in layout_defs:
		var c: int = int(spec["col"])
		var r: int = int(spec["row"])
		var sp: int = int(spec["span"])
		var iid: String = String(spec["id"])
		var btn := Button.new()
		btn.position = Vector2(float(c * (CELL_W + GAP)), float(r * (CELL_H + GAP)))
		btn.size = Vector2(float(sp * CELL_W + (sp - 1) * GAP), float(CELL_H))
		btn.clip_contents = true
		btn.flat = false
		btn.focus_mode = Control.FOCUS_ALL
		grid_holder.add_child(btn)

		var icon_tr := TextureRect.new()
		icon_tr.anchor_left = 0.08
		icon_tr.anchor_right = 0.92
		icon_tr.anchor_top = 0.14
		icon_tr.anchor_bottom = 0.72
		icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(icon_tr)

		var qty_bg := PanelContainer.new()
		qty_bg.anchor_left = 0.08
		qty_bg.anchor_right = 0.94
		qty_bg.anchor_top = 0.72
		qty_bg.anchor_bottom = 0.96
		qty_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var qsb := StyleBoxFlat.new()
		qsb.bg_color = Color(0.02, 0.024, 0.03, 0.72)
		qsb.content_margin_left = 3
		qsb.content_margin_right = 3
		qsb.corner_radius_top_left = 2
		qsb.corner_radius_top_right = 2
		qsb.corner_radius_bottom_left = 2
		qsb.corner_radius_bottom_right = 2
		qty_bg.add_theme_stylebox_override("panel", qsb)
		btn.add_child(qty_bg)

		var qty_lbl := Label.new()
		qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		qty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		qty_lbl.clip_text = true
		DetourUITheme.style_label(qty_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_BONE)
		qty_bg.add_child(qty_lbl)

		var eq_lbl := Label.new()
		eq_lbl.text = "E"
		eq_lbl.anchor_left = 0.74
		eq_lbl.anchor_right = 0.94
		eq_lbl.anchor_top = 0.04
		eq_lbl.anchor_bottom = 0.28
		eq_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		DetourUITheme.style_label(eq_lbl, DetourUITheme.FONT_HEADER, 14, DetourUITheme.C_EQUIPPED_GREEN)
		eq_lbl.visible = false
		btn.add_child(eq_lbl)

		var q_lbl := Label.new()
		q_lbl.anchor_left = 0.06
		q_lbl.anchor_right = 0.45
		q_lbl.anchor_top = 0.04
		q_lbl.anchor_bottom = 0.28
		DetourUITheme.style_label(q_lbl, DetourUITheme.FONT_MONO_BOLD, 10, DetourUITheme.C_SILVER)
		q_lbl.text = String(spec.get("quick", ""))
		btn.add_child(q_lbl)

		grid_slots.append({
			"id": iid,
			"col": c,
			"row": r,
			"span": sp,
			"btn": btn,
			"icon": icon_tr,
			"qty": qty_lbl,
			"eq": eq_lbl,
			"q_lbl": q_lbl,
			"quick_act": String(spec.get("quick_act", "")),
		})
		if iid != "":
			btn.mouse_entered.connect(func():
				btn.grab_focus()
				item_selected.emit(iid)
			)
			btn.focus_entered.connect(func(): item_selected.emit(iid))
			btn.pressed.connect(func(): item_activated.emit(iid))

	# D-Pad quick-slot assignment cross
	var dpad_center := CenterContainer.new()
	dpad_center.anchor_left = 0.705
	dpad_center.anchor_right = 0.985
	dpad_center.anchor_top = 0.115
	dpad_center.anchor_bottom = 0.440
	inv_root.add_child(dpad_center)

	var dpad_root := Control.new()
	dpad_root.custom_minimum_size = Vector2(284, 212)
	dpad_center.add_child(dpad_root)

	var cross_center := Vector2(142.0, 104.0)
	var cross_dot := Label.new()
	cross_dot.text = "+"
	cross_dot.position = cross_center - Vector2(12, 16)
	cross_dot.custom_minimum_size = Vector2(24, 30)
	cross_dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(cross_dot, DetourUITheme.FONT_HEADER, 24, DetourUITheme.C_BONE)
	dpad_root.add_child(cross_dot)

	quick_nodes.clear()
	var quick_defs: Array[Dictionary] = [
		{"key": "up", "id": "radio", "ktxt": "[R] RADIO", "pos": cross_center + Vector2(-52, -92), "size": Vector2(104, 60)},
		{"key": "left", "id": "flashlight", "ktxt": "[F] TORCH", "pos": cross_center + Vector2(-128, -30), "size": Vector2(96, 60)},
		{"key": "right", "id": "compass", "ktxt": "[B] COMPASS", "pos": cross_center + Vector2(32, -30), "size": Vector2(96, 60)},
		{"key": "down", "id": "flare", "ktxt": "[Q] FLARE", "pos": cross_center + Vector2(-52, 32), "size": Vector2(104, 60)},
	]
	for qd in quick_defs:
		var qbtn := Button.new()
		qbtn.position = qd["pos"]
		qbtn.size = qd["size"]
		qbtn.add_theme_stylebox_override("normal", DetourUITheme.make_slot_style(false))
		qbtn.add_theme_stylebox_override("hover", DetourUITheme.make_slot_style(true))
		qbtn.add_theme_stylebox_override("pressed", DetourUITheme.make_slot_style(true))
		var qkey: String = String(qd["key"])
		qbtn.pressed.connect(func():
			var q_idx: int = ["up", "left", "right", "down"].find(qkey)
			if q_idx >= 0:
				hotbar_assign_requested.emit(q_idx)
		)
		dpad_root.add_child(qbtn)

		var qtr := TextureRect.new()
		qtr.anchor_left = 0.1
		qtr.anchor_right = 0.9
		qtr.anchor_top = 0.06
		qtr.anchor_bottom = 0.73
		qtr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		qtr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		qtr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		qbtn.add_child(qtr)

		var ql := Label.new()
		ql.text = String(qd["ktxt"])
		ql.anchor_left = 0.04
		ql.anchor_right = 0.96
		ql.anchor_top = 0.72
		ql.anchor_bottom = 0.98
		ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DetourUITheme.style_label(ql, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_BONE)
		qbtn.add_child(ql)
		quick_nodes[qkey] = {"id": String(qd["id"]), "btn": qbtn, "icon": qtr}


func refresh(inventory: SurvivalInventory, player: ThirdPersonPlayer, selected_item_id: String, compass_open: bool, icon_cb: Callable) -> void:
	if inventory == null:
		return
	var inp_svc := InputRebindService.get_service()
	for slot in grid_slots:
		var iid: String = String(slot["id"])
		var btn: Button = slot["btn"]
		var icon_tr: TextureRect = slot["icon"]
		var qty_lbl: Label = slot["qty"]
		var eq_lbl: Label = slot["eq"]
		if iid == "":
			btn.add_theme_stylebox_override("normal", DetourUITheme.make_slot_style(false))
			btn.add_theme_stylebox_override("hover", DetourUITheme.make_slot_style(false))
			icon_tr.texture = null
			qty_lbl.text = ""
			eq_lbl.visible = false
			continue

		var is_sel: bool = (selected_item_id == iid)
		var is_eq: bool = false
		var qty_txt: String = ""
		var has_it: bool = true
		match iid:
			"flashlight":
				qty_txt = "%.0f%%" % inventory.flashlight_battery
				is_eq = player != null and player.flashlight_enabled and inventory.flashlight_battery > 0.1
			"ration":
				qty_txt = str(inventory.rations); has_it = inventory.rations > 0
			"water":
				qty_txt = "%.1fL" % (inventory.clean_water_liters + inventory.raw_water_liters)
				has_it = (inventory.clean_water_liters + inventory.raw_water_liters) > 0.05
			"medkit":
				qty_txt = str(inventory.medkits); has_it = inventory.medkits > 0
			"flare":
				qty_txt = str(inventory.road_flares); has_it = inventory.road_flares > 0
			"battery":
				qty_txt = str(inventory.batteries); has_it = inventory.batteries > 0
			"compass":
				qty_txt = "ON" if compass_open else ("TRUE" if inventory.has_compass else ("DRIFT" if inventory.has_starter_compass else "--"))
				has_it = inventory.has_compass or inventory.has_starter_compass; is_eq = compass_open
			"radio":
				qty_txt = "%.1f" % inventory.radio_freq_mhz; is_eq = inventory.radio_enabled
			"knife":
				qty_txt = "OK"
			"tools":
				qty_txt = "P:%d" % inventory.spark_plugs
			"rucksack":
				qty_txt = "WORN" if inventory.has_rucksack else "DROP"; is_eq = inventory.has_rucksack
			"duffel":
				qty_txt = "HAND" if inventory.has_duffel else "FREE"; is_eq = inventory.has_duffel
			"diesel":
				qty_txt = "%.0fL" % inventory.diesel_liters; has_it = inventory.diesel_liters > 0.1
			"repair_kit":
				qty_txt = str(inventory.repair_kits); has_it = inventory.repair_kits > 0

		btn.add_theme_stylebox_override("normal", DetourUITheme.make_slot_style(is_sel, is_eq))
		btn.add_theme_stylebox_override("hover", DetourUITheme.make_slot_style(true, is_eq))
		btn.add_theme_stylebox_override("focus", DetourUITheme.make_slot_style(true, is_eq))
		icon_tr.texture = icon_cb.call(iid) as Texture2D if icon_cb.is_valid() else null
		icon_tr.modulate = Color.WHITE if has_it else Color(0.42, 0.44, 0.46, 0.45)
		qty_lbl.text = qty_txt
		eq_lbl.visible = is_eq
		var q_act: String = String(slot.get("quick_act", ""))
		if slot.has("q_lbl") and slot["q_lbl"] is Label:
			(slot["q_lbl"] as Label).text = inp_svc.get_action_key_label(q_act) if q_act != "" else ""

	var q_order: Array[String] = ["up", "left", "right", "down"]
	var q_slot_acts := ["quick_slot_1", "quick_slot_2", "quick_slot_3", "quick_slot_4"]
	for qi in range(q_order.size()):
		var qk: String = q_order[qi]
		if not quick_nodes.has(qk):
			continue
		var qd: Dictionary = quick_nodes[qk]
		var mapped_id: String = inventory.quick_slots[qi] if qi < inventory.quick_slots.size() else ""
		qd["id"] = mapped_id
		(qd["icon"] as TextureRect).texture = icon_cb.call(mapped_id) as Texture2D if (mapped_id != "" and icon_cb.is_valid()) else null
		var qbtn: Button = qd["btn"]
		var qk_lbl: String = inp_svc.get_action_key_label(q_slot_acts[qi])
		for ch in qbtn.get_children():
			if ch is Label:
				(ch as Label).text = "[%s] %s" % [qk_lbl, mapped_id.to_upper() if mapped_id != "" else "EMPTY"]


func focus_selected(selected_item_id: String) -> void:
	for s in grid_slots:
		if String(s["id"]) == selected_item_id and s["btn"] is Button:
			(s["btn"] as Button).call_deferred("grab_focus")
			return
	if not grid_slots.is_empty() and grid_slots[0]["btn"] is Button:
		(grid_slots[0]["btn"] as Button).call_deferred("grab_focus")
