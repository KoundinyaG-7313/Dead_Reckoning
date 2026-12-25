class_name WeaponSystem
extends Node3D

## Ballistic Firearms & Damage System for Dead Reckoning (Pistol 9mm / Bolt-Action 7.62mm).
## Integrates hitscan raycasts, ADS zoom, recoil kick, muzzle flash, tracer streaks, hit sparks,
## reload timing, synthesized WAV SFX, wildlife/threat damage routing, and a minimal diegetic ammo HUD.

const WEAPON_SPECS: Dictionary = {
	"pistol": {
		"label": "9MM PISTOL",
		"dmg": 34.0,
		"fire_cd": 0.24,
		"reload_s": 1.25,
		"mag_size": 12,
		"ads_fov": 52.0,
		"spread_hip": 0.016,
		"spread_ads": 0.004,
		"recoil_p": 1.85,
		"recoil_y": 0.55,
		"sfx": "res://assets/audio/sfx/weapons/pistol_shot.wav",
		"range": 115.0,
	},
	"rifle": {
		"label": "7.62MM RIFLE",
		"dmg": 96.0,
		"fire_cd": 0.88,
		"reload_s": 1.85,
		"mag_size": 5,
		"ads_fov": 38.0,
		"spread_hip": 0.022,
		"spread_ads": 0.0015,
		"recoil_p": 4.2,
		"recoil_y": 0.9,
		"sfx": "res://assets/audio/sfx/weapons/rifle_shot.wav",
		"range": 185.0,
	},
}

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _wildlife: WildlifeSystem
var _threats: ThreatsSystem
var _diegetic_ui: DiegeticUIManager

var _fire_cd: float = 0.0
var _reload_timer: float = 0.0
var _reloading_id: String = ""
var _ads_active: bool = false
var _base_fov: float = 68.0
var _hit_marker_t: float = 0.0
var _hit_kill: bool = false
var _flash_t: float = 0.0
var _tracer_t: float = 0.0

var _muzzle_light: OmniLight3D
var _tracer_mi: MeshInstance3D
var _tracer_mat: StandardMaterial3D
var _spark_mi: MeshInstance3D
var _sfx_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}

var _hud_layer: CanvasLayer
var _ammo_panel: PanelContainer
var _ammo_lbl: Label
var _weapon_lbl: Label
var _crosshair_dot: ColorRect
var _hit_x_lbl: Label


func setup(p_player: ThirdPersonPlayer, p_inv: SurvivalInventory, p_wild: WildlifeSystem, p_threats: ThreatsSystem, p_ui: DiegeticUIManager) -> void:
	_player = p_player
	_inventory = p_inv
	_wildlife = p_wild
	_threats = p_threats
	_diegetic_ui = p_ui
	if _player != null and _player.camera != null:
		_base_fov = _player.camera.fov

	for path in [
		"res://assets/audio/sfx/weapons/pistol_shot.wav",
		"res://assets/audio/sfx/weapons/rifle_shot.wav",
		"res://assets/audio/sfx/weapons/reload.wav",
		"res://assets/audio/sfx/weapons/dry_click.wav",
	]:
		if ResourceLoader.exists(path):
			_sfx_cache[path] = ResourceLoader.load(path)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	_sfx_player.volume_db = -3.0
	add_child(_sfx_player)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.78, 0.42)
	_muzzle_light.light_energy = 7.5
	_muzzle_light.omni_range = 9.0
	_muzzle_light.visible = false
	add_child(_muzzle_light)

	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.albedo_color = Color(1.0, 0.88, 0.56, 0.92)
	_tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tracer_mi = MeshInstance3D.new()
	var t_box := BoxMesh.new(); t_box.size = Vector3(0.012, 0.012, 1.0)
	_tracer_mi.mesh = t_box
	_tracer_mi.material_override = _tracer_mat
	_tracer_mi.visible = false
	add_child(_tracer_mi)

	_spark_mi = MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.08; sm.height = 0.16
	_spark_mi.mesh = sm
	_spark_mi.material_override = _tracer_mat
	_spark_mi.visible = false
	add_child(_spark_mi)

	_build_hud()


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 18
	add_child(_hud_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	_crosshair_dot = ColorRect.new()
	_crosshair_dot.anchor_left = 0.5; _crosshair_dot.anchor_right = 0.5
	_crosshair_dot.anchor_top = 0.5; _crosshair_dot.anchor_bottom = 0.5
	_crosshair_dot.offset_left = -2; _crosshair_dot.offset_right = 2
	_crosshair_dot.offset_top = -2; _crosshair_dot.offset_bottom = 2
	_crosshair_dot.color = Color(0.92, 0.93, 0.90, 0.82)
	_crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair_dot)

	_hit_x_lbl = Label.new()
	_hit_x_lbl.text = "X"
	_hit_x_lbl.anchor_left = 0.5; _hit_x_lbl.anchor_right = 0.5
	_hit_x_lbl.anchor_top = 0.5; _hit_x_lbl.anchor_bottom = 0.5
	_hit_x_lbl.offset_left = -10; _hit_x_lbl.offset_right = 10
	_hit_x_lbl.offset_top = -12; _hit_x_lbl.offset_bottom = 12
	_hit_x_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hit_x_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hit_x_lbl.visible = false
	DetourUITheme.style_label(_hit_x_lbl, DetourUITheme.FONT_HEADER, 16, Color(1.0, 0.92, 0.82))
	root.add_child(_hit_x_lbl)

	_ammo_panel = PanelContainer.new()
	_ammo_panel.anchor_left = 0.83; _ammo_panel.anchor_right = 0.97
	_ammo_panel.anchor_top = 0.84; _ammo_panel.anchor_bottom = 0.94
	_ammo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.03, 0.72), Color(0.55, 0.58, 0.55, 0.35), 14, 8))
	root.add_child(_ammo_panel)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 1); _ammo_panel.add_child(vb)
	_weapon_lbl = Label.new(); _weapon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	DetourUITheme.style_label(_weapon_lbl, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_SILVER)
	vb.add_child(_weapon_lbl)
	_ammo_lbl = Label.new(); _ammo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	DetourUITheme.style_label(_ammo_lbl, DetourUITheme.FONT_HEADER, 22, DetourUITheme.C_BONE)
	vb.add_child(_ammo_lbl)


func _equipped_weapon() -> String:
	if _inventory == null:
		return ""
	var id := _inventory.equipped_item_id
	return id if WEAPON_SPECS.has(id) else ""


func _ui_blocked() -> bool:
	if _player == null or _player.controls_locked:
		return true
	if _diegetic_ui != null and _diegetic_ui.active_sheet != DiegeticUIOverlays.ActiveSheet.NONE:
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if _ui_blocked():
		return
	var wid := _equipped_weapon()
	if wid == "":
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not event.is_echo():
			try_fire()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and (event as InputEventKey).pressed and not event.is_echo():
		if (event as InputEventKey).keycode == KEY_R:
			start_reload()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_fire_cd = maxf(0.0, _fire_cd - delta)
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0 and _muzzle_light != null:
			_muzzle_light.visible = false
	if _tracer_t > 0.0:
		_tracer_t -= delta
		if _tracer_t <= 0.0:
			if _tracer_mi != null: _tracer_mi.visible = false
			if _spark_mi != null: _spark_mi.visible = false
	if _hit_marker_t > 0.0:
		_hit_marker_t -= delta
		if _hit_x_lbl != null:
			_hit_x_lbl.visible = _hit_marker_t > 0.0
			_hit_x_lbl.modulate = Color(1.0, 0.25, 0.20) if _hit_kill else Color(0.95, 0.94, 0.88)

	var wid := _equipped_weapon()
	var show_hud := (wid != "") and (not _ui_blocked())
	if _ammo_panel != null: _ammo_panel.visible = show_hud
	if _crosshair_dot != null: _crosshair_dot.visible = show_hud

	if _reload_timer > 0.0:
		_reload_timer -= delta
		if wid != _reloading_id:
			_reload_timer = 0.0
		elif _reload_timer <= 0.0:
			_finish_reload(wid)

	if show_hud:
		var sp: Dictionary = WEAPON_SPECS[wid]
		_weapon_lbl.text = String(sp["label"]) + (" · RELOADING" if _reload_timer > 0.0 else "")
		if wid == "pistol":
			_ammo_lbl.text = "%d / %d" % [_inventory.mag_9mm, _inventory.ammo_9mm]
		else:
			_ammo_lbl.text = "%d / %d" % [_inventory.mag_762, _inventory.ammo_762]

	# Smooth ADS FOV zoom on RMB
	_ads_active = show_hud and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if _player != null and _player.camera != null and not _player.controls_locked:
		var target_fov: float = _base_fov
		if _ads_active and wid != "":
			target_fov = float(WEAPON_SPECS[wid]["ads_fov"])
		_player.camera.fov = lerpf(_player.camera.fov, target_fov, minf(1.0, delta * 12.0))


func try_fire() -> void:
	var wid := _equipped_weapon()
	if wid == "" or _fire_cd > 0.0 or _reload_timer > 0.0:
		return
	var sp: Dictionary = WEAPON_SPECS[wid]
	var mag_val: int = _inventory.mag_9mm if wid == "pistol" else _inventory.mag_762
	if mag_val <= 0:
		_play_sfx("res://assets/audio/sfx/weapons/dry_click.wav", -4.0)
		start_reload()
		return

	if wid == "pistol":
		_inventory.mag_9mm -= 1
	else:
		_inventory.mag_762 -= 1
	_fire_cd = float(sp["fire_cd"])
	_play_sfx(String(sp["sfx"]), -2.0 if wid == "pistol" else 0.0)

	# Muzzle flash + viewmodel punch + camera recoil
	var cam := _player.camera
	var origin := cam.global_position
	var fwd := -cam.global_transform.basis.z.normalized()
	var spread: float = float(sp["spread_ads"] if _ads_active else sp["spread_hip"])
	var dir := (fwd + cam.global_transform.basis.x * randf_range(-spread, spread) + cam.global_transform.basis.y * randf_range(-spread, spread)).normalized()

	if _muzzle_light != null:
		_muzzle_light.global_position = origin + fwd * 0.55 + cam.global_transform.basis.y * -0.06
		_muzzle_light.visible = true
		_flash_t = 0.055
	_player._pitch = clampf(_player._pitch + deg_to_rad(float(sp["recoil_p"])), deg_to_rad(-82.0), deg_to_rad(80.0))
	_player._yaw += deg_to_rad(randf_range(-float(sp["recoil_y"]), float(sp["recoil_y"])))
	_player.pulse_held_item_use()

	# Raycast priority: wildlife & threats first, then world collision
	var max_d: float = float(sp["range"])
	var dmg: float = float(sp["dmg"])
	var end_p := origin + dir * max_d
	var w_res: Dictionary = _wildlife.try_hit_ray(origin, dir, max_d, dmg) if _wildlife != null else {"hit": false}
	var t_res: Dictionary = _threats.try_hit_ray(origin, dir, max_d, dmg) if _threats != null else {"hit": false}
	var chosen: Dictionary = {"hit": false}
	if bool(w_res.get("hit", false)) and (not bool(t_res.get("hit", false)) or float(w_res["dist"]) <= float(t_res["dist"])):
		chosen = w_res
	elif bool(t_res.get("hit", false)):
		chosen = t_res

	if bool(chosen.get("hit", false)):
		end_p = chosen["pos"] as Vector3
		_hit_marker_t = 0.16
		_hit_kill = bool(chosen.get("killed", false))
		_spark_mi.global_position = end_p
		_spark_mi.visible = true
	else:
		var space := get_world_3d().direct_space_state
		if space != null:
			var rq := PhysicsRayQueryParameters3D.create(origin, end_p)
			rq.exclude = [_player.get_rid()]
			var hit := space.intersect_ray(rq)
			if not hit.is_empty():
				end_p = hit["position"] as Vector3
				_spark_mi.global_position = end_p
				_spark_mi.visible = true

	var t_start := origin + fwd * 0.65 + cam.global_transform.basis.x * 0.08 + cam.global_transform.basis.y * -0.06
	var seg := end_p - t_start
	var slen := minf(seg.length(), 65.0)
	if slen > 0.2 and _tracer_mi != null:
		_tracer_mi.scale = Vector3(1.0, 1.0, slen)
		_tracer_mi.global_position = t_start + seg.normalized() * (slen * 0.5)
		_tracer_mi.look_at(end_p, Vector3.UP)
		_tracer_mi.visible = true
		_tracer_t = 0.055


func start_reload() -> void:
	var wid := _equipped_weapon()
	if wid == "" or _reload_timer > 0.0:
		return
	var sp: Dictionary = WEAPON_SPECS[wid]
	var mag_size: int = int(sp["mag_size"])
	var cur_mag: int = _inventory.mag_9mm if wid == "pistol" else _inventory.mag_762
	var reserve: int = _inventory.ammo_9mm if wid == "pistol" else _inventory.ammo_762
	if cur_mag >= mag_size or reserve <= 0:
		return
	_reloading_id = wid
	_reload_timer = float(sp["reload_s"])
	_play_sfx("res://assets/audio/sfx/weapons/reload.wav", -3.0)


func _finish_reload(wid: String) -> void:
	var sp: Dictionary = WEAPON_SPECS[wid]
	var mag_size: int = int(sp["mag_size"])
	if wid == "pistol":
		var need := mag_size - _inventory.mag_9mm
		var take := mini(need, _inventory.ammo_9mm)
		_inventory.mag_9mm += take
		_inventory.ammo_9mm -= take
	else:
		var need := mag_size - _inventory.mag_762
		var take := mini(need, _inventory.ammo_762)
		_inventory.mag_762 += take
		_inventory.ammo_762 -= take


func _play_sfx(path: String, db: float) -> void:
	var st := _sfx_cache.get(path, null) as AudioStream
	if st != null and _sfx_player != null:
		_sfx_player.stream = st
		_sfx_player.volume_db = db
		_sfx_player.pitch_scale = randf_range(0.96, 1.04)
		_sfx_player.play()
