class_name UIInventoryHotbar
extends RefCounted

# Gameplay bottom quick-slot hotbar strip displaying slots 1 through 4.

var wrap: CenterContainer
var strip: PanelContainer
var slots: Array[Dictionary] = []
var flash_timer: float = 0.0


func build(bottom_stack: VBoxContainer) -> void:
	wrap = CenterContainer.new()
	wrap.visible = false
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_stack.add_child(wrap)

	strip = PanelContainer.new()
	strip.visible = false
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_style()
	wrap.add_child(strip)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	strip.add_child(hb)

	slots.clear()
	for i in range(4):
		var sp := PanelContainer.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.custom_minimum_size = Vector2(110, 60)
		sp.add_theme_stylebox_override("panel", DetourUITheme.make_slot_style(false))
		hb.add_child(sp)

		var cell := Control.new()
		cell.set_anchors_preset(Control.PRESET_FULL_RECT)
		sp.add_child(cell)

		var icon_tr := TextureRect.new()
		icon_tr.anchor_left = 0.12
		icon_tr.anchor_right = 0.88
		icon_tr.anchor_top = 0.14
		icon_tr.anchor_bottom = 0.74
		icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(icon_tr)

		var kl := Label.new()
		kl.text = "[%d]" % (i + 1)
		kl.anchor_left = 0.04
		kl.anchor_right = 0.35
		kl.anchor_top = 0.02
		kl.anchor_bottom = 0.30
		DetourUITheme.style_label(kl, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_SILVER)
		cell.add_child(kl)

		var ql := Label.new()
		ql.text = ""
		ql.anchor_left = 0.55
		ql.anchor_right = 0.96
		ql.anchor_top = 0.02
		ql.anchor_bottom = 0.30
		ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		DetourUITheme.style_label(ql, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_BONE)
		cell.add_child(ql)

		var nl := Label.new()
		nl.text = "EMPTY"
		nl.anchor_left = 0.04
		nl.anchor_right = 0.96
		nl.anchor_top = 0.72
		nl.anchor_bottom = 0.98
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DetourUITheme.style_label(nl, DetourUITheme.FONT_MONO_BOLD, 10, DetourUITheme.C_BONE)
		cell.add_child(nl)

		slots.append({"panel": sp, "icon": icon_tr, "key": kl, "qty": ql, "name": nl})


func apply_style() -> void:
	if strip != null:
		strip.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.032, 0.84), DetourUITheme.C_BORDER_SUBTLE, 10, 6)
		)


static func item_qty_short(inventory: SurvivalInventory, iid: String) -> String:
	if inventory == null:
		return ""
	match iid:
		"flashlight": return "%.0f%%" % inventory.flashlight_battery
		"ration": return str(inventory.rations)
		"water", "canteen": return "%.1fL" % (inventory.clean_water_liters + inventory.raw_water_liters)
		"medkit": return str(inventory.medkits)
		"flare": return str(inventory.road_flares)
		"battery": return str(inventory.batteries)
		"diesel": return "%.0fL" % inventory.diesel_liters
		"radio": return "%.1f" % inventory.radio_freq_mhz
	return ""


func refresh(inventory: SurvivalInventory, icon_cb: Callable) -> void:
	if inventory == null:
		return
	var inp_svc := InputRebindService.get_service()
	var q_acts := ["quick_slot_1", "quick_slot_2", "quick_slot_3", "quick_slot_4"]
	for i in range(mini(4, slots.size())):
		var sl: Dictionary = slots[i]
		var iid: String = inventory.quick_slots[i] if i < inventory.quick_slots.size() else ""
		var is_active: bool = (i == inventory.active_hotbar_slot and inventory.equipped_item_id == iid and iid != "")
		(sl["panel"] as PanelContainer).add_theme_stylebox_override("panel", DetourUITheme.make_slot_style(is_active))
		(sl["icon"] as TextureRect).texture = (icon_cb.call(iid) as Texture2D) if (iid != "" and icon_cb.is_valid()) else null
		(sl["qty"] as Label).text = item_qty_short(inventory, iid)
		(sl["name"] as Label).text = iid.to_upper() if iid != "" else "EMPTY"
		var kl := sl["key"] as Label
		kl.text = "[%s]" % inp_svc.get_action_key_label(q_acts[i])
		kl.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(DetourUITheme.C_FINE_GREEN if is_active else DetourUITheme.C_SILVER))


func update_visibility(sheet_none: bool, controls_unlocked: bool, inventory: SurvivalInventory, icon_cb: Callable) -> void:
	if strip == null:
		return
	var show_hb: bool = sheet_none and controls_unlocked
	strip.visible = show_hb
	if wrap != null:
		wrap.visible = show_hb
	if show_hb:
		strip.modulate.a = 0.94
		refresh(inventory, icon_cb)
