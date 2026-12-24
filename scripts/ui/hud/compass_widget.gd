class_name UICompassWidget
extends RefCounted

# Analog lensatic compass overlay widget driven by player yaw, geomagnetic anomaly, and strain jitter.

var compass_panel: Control
var compass_dial: DiegeticWidgets.CompassDial
var is_open: bool = false


func build(hud_safe_frame: Control) -> void:
	compass_panel = Control.new()
	compass_panel.anchor_left = 0.03
	compass_panel.anchor_right = 0.03
	compass_panel.anchor_top = 0.72
	compass_panel.anchor_bottom = 0.72
	compass_panel.offset_left = 0
	compass_panel.offset_right = 126
	compass_panel.offset_top = 0
	compass_panel.offset_bottom = 126
	compass_panel.visible = false
	compass_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_safe_frame.add_child(compass_panel)

	compass_dial = DiegeticWidgets.CompassDial.new()
	compass_dial.set_anchors_preset(Control.PRESET_FULL_RECT)
	compass_panel.add_child(compass_dial)


func toggle(inventory: SurvivalInventory, toast_cb: Callable, sfx_cb: Callable) -> bool:
	if inventory == null or not inventory.has_compass:
		if toast_cb.is_valid():
			toast_cb.call("No Lensatic Compass yet. Search wrecks or trail camps.")
		return is_open
	is_open = not is_open
	if sfx_cb.is_valid():
		sfx_cb.call("compass_click", -5.0)
	if compass_panel != null:
		compass_panel.visible = is_open
	return is_open


func update(player: ThirdPersonPlayer, origin: FloatingOrigin, sampler: TerrainSampler, strain_ref: MentalStrainSystem) -> void:
	if not is_open or player == null or compass_dial == null or origin == null:
		return
	var wp := origin.local_to_world(player.global_position)
	var anom: float = 0.0
	if sampler != null:
		var sp := sampler.sample_point(wp.x, wp.z)
		anom = float(sp["anomaly"])
	var true_north_bearing: float = -player.rotation.y
	var glitch: float = 0.0
	if anom > 0.25:
		var t: float = Time.get_ticks_msec() * 0.001
		glitch = anom * (0.45 * sin(t * 2.9) + 0.28 * cos(t * 6.3))
	var strain_jitter: float = strain_ref.compass_jitter_rad if strain_ref != null else 0.0
	compass_dial.needle_rad = true_north_bearing + glitch + strain_jitter
	compass_dial.glitch_amount = maxf(anom, 0.35 if (strain_ref != null and strain_ref.perception_tier >= 2) else 0.0)
	compass_dial.queue_redraw()
