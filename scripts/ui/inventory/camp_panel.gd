class_name UICampPanel
extends RefCounted

# Right-column provisions, water safety, camp stove, and outdoor rest panel.

signal action_requested(camp_key: String)
signal item_hovered(item_id: String)

var panel: PanelContainer
var water_lbl: Label
var btns: Dictionary = {}


func build(inv_root: Control, inventory_getter: Callable) -> void:
	panel = PanelContainer.new()
	panel.anchor_left = 0.705
	panel.anchor_right = 0.985
	panel.anchor_top = 0.445
	panel.anchor_bottom = 0.855
	panel.clip_contents = true
	apply_style()
	inv_root.add_child(panel)

	var camp_sc := ScrollContainer.new()
	camp_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	camp_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(camp_sc)

	var camp_vb := VBoxContainer.new()
	camp_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_vb.add_theme_constant_override("separation", 4)
	camp_sc.add_child(camp_vb)

	var camp_hdr := Label.new()
	camp_hdr.text = "PROVISIONS & FIELD CAMPCRAFT"
	DetourUITheme.style_label(camp_hdr, DetourUITheme.FONT_MONO_BOLD, 11, DetourUITheme.C_BONE)
	camp_vb.add_child(camp_hdr)

	water_lbl = Label.new()
	water_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(water_lbl, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_SILVER)
	camp_vb.add_child(water_lbl)

	var camp_grid := GridContainer.new()
	camp_grid.columns = 2
	camp_grid.add_theme_constant_override("h_separation", 5)
	camp_grid.add_theme_constant_override("v_separation", 4)
	camp_vb.add_child(camp_grid)

	btns.clear()
	var camp_defs: Array[Dictionary] = [
		{"k": "mre", "txt": "MRE"},
		{"k": "stew", "txt": "STEW"},
		{"k": "mix", "txt": "TRAIL MIX"},
		{"k": "alpine", "txt": "COOK ALPINE"},
		{"k": "raw", "txt": "DRINK RAW"},
		{"k": "tabs", "txt": "PURIFY TABS"},
		{"k": "filter", "txt": "PUMP FILTER"},
		{"k": "stove", "txt": "CAMP STOVE"},
		{"k": "bivvy2", "txt": "REST 2H"},
		{"k": "bivvy6", "txt": "REST 6H"},
	]
	for cd in camp_defs:
		var ck: String = String(cd["k"])
		var cbtn := Button.new()
		cbtn.text = String(cd["txt"])
		cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cbtn.clip_text = true
		cbtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cbtn.custom_minimum_size = Vector2(0, 26)
		DetourUITheme.style_clean_button(cbtn, DetourUITheme.C_BONE, 10)
		cbtn.pressed.connect(func(): action_requested.emit(ck))
		var emit_hov := func():
			var inv: SurvivalInventory = inventory_getter.call() as SurvivalInventory if inventory_getter.is_valid() else null
			var map_id: String = camp_key_to_item_id(ck, inv)
			if map_id != "":
				item_hovered.emit(map_id)
		cbtn.mouse_entered.connect(emit_hov)
		cbtn.focus_entered.connect(emit_hov)
		camp_grid.add_child(cbtn)
		btns[ck] = cbtn


func apply_style() -> void:
	if panel != null:
		panel.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.05, 0.07, 0.09, 0.78), Color(0.45, 0.52, 0.58, 0.42), 10, 8)
		)


static func camp_key_to_item_id(ck: String, inventory: SurvivalInventory) -> String:
	match ck:
		"mre": return "ration"
		"stew": return "canned_stew"
		"mix": return "trail_mix"
		"alpine": return "alpine_meal"
		"raw": return "canteen"
		"tabs": return "purification_tabs"
		"filter": return "water_filter"
		"stove": return "camp_stove"
		"bivvy2", "bivvy6":
			return "sleeping_bag" if (inventory != null and inventory.has_sleeping_bag) else "bivvy_sack"
	return ""


func refresh(inventory: SurvivalInventory) -> void:
	if inventory == null:
		return
	if water_lbl != null:
		var ill_txt: String = " · ILLNESS (%.1fh)" % inventory.waterborne_illness_hours if inventory.waterborne_illness_hours > 0.05 else ""
		water_lbl.text = "CLEAN %.1fL · RAW %.1fL / 5.0L · FUEL %d%s" % [
			inventory.clean_water_liters, inventory.raw_water_liters, inventory.stove_fuel_burns, ill_txt
		]
		water_lbl.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(DetourUITheme.C_DANGER_RED if ill_txt != "" else DetourUITheme.C_SILVER))
	if btns.has("mre"):
		(btns["mre"] as Button).text = "MRE (%d)" % inventory.rations
		(btns["mre"] as Button).disabled = (inventory.rations <= 0)
	if btns.has("stew"):
		(btns["stew"] as Button).text = "STEW (%d)" % inventory.canned_stew
		(btns["stew"] as Button).disabled = (inventory.canned_stew <= 0)
	if btns.has("mix"):
		(btns["mix"] as Button).text = "TRAIL MIX (%d)" % inventory.trail_mix
		(btns["mix"] as Button).disabled = (inventory.trail_mix <= 0)
	if btns.has("alpine"):
		(btns["alpine"] as Button).text = "ALPINE (%d)" % inventory.alpine_meals
		(btns["alpine"] as Button).disabled = (inventory.alpine_meals <= 0)
	if btns.has("raw"):
		(btns["raw"] as Button).text = "DRINK RAW (%.1fL)" % inventory.raw_water_liters
		(btns["raw"] as Button).disabled = (inventory.raw_water_liters < 0.25)
	if btns.has("tabs"):
		(btns["tabs"] as Button).text = "TABS (%d)" % inventory.purification_tabs
		(btns["tabs"] as Button).disabled = (inventory.purification_tabs <= 0 or inventory.raw_water_liters <= 0.05)
	if btns.has("filter"):
		(btns["filter"] as Button).text = "FILTER (%dL)" % inventory.water_filter_uses if inventory.has_water_filter else "NO FILTER"
		(btns["filter"] as Button).disabled = (not inventory.has_water_filter or inventory.water_filter_uses <= 0 or inventory.raw_water_liters <= 0.05)
	if btns.has("stove"):
		(btns["stove"] as Button).text = "STOVE (%d)" % inventory.stove_fuel_burns if inventory.has_camp_stove else "NO STOVE"
		(btns["stove"] as Button).disabled = (not inventory.has_camp_stove or inventory.stove_fuel_burns <= 0)
	var has_camp_sleep: bool = inventory.has_sleeping_bag or inventory.has_bivvy_sack
	var sleep_lbl: String = "BAG" if inventory.has_sleeping_bag else ("BIVVY" if inventory.has_bivvy_sack else "NO BAG")
	if btns.has("bivvy2"):
		(btns["bivvy2"] as Button).text = "%s 2H" % sleep_lbl
		(btns["bivvy2"] as Button).disabled = not has_camp_sleep
	if btns.has("bivvy6"):
		(btns["bivvy6"] as Button).text = "%s 6H" % sleep_lbl
		(btns["bivvy6"] as Button).disabled = not has_camp_sleep
