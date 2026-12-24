class_name UIRadioPanel
extends RefCounted

# RF-1994 field transceiver faceplate with VFO tuning, battery swap, gain control, and deployable box action.

var panel: PanelContainer
var tune_btns: Array[Button] = []
var toggle_btn: Button
var battery_btn: Button
var vol_slider: HSlider
var vol_lbl: Label
var cell_lbl: Label
var freq_lbl: Label
var status_lbl: Label
var lock_bar: ProgressBar
var deploy_btn: Button


func build(
	sheets_safe_frame: Control,
	inventory: SurvivalInventory,
	player: ThirdPersonPlayer,
	toast_cb: Callable,
	refresh_cb: Callable,
	get_radio_cb: Callable
) -> void:
	panel = PanelContainer.new()
	panel.anchor_left = 0.20
	panel.anchor_right = 0.80
	panel.anchor_top = 0.14
	panel.anchor_bottom = 0.75
	panel.visible = false
	apply_style()
	sheets_safe_frame.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var title := Label.new()
	title.text = "RF-1994 FIELD TRANSCEIVER · VHF BAND"
	DetourUITheme.style_label(title, DetourUITheme.FONT_HEADER, 18, DetourUITheme.C_BONE)
	vb.add_child(title)

	freq_lbl = Label.new()
	freq_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(freq_lbl, DetourUITheme.FONT_TECH, 34, DetourUITheme.C_FINE_GREEN)
	vb.add_child(freq_lbl)

	var tune_hb := HBoxContainer.new()
	tune_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	tune_hb.add_theme_constant_override("separation", 6)
	vb.add_child(tune_hb)
	tune_btns.clear()
	for step_val in [-0.25, -0.05, -0.01, 0.01, 0.05, 0.25]:
		var btn := Button.new()
		btn.text = "%+.2f" % step_val
		btn.tooltip_text = "%+.2f MHz VFO tune step" % step_val
		DetourUITheme.style_clean_button(btn, DetourUITheme.C_BONE, 11)
		var dv: float = step_val
		btn.pressed.connect(func():
			if inventory != null:
				inventory.radio_freq_mhz = snappedf(clampf(inventory.radio_freq_mhz + dv, 146.00, 152.00), 0.01)
				if refresh_cb.is_valid():
					refresh_cb.call()
		)
		tune_hb.add_child(btn)
		tune_btns.append(btn)

	lock_bar = ProgressBar.new()
	lock_bar.max_value = 100.0
	lock_bar.custom_minimum_size = Vector2(0, 14)
	vb.add_child(lock_bar)

	status_lbl = Label.new()
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(status_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_SILVER)
	vb.add_child(status_lbl)

	var cell_hb := HBoxContainer.new()
	cell_hb.add_theme_constant_override("separation", 10)
	vb.add_child(cell_hb)
	cell_lbl = Label.new()
	cell_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_label(cell_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_BONE)
	cell_hb.add_child(cell_lbl)

	battery_btn = Button.new()
	battery_btn.text = "SWAP 6V CELL"
	DetourUITheme.style_clean_button(battery_btn, DetourUITheme.C_BONE, 11)
	battery_btn.pressed.connect(func():
		if inventory != null:
			inventory.swap_radio_battery()
			if refresh_cb.is_valid():
				refresh_cb.call()
	)
	cell_hb.add_child(battery_btn)

	var vol_hb := HBoxContainer.new()
	vol_hb.add_theme_constant_override("separation", 10)
	vb.add_child(vol_hb)
	vol_lbl = Label.new()
	vol_lbl.custom_minimum_size = Vector2(180, 0)
	DetourUITheme.style_label(vol_lbl, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_SILVER)
	vol_hb.add_child(vol_lbl)

	vol_slider = HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.0
	vol_slider.step = 0.05
	vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_slider.value_changed.connect(func(v: float):
		if inventory != null:
			inventory.radio_volume = v
			if refresh_cb.is_valid():
				refresh_cb.call()
	)
	vol_hb.add_child(vol_slider)

	var mask_hint := Label.new()
	mask_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mask_hint.text = "Tactical tradeoff: higher speaker gain eases dread but masks nearby footsteps, clicks, and blight rustling."
	DetourUITheme.style_label(mask_hint, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_DIM)
	vb.add_child(mask_hint)

	deploy_btn = Button.new()
	deploy_btn.text = "DEPLOY PORTABLE RADIO BOX"
	deploy_btn.name = "RadioDeployBtn"
	DetourUITheme.style_clean_button(deploy_btn, DetourUITheme.C_SILVER, 11)
	deploy_btn.pressed.connect(func():
		var radio_ref: RadioMusicSystem = get_radio_cb.call() as RadioMusicSystem if get_radio_cb.is_valid() else null
		if inventory != null and radio_ref != null and player != null:
			if inventory.has_portable_radio_box:
				inventory.has_portable_radio_box = false
				var drop_p := player.global_position - Basis(Vector3.UP, player.rotation.y).z * 1.1
				radio_ref.deploy_portable_radio_box(drop_p)
				if toast_cb.is_valid():
					toast_cb.call("Deployed Portable Field Radio Box, running local carrier static.")
				if refresh_cb.is_valid():
					refresh_cb.call()
			elif toast_cb.is_valid():
				toast_cb.call("No portable radio box carried. Pick one up at an Outpost or Relay shack.")
	)
	vb.add_child(deploy_btn)

	toggle_btn = Button.new()
	toggle_btn.text = "TOGGLE AUDIO CARRIER"
	DetourUITheme.style_clean_button(toggle_btn, DetourUITheme.C_CAUTION_AMBER, 12)
	toggle_btn.pressed.connect(func():
		if inventory != null:
			inventory.radio_enabled = not inventory.radio_enabled
			if refresh_cb.is_valid():
				refresh_cb.call()
	)
	vb.add_child(toggle_btn)


func apply_style() -> void:
	if panel != null:
		panel.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.035, 0.040, 0.048, 0.94), Color(0.55, 0.58, 0.62, 0.65), 24, 20)
		)


func refresh(inventory: SurvivalInventory, delta_store: ChunkDeltaStore, radio_music_ref: RadioMusicSystem) -> void:
	if inventory == null or freq_lbl == null:
		return
	var f: float = inventory.radio_freq_mhz
	freq_lbl.text = "%.2f MHz" % f
	var match_txt: String = "STATIC CARRIER: sweep 148.20..151.85 MHz (50 kHz grid) for powered relay locks."
	var sig_val: float = 12.0
	if radio_music_ref != null:
		var rec := radio_music_ref.compute_reception()
		sig_val = float(rec["signal"])
		match_txt = String(rec["status"])
	else:
		var tier_now: int = delta_store.relay_escalation_tier if delta_store != null else 0
		if absf(f - 148.42) < 0.025:
			sig_val = 42.0 if tier_now == 0 else minf(92.0, 42.0 + float(tier_now) * 16.0)
			if tier_now == 0:
				match_txt = "OFF-GRID SPLIT CARRIER (148.42 MHz) · +20 kHz above Ch. 5 · Faint single-click pulse, no voice."
			elif tier_now == 1:
				match_txt = "OFF-GRID SPLIT CARRIER (148.42 MHz) · Dry static click followed by clipped unmodulated hum."
			elif tier_now == 2:
				match_txt = "OFF-GRID SPLIT CARRIER (148.42 MHz) · Intermittent breathless carrier echo across ridge steel."
			else:
				match_txt = "OFF-GRID SPLIT CARRIER (148.42 MHz) · Continuous resonant lock converging north on Station HF-01."
		if delta_store != null:
			for tid in delta_store.activated_towers.keys():
				var t: Dictionary = delta_store.activated_towers[tid]
				var tf: float = float(t["freq_mhz"])
				if absf(tf - f) < 0.024:
					sig_val = 96.0
					match_txt = "SIGNAL LOCKED: %s · Automated emergency beacon active." % t["name"]
					break
	lock_bar.value = sig_val
	status_lbl.text = match_txt
	if cell_lbl != null:
		cell_lbl.text = "RADIO CELL: %.0f%%  ·  SPARE 6V: %d  ·  %s" % [inventory.radio_battery, inventory.batteries, "ON" if inventory.radio_enabled else "STANDBY"]
	if vol_lbl != null:
		vol_lbl.text = "SPEAKER GAIN: %.0f%%" % (inventory.radio_volume * 100.0)
	if vol_slider != null and absf(vol_slider.value - inventory.radio_volume) > 0.01:
		vol_slider.set_value_no_signal(inventory.radio_volume)
	if toggle_btn != null:
		toggle_btn.text = "POWER OFF RECEIVER" if inventory.radio_enabled else "POWER ON RECEIVER"
	if deploy_btn != null:
		deploy_btn.disabled = not inventory.has_portable_radio_box
		deploy_btn.text = "DEPLOY PORTABLE RADIO BOX (CARRIED)" if inventory.has_portable_radio_box else "NO PORTABLE RADIO BOX CARRIED"


func get_focus_refs() -> Dictionary:
	return {
		"tune_btns": tune_btns,
		"toggle_btn": toggle_btn,
	}
