class_name UICompassWidget
extends RefCounted

# Analog compass overlay widget driven by player yaw, geomagnetic anomaly, and strain jitter.
# Starts with a cracked pocket compass (±18° drift, worse while sprinting or in anomalies)
# until the player recovers the true damped Lensatic Field Compass.

var compass_panel: Control
var compass_dial: DiegeticWidgets.CompassDial
var _mode_lbl: Label
var is_open: bool = false


func build(hud_safe_frame: Control) -> void:
	compass_panel = Control.new()
	compass_panel.anchor_left = 0.03
	compass_panel.anchor_right = 0.03
	compass_panel.anchor_top = 0.665
	compass_panel.anchor_bottom = 0.665
	compass_panel.offset_left = 0
	compass_panel.offset_right = 132
	compass_panel.offset_top = 0
	compass_panel.offset_bottom = 148
	compass_panel.visible = false
	compass_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_safe_frame.add_child(compass_panel)

	compass_dial = DiegeticWidgets.CompassDial.new()
	compass_dial.anchor_left = 0.0; compass_dial.anchor_right = 1.0
	compass_dial.anchor_top = 0.0; compass_dial.anchor_bottom = 0.85
	compass_panel.add_child(compass_dial)

	_mode_lbl = Label.new()
	_mode_lbl.anchor_left = 0.0; _mode_lbl.anchor_right = 1.0
	_mode_lbl.anchor_top = 0.84; _mode_lbl.anchor_bottom = 1.0
	_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_mode_lbl, DetourUITheme.FONT_TECH, 9, Color(0.92, 0.70, 0.34, 0.88))
	compass_panel.add_child(_mode_lbl)


func toggle(inventory: SurvivalInventory, toast_cb: Callable, sfx_cb: Callable) -> bool:
	if inventory == null or (not inventory.has_compass and not inventory.has_starter_compass):
		if toast_cb.is_valid():
			toast_cb.call("No compass available.")
		return is_open
	is_open = not is_open
	if sfx_cb.is_valid():
		sfx_cb.call("compass_click", -5.0)
	if compass_panel != null:
		compass_panel.visible = is_open
	if is_open and not inventory.has_compass and toast_cb.is_valid():
		toast_cb.call("Cracked pocket compass (±18° drift) — find a Lensatic for true bearing.")
	return is_open


func update(player: ThirdPersonPlayer, origin: FloatingOrigin, sampler: TerrainSampler, strain_ref: MentalStrainSystem, inventory: SurvivalInventory = null) -> void:
	if not is_open or player == null or compass_dial == null or origin == null:
		return
	var wp := origin.local_to_world(player.global_position)
	var anom: float = 0.0
	if sampler != null:
		var sp := sampler.sample_point(wp.x, wp.z)
		anom = float(sp["anomaly"])
	var t: float = Time.get_ticks_msec() * 0.001
	var is_pocket: bool = (inventory != null and not inventory.has_compass)
	var true_north_bearing: float = -player.rotation.y
	var drift: float = 0.0
	if is_pocket:
		# Cracked pocket compass wanders slowly up to ±18° and destabilizes while sprinting
		var sprint_wobble: float = (0.18 * sin(t * 7.4)) if player.is_sprinting_now else 0.0
		drift = deg_to_rad(18.0) * (0.65 * sin(t * 0.42 + 1.1) + 0.35 * cos(t * 1.15)) + sprint_wobble
	var glitch: float = 0.0
	if anom > 0.25 or (is_pocket and anom > 0.08):
		var anom_mult: float = 1.65 if is_pocket else 1.0
		glitch = anom * anom_mult * (0.45 * sin(t * 2.9) + 0.28 * cos(t * 6.3))
	var strain_jitter: float = strain_ref.compass_jitter_rad if strain_ref != null else 0.0
	compass_dial.is_cracked = is_pocket
	compass_dial.needle_rad = true_north_bearing + drift + glitch + strain_jitter
	compass_dial.glitch_amount = maxf(anom * (1.35 if is_pocket else 1.0), 0.35 if (strain_ref != null and strain_ref.perception_tier >= 2) else 0.0)
	if _mode_lbl != null:
		_mode_lbl.text = "POCKET · ±18° DRIFT" if is_pocket else "LENSATIC · TRUE"
		_mode_lbl.add_theme_color_override("font_color", Color(0.92, 0.68, 0.32, 0.88) if is_pocket else Color(0.76, 0.90, 0.78, 0.85))
	compass_dial.queue_redraw()
