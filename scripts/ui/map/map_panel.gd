class_name UIMapPanel
extends RefCounted

# Hosts the interactive UsgsMapController alongside annotation controls and dynamic map lighting.

var panel: PanelContainer
var usgs_map: UsgsMapController
var controls := UIMapAnnotationControls.new()


func build(sheets_safe_frame: Control, toast_cb: Callable, confirm_cb: Callable, feedback_cb: Callable, sfx_cb: Callable, delta_store: ChunkDeltaStore, inventory: SurvivalInventory = null) -> void:
	panel = PanelContainer.new()
	panel.anchor_left = 0.02
	panel.anchor_right = 0.98
	panel.anchor_top = 0.115
	panel.anchor_bottom = 0.96
	panel.visible = false
	apply_style()
	sheets_safe_frame.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	panel.add_child(hb)

	usgs_map = UsgsMapController.new()
	usgs_map.name = "UsgsMapController"
	usgs_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	usgs_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	usgs_map.size_flags_stretch_ratio = 2.05
	usgs_map.status_text_changed.connect(func(txt: String):
		if controls.coord_lbl != null:
			controls.coord_lbl.text = txt
	)
	if toast_cb.is_valid():
		usgs_map.toast_requested.connect(toast_cb)
	hb.add_child(usgs_map)

	controls.build(hb, usgs_map)
	controls.dr_mark_placed.connect(func():
		if sfx_cb.is_valid() and (inventory == null or inventory.has_usgs_map):
			sfx_cb.call("paper_turn", -7.0)
	)
	controls.clear_requested.connect(func():
		if delta_store != null and delta_store.map_strokes.is_empty():
			if feedback_cb.is_valid():
				feedback_cb.call(false, "No grease-pencil marks or stamps on the map to clear.")
			return
		if confirm_cb.is_valid():
			confirm_cb.call(
				"ERASE ALL MAP MARKINGS?",
				"Permanently clears all hand-drawn grease-pencil routes and map stamps across the 64km Cascade Quadrangle.",
				"ERASE ALL",
				func(): usgs_map.clear_all_marks()
			)
	)


func apply_style() -> void:
	if panel != null:
		panel.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.03, 0.035, 0.042, 0.92), DetourUITheme.C_BORDER_SUBTLE, 18, 14)
		)


func refresh_lighting(clock: WorldClockWeather, player: ThirdPersonPlayer, inventory: SurvivalInventory) -> void:
	if usgs_map == null or clock == null:
		return
	var darkness: float = clock.get_darkness_factor()
	if player != null and player.flashlight_enabled and inventory != null and inventory.flashlight_battery > 1.0:
		usgs_map.modulate = Color(0.96, 0.94, 0.90)
	else:
		var f: float = lerpf(0.94, 0.34, darkness)
		usgs_map.modulate = Color(f * 0.94, f * 0.96, f * 1.02)
