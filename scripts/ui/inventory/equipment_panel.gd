class_name UIEquipmentPanel
extends RefCounted

# Left-column 6-slot clothing and alpine gear panel with wear summary and repair action.

signal gear_hovered(item_id: String)
signal gear_swap_requested(slot_name: String)
signal repair_requested()

var panel: PanelContainer
var summary_lbl: Label
var slot_btns: Dictionary = {}
var repair_btn: Button


func build(inv_root: Control, inventory_getter: Callable) -> void:
	panel = PanelContainer.new()
	panel.anchor_left = 0.015
	panel.anchor_right = 0.295
	panel.anchor_top = 0.315
	panel.anchor_bottom = 0.720
	panel.clip_contents = true
	apply_style()
	inv_root.add_child(panel)

	var gear_sc := ScrollContainer.new()
	gear_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gear_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(gear_sc)

	var gear_vb := VBoxContainer.new()
	gear_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear_vb.add_theme_constant_override("separation", 5)
	gear_sc.add_child(gear_vb)

	var gear_hdr := Label.new()
	gear_hdr.text = "EQUIPPED KIT & ALPINE GEAR (CLICK TO SWAP)"
	gear_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(gear_hdr, DetourUITheme.FONT_MONO_BOLD, 11, DetourUITheme.C_BONE)
	gear_vb.add_child(gear_hdr)

	summary_lbl = Label.new()
	summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(summary_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_FINE_GREEN)
	gear_vb.add_child(summary_lbl)

	gear_vb.add_child(DetourUITheme.make_hairline(240.0, Color(0.55, 0.58, 0.62, 0.28)))

	slot_btns.clear()
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		var sbtn := Button.new()
		sbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.clip_text = true
		sbtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sbtn.custom_minimum_size = Vector2(0, 28)
		DetourUITheme.style_clean_button(sbtn, DetourUITheme.C_BONE, 11)
		var sn_local: String = slot_name
		var emit_hover := func():
			var inv: SurvivalInventory = inventory_getter.call() as SurvivalInventory if inventory_getter.is_valid() else null
			if inv != null:
				var gid: String = String(inv.equipped_gear.get(sn_local, ""))
				if gid != "":
					gear_hovered.emit(gid)
		sbtn.mouse_entered.connect(emit_hover)
		sbtn.focus_entered.connect(emit_hover)
		sbtn.pressed.connect(func(): gear_swap_requested.emit(sn_local))
		gear_vb.add_child(sbtn)
		slot_btns[slot_name] = sbtn

	repair_btn = Button.new()
	repair_btn.text = "PATCH WORN GEAR (REPAIR KIT)"
	repair_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	repair_btn.clip_text = true
	repair_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	repair_btn.custom_minimum_size = Vector2(0, 28)
	DetourUITheme.style_clean_button(repair_btn, DetourUITheme.C_CAUTION_AMBER, 11)
	repair_btn.pressed.connect(func(): repair_requested.emit())
	gear_vb.add_child(repair_btn)


func apply_style() -> void:
	if panel != null:
		panel.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.05, 0.07, 0.09, 0.78), Color(0.45, 0.52, 0.58, 0.42), 10, 8)
		)


func refresh(inventory: SurvivalInventory) -> void:
	if inventory == null:
		return
	if summary_lbl != null:
		var csum: Dictionary = inventory.get_clothing_summary()
		summary_lbl.text = "WARMTH +%.1f C · WIND %.0f%% · WATER %.0f%%\nWET %.0f%% · TRACTION %.2fx · CLIMB %.0f°" % [
			float(csum.get("total_warmth_c", 0.0)),
			float(csum.get("windproof_pct", 0.0)),
			float(csum.get("waterproof_pct", 0.0)),
			float(csum.get("avg_wetness", 0.0)),
			float(csum.get("slope_traction", 1.0)),
			float(csum.get("max_climb_angle_deg", 46.0)),
		]
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		if not slot_btns.has(slot_name):
			continue
		var sbtn: Button = slot_btns[slot_name]
		var slbl: String = String(ItemRegistry.GEAR_SLOT_LABELS.get(slot_name, slot_name.to_upper()))
		var gid: String = String(inventory.equipped_gear.get(slot_name, ""))
		var owned_cnt: int = inventory.get_owned_gear_for_slot(slot_name).size()
		if gid == "":
			sbtn.text = "[%s] NONE  (%d in pack)" % [slbl, owned_cnt]
		else:
			var st: Dictionary = inventory.owned_gear.get(gid, {"condition": 100.0, "wetness": 0.0})
			var dname: String = ItemRegistry.get_display_name(gid)
			var swap_tag: String = " [+%d]" % (owned_cnt - 1) if owned_cnt > 1 else ""
			sbtn.text = "[%s] %s · %.0f%% · W%.0f%%%s" % [
				slbl, dname, float(st.get("condition", 100.0)), float(st.get("wetness", 0.0)), swap_tag
			]
	if repair_btn != null:
		repair_btn.text = "PATCH MOST WORN GEAR  (KITS: %d)" % inventory.repair_kits
		repair_btn.disabled = (inventory.repair_kits <= 0)
