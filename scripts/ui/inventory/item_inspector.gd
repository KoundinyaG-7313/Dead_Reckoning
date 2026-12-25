class_name UIItemInspector
extends RefCounted

# Bottom-center item inspector displaying thumbnail, stats, examine text, requirements, and quick actions.

signal equip_requested()
signal slot_assign_requested(slot_idx: int)
signal drop_requested()

var panel: PanelContainer
var desc_box: VBoxContainer
var thumb_frame: PanelContainer
var thumb_rect: TextureRect
var title_lbl: Label
var meta_lbl: Label
var body_lbl: Label
var req_lbl: Label
var ctrl_lbl: Label
var eq_btn: Button
var drop_btn: Button
var hotbar_assign_btns: Array[Button] = []


func build(inv_root: Control) -> void:
	panel = PanelContainer.new()
	panel.anchor_left = 0.305
	panel.anchor_right = 0.695
	panel.anchor_top = 0.535
	panel.anchor_bottom = 0.875
	panel.clip_contents = true
	apply_style()
	inv_root.add_child(panel)

	var desc_sc := ScrollContainer.new()
	desc_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(desc_sc)

	desc_box = VBoxContainer.new()
	desc_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_box.add_theme_constant_override("separation", 5)
	desc_sc.add_child(desc_box)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	desc_box.add_child(hdr_row)

	thumb_frame = PanelContainer.new()
	thumb_frame.custom_minimum_size = Vector2(68, 68)
	thumb_frame.add_theme_stylebox_override("panel", DetourUITheme.make_slot_style(false, true))
	hdr_row.add_child(thumb_frame)

	thumb_rect = TextureRect.new()
	thumb_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_frame.add_child(thumb_rect)

	var hdr_meta := VBoxContainer.new()
	hdr_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_meta.add_theme_constant_override("separation", 2)
	hdr_row.add_child(hdr_meta)

	title_lbl = Label.new()
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(title_lbl, DetourUITheme.FONT_HEADER, 18, DetourUITheme.C_BONE)
	hdr_meta.add_child(title_lbl)

	meta_lbl = Label.new()
	meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(meta_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_FINE_GREEN)
	hdr_meta.add_child(meta_lbl)

	desc_box.add_child(DetourUITheme.make_hairline(420.0, Color(0.88, 0.90, 0.92, 0.55)))

	body_lbl = Label.new()
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(body_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_SILVER)
	desc_box.add_child(body_lbl)

	req_lbl = Label.new()
	req_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(req_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_CAUTION_AMBER)
	desc_box.add_child(req_lbl)

	ctrl_lbl = Label.new()
	ctrl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(ctrl_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_SILVER)
	desc_box.add_child(ctrl_lbl)

	var hb_row := HBoxContainer.new()
	hb_row.add_theme_constant_override("separation", 6)
	desc_box.add_child(hb_row)

	eq_btn = Button.new()
	eq_btn.text = "HOLD"
	DetourUITheme.style_clean_button(eq_btn, DetourUITheme.C_FINE_GREEN, 10)
	eq_btn.pressed.connect(func(): equip_requested.emit())
	hb_row.add_child(eq_btn)

	hotbar_assign_btns.clear()
	for hi in range(4):
		var sb := Button.new()
		sb.text = "SLOT %d" % (hi + 1)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.clip_text = true
		sb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		DetourUITheme.style_clean_button(sb, DetourUITheme.C_SILVER, 10)
		var s_idx: int = hi
		sb.pressed.connect(func(): slot_assign_requested.emit(s_idx))
		hb_row.add_child(sb)
		hotbar_assign_btns.append(sb)

	drop_btn = Button.new()
	drop_btn.text = "DROP [%s]" % InputRebindService.get_service().get_action_key_label("ui_drop_item")
	DetourUITheme.style_clean_button(drop_btn, DetourUITheme.C_CAUTION_AMBER, 10)
	drop_btn.pressed.connect(func(): drop_requested.emit())
	hb_row.add_child(drop_btn)


func apply_style() -> void:
	if panel != null:
		panel.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.04, 0.05, 0.065, 0.78), Color(0.45, 0.52, 0.58, 0.42), 12, 10)
		)


static func format_dynamic_meta(inventory: SurvivalInventory, iid: String, compass_open: bool) -> String:
	if inventory == null:
		return ""
	var wt: float = ItemRegistry.get_unit_weight(iid)
	if ItemRegistry.is_clothing(iid):
		var gs: Dictionary = ItemRegistry.get_gear_spec(iid)
		var st: Dictionary = inventory.owned_gear.get(iid, {"condition": 100.0, "wetness": 0.0})
		return "%s · WARMTH +%.1fC · WIND %.0f%% · WATER %.0f%% · COND %.0f%% · WET %.0f%%" % [
			String(gs.get("tier", "STANDARD")),
			float(gs.get("warmth_c", 0.0)),
			float(gs.get("windproof", 0.0)) * 100.0,
			float(gs.get("waterproof", 0.0)) * 100.0,
			float(st.get("condition", 100.0)),
			float(st.get("wetness", 0.0)),
		]
	match iid:
		"flashlight": return "CHARGE %.0f%% · %d SPARE D-CELLS · %.2f kg" % [inventory.flashlight_battery, inventory.batteries, wt]
		"ration": return "QTY %d · PACK: RUCKSACK · %.2f kg" % [inventory.rations, wt]
		"canned_stew": return "QTY %d · PACK: RUCKSACK · %.2f kg" % [inventory.canned_stew, wt]
		"trail_mix": return "QTY %d · PACK: COAT · %.2f kg" % [inventory.trail_mix, wt]
		"alpine_meal": return "QTY %d · PACK: RUCKSACK · %.2f kg" % [inventory.alpine_meals, wt]
		"water", "canteen": return "CLEAN %.1f L · RAW %.1f / 5.0 L" % [inventory.clean_water_liters, inventory.raw_water_liters]
		"purification_tabs": return "QTY %d TABS · %.2f kg" % [inventory.purification_tabs, wt]
		"water_filter": return ("%d L LEFT · CARTRIDGE" % inventory.water_filter_uses) if inventory.has_water_filter else "NOT OWNED"
		"camp_stove": return ("%d BURNS FUEL" % inventory.stove_fuel_burns) if inventory.has_camp_stove else "NOT OWNED"
		"bivvy_sack": return "CARRIED" if inventory.has_bivvy_sack else "NOT FOUND YET"
		"sleeping_bag": return "CARRIED" if inventory.has_sleeping_bag else "NOT FOUND YET"
		"medkit": return "QTY %d · %.2f kg" % [inventory.medkits, wt]
		"bandage": return "QTY %d · STOPS BLEEDING · %.2f kg" % [inventory.bandages, wt]
		"splint": return "QTY %d · STABILIZES SPRAIN · %.2f kg" % [inventory.splints, wt]
		"antibiotics": return "QTY %d · CURES ILLNESS · %.2f kg" % [inventory.antibiotics, wt]
		"electrolytes": return "QTY %d · +28%% THIRST · %.2f kg" % [inventory.electrolytes, wt]
		"hand_warmer": return "QTY %d · +28%% WARMTH · %.2f kg" % [inventory.hand_warmers, wt]
		"flare": return "QTY %d · PACK: DUFFEL · %.2f kg" % [inventory.road_flares, wt]
		"battery": return "QTY %d · 6V CELL · %.2f kg" % [inventory.batteries, wt]
		"compass": return ("LENSATIC · " + ("ACTIVE" if compass_open else "READY")) if inventory.has_compass else ("CRACKED POCKET (±18° DRIFT) · UPGRADEABLE" if inventory.has_starter_compass else "NOT RECOVERED YET")
		"radio": return "%.2f MHz · %s" % [inventory.radio_freq_mhz, "CARRIER ON" if inventory.radio_enabled else "STANDBY"]
		"knife": return "CARRIED · %.2f kg" % wt
		"tools", "mechanic_tools": return "SPARK PLUGS: %d · %.2f kg" % [inventory.spark_plugs, wt]
		"diesel": return "%.1f L · %.2f kg/L" % [inventory.diesel_liters, wt]
		"repair_kit": return "QTY %d KITS · +35%% COND · %.2f kg" % [inventory.repair_kits, wt]
		"rucksack": return "%s · +16 KG CAPACITY" % ("EQUIPPED" if inventory.has_rucksack else "DROPPED IN WORLD")
		"duffel": return "%s · +10 KG CAPACITY" % ("IN OFF-HAND" if inventory.has_duffel else "SET DOWN")
	return "%.2f kg" % wt


func update_item(inventory: SurvivalInventory, iid: String, compass_open: bool, icon_cb: Callable, req_thumb_cb: Callable) -> void:
	if title_lbl == null or iid == "":
		return
	if req_thumb_cb.is_valid():
		req_thumb_cb.call(iid)
	if thumb_rect != null and icon_cb.is_valid():
		thumb_rect.texture = icon_cb.call(iid) as Texture2D
	title_lbl.text = ItemRegistry.get_display_name(iid)
	if meta_lbl != null:
		meta_lbl.text = format_dynamic_meta(inventory, iid, compass_open)
	body_lbl.text = ItemRegistry.get_examine_text(iid)
	if req_lbl != null:
		var req: String = ItemRegistry.get_requirements_text(iid)
		req_lbl.visible = (req != "" and req != "None")
		req_lbl.text = "REQUIRES: " + req
	if ctrl_lbl != null:
		var ctrl: String = ItemRegistry.get_controls_text(iid)
		ctrl_lbl.visible = (ctrl != "")
		ctrl_lbl.text = "CONTROLS: " + ctrl


func refresh_action_bar(inventory: SurvivalInventory, selected_item_id: String) -> void:
	if inventory == null:
		return
	var inp_svc := InputRebindService.get_service()
	for hi in range(hotbar_assign_btns.size()):
		var is_mapped: bool = hi < inventory.quick_slots.size() and inventory.quick_slots[hi] == selected_item_id
		DetourUITheme.style_clean_button(hotbar_assign_btns[hi], DetourUITheme.C_FINE_GREEN if is_mapped else DetourUITheme.C_SILVER, 10)
	if drop_btn != null:
		drop_btn.text = "DROP [%s]" % inp_svc.get_action_key_label("ui_drop_item")
