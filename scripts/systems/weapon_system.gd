class_name WeaponSystem
extends Node3D

## Ballistic Firearms & Damage System for Dead Reckoning (Pistol 9mm / Bolt-Action 7.62mm).
## Integrates hitscan raycasts, ADS zoom, recoil kick, muzzle flash, tracer streaks, hit sparks,
## reload timing, ballistic WAV SFX, wildlife/threat damage routing, and a minimal diegetic ammo HUD.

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
		"muzzle_vel": 175.0,
		"drag": 0.22,
		"wood_pen": false,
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
		"muzzle_vel": 285.0,
		"drag": 0.12,
		"wood_pen": true,
	},
}

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _wildlife: WildlifeSystem
var _threats: ThreatsSystem
var _diegetic_ui: DiegeticUIManager
var _strain: MentalStrainSystem
var _impacts: SurfaceImpactSystem

var _fire_cd: float = 0.0
var _reload_timer: float = 0.0
var _reloading_id: String = ""
var _ads_active: bool = false
var _hit_marker_t: float = 0.0
var _hit_kill: bool = false
var _flash_t: float = 0.0
var _flash_frames: int = 0
var _tracer_t: float = 0.0
var _tracer_frames: int = 0
var _tracer_start: Vector3 = Vector3.ZERO
var _tracer_end: Vector3 = Vector3.ZERO
var _tracer_elapsed: float = 0.0
var _smoke_t: float = 0.0
var _recoil_pending: float = 0.0
var _recoil_y_pending: float = 0.0
var _spread_kick: float = 0.0
var _impact_t: float = 0.0
var _impact_hit_entity: bool = false
var _bullets: Array[Dictionary] = []
var _bullet_mesh: BoxMesh
var _bullet_mat: StandardMaterial3D

var _muzzle_light: OmniLight3D
var _muzzle_flash_mi: MeshInstance3D
var _muzzle_flash_mat: StandardMaterial3D
var _smoke_mi: MeshInstance3D
var _smoke_mat: StandardMaterial3D
var _tracer_mi: MeshInstance3D
var _tracer_mat: StandardMaterial3D
var _impact_mi: MeshInstance3D
var _impact_mat: StandardMaterial3D
var _sfx_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}

var _hud_layer: CanvasLayer
var _ammo_panel: PanelContainer
var _ammo_lbl: Label
var _weapon_lbl: Label
var _reload_bar_bg: ColorRect
var _reload_bar_fill: ColorRect
var _hint_lbl: Label
var _crosshair_dot: ColorRect
var _crosshair_ticks: Array[ColorRect] = []
var _hit_x_lbl: Label


func setup(p_player: ThirdPersonPlayer, p_inv: SurvivalInventory, p_wild: WildlifeSystem, p_threats: ThreatsSystem, p_ui: DiegeticUIManager) -> void:
	_player = p_player
	_inventory = p_inv
	_wildlife = p_wild
	_threats = p_threats
	_diegetic_ui = p_ui

	for path in [
		"res://assets/audio/sfx/weapons/pistol_shot.wav",
		"res://assets/audio/sfx/weapons/rifle_shot.wav",
		"res://assets/audio/sfx/weapons/reload.wav",
		"res://assets/audio/sfx/weapons/dry_click.wav",
	]:
		if ResourceLoader.exists(path):
			_sfx_cache[path] = ResourceLoader.load(path)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = AudioBankLoader.safe_bus("WorldSFX")
	_sfx_player.volume_db = -3.0
	add_child(_sfx_player)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.78, 0.42)
	_muzzle_light.light_energy = 8.5
	_muzzle_light.omni_range = 10.5
	_muzzle_light.visible = false
	add_child(_muzzle_light)

	var mf_grad := Gradient.new()
	mf_grad.offsets = PackedFloat32Array([0.0, 0.28, 0.62, 1.0])
	mf_grad.colors = PackedColorArray([
		Color(1.0, 0.96, 0.78, 1.0),
		Color(1.0, 0.66, 0.18, 0.78),
		Color(0.95, 0.30, 0.05, 0.22),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var mf_tex := GradientTexture2D.new()
	mf_tex.gradient = mf_grad
	mf_tex.fill = GradientTexture2D.FILL_RADIAL
	mf_tex.fill_from = Vector2(0.5, 0.5)
	mf_tex.fill_to = Vector2(1.0, 0.5)
	mf_tex.width = 64
	mf_tex.height = 64
	_muzzle_flash_mat = StandardMaterial3D.new()
	_muzzle_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_muzzle_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_muzzle_flash_mat.albedo_texture = mf_tex
	_muzzle_flash_mat.albedo_color = Color(1.0, 0.92, 0.72, 0.95)
	_muzzle_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_muzzle_flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_muzzle_flash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_muzzle_flash_mat.billboard_keep_scale = true
	_muzzle_flash_mi = MeshInstance3D.new()
	var mf_quad := QuadMesh.new()
	mf_quad.size = Vector2(0.22, 0.22)
	_muzzle_flash_mi.mesh = mf_quad
	_muzzle_flash_mi.material_override = _muzzle_flash_mat
	_muzzle_flash_mi.visible = false
	add_child(_muzzle_flash_mi)

	var sm_grad := Gradient.new()
	sm_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	sm_grad.colors = PackedColorArray([Color(0.76, 0.75, 0.72, 0.34), Color(0.62, 0.62, 0.60, 0.14), Color(0.5, 0.5, 0.5, 0.0)])
	var sm_tex := GradientTexture2D.new()
	sm_tex.gradient = sm_grad
	sm_tex.fill = GradientTexture2D.FILL_RADIAL
	sm_tex.fill_from = Vector2(0.5, 0.5)
	sm_tex.fill_to = Vector2(1.0, 0.5)
	sm_tex.width = 64; sm_tex.height = 64
	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.albedo_texture = sm_tex
	_smoke_mat.albedo_color = Color(0.82, 0.80, 0.76, 0.32)
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_smoke_mat.billboard_keep_scale = true
	_smoke_mi = MeshInstance3D.new()
	var sm_q := QuadMesh.new(); sm_q.size = Vector2(0.32, 0.32)
	_smoke_mi.mesh = sm_q
	_smoke_mi.material_override = _smoke_mat
	_smoke_mi.visible = false
	add_child(_smoke_mi)

	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_tracer_mat.albedo_color = Color(1.0, 0.84, 0.48, 0.62)
	_tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tracer_mi = MeshInstance3D.new()
	# Fast compact ballistic streak pellet (1.4m long, NOT a continuous 65m laser beam!)
	var t_box := BoxMesh.new(); t_box.size = Vector3(0.008, 0.008, 1.4)
	_tracer_mi.mesh = t_box
	_tracer_mi.material_override = _tracer_mat
	_tracer_mi.visible = false
	add_child(_tracer_mi)

	_bullet_mesh = BoxMesh.new()
	_bullet_mesh.size = Vector3(0.014, 0.014, 1.85)
	_bullet_mat = StandardMaterial3D.new()
	_bullet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bullet_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_bullet_mat.albedo_color = Color(1.0, 0.84, 0.44, 0.82)
	_bullet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var imp_grad := Gradient.new()
	imp_grad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	imp_grad.colors = PackedColorArray([
		Color(0.86, 0.80, 0.68, 0.75),
		Color(0.68, 0.64, 0.56, 0.42),
		Color(0.50, 0.48, 0.44, 0.14),
		Color(0.42, 0.40, 0.38, 0.0),
	])
	var imp_tex := GradientTexture2D.new()
	imp_tex.gradient = imp_grad
	imp_tex.fill = GradientTexture2D.FILL_RADIAL
	imp_tex.fill_from = Vector2(0.5, 0.5)
	imp_tex.fill_to = Vector2(1.0, 0.5)
	imp_tex.width = 64
	imp_tex.height = 64
	_impact_mat = StandardMaterial3D.new()
	_impact_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_impact_mat.albedo_texture = imp_tex
	_impact_mat.albedo_color = Color(0.76, 0.72, 0.64, 0.72)
	_impact_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_impact_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_impact_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_impact_mat.billboard_keep_scale = true
	_impact_mi = MeshInstance3D.new()
	var imp_q := QuadMesh.new()
	imp_q.size = Vector2(0.36, 0.36)
	_impact_mi.mesh = imp_q
	_impact_mi.material_override = _impact_mat
	_impact_mi.visible = false
	add_child(_impact_mi)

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
	_crosshair_dot.offset_left = -1.5; _crosshair_dot.offset_right = 1.5
	_crosshair_dot.offset_top = -1.5; _crosshair_dot.offset_bottom = 1.5
	_crosshair_dot.color = Color(0.94, 0.94, 0.90, 0.85)
	_crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair_dot)

	_crosshair_ticks.clear()
	for _ti in range(4):
		var tk := ColorRect.new()
		tk.anchor_left = 0.5; tk.anchor_right = 0.5
		tk.anchor_top = 0.5; tk.anchor_bottom = 0.5
		tk.color = Color(0.94, 0.94, 0.90, 0.72)
		tk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(tk)
		_crosshair_ticks.append(tk)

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
	_ammo_panel.anchor_left = 0.815; _ammo_panel.anchor_right = 0.97
	_ammo_panel.anchor_top = 0.945; _ammo_panel.anchor_bottom = 0.945
	_ammo_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_ammo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.03, 0.72), Color(0.55, 0.58, 0.55, 0.35), 14, 8))
	root.add_child(_ammo_panel)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 2); _ammo_panel.add_child(vb)
	_weapon_lbl = Label.new(); _weapon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	DetourUITheme.style_label(_weapon_lbl, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_SILVER)
	vb.add_child(_weapon_lbl)
	_ammo_lbl = Label.new(); _ammo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	DetourUITheme.style_label(_ammo_lbl, DetourUITheme.FONT_HEADER, 22, DetourUITheme.C_BONE)
	vb.add_child(_ammo_lbl)
	_reload_bar_bg = ColorRect.new()
	_reload_bar_bg.custom_minimum_size = Vector2(0, 3)
	_reload_bar_bg.color = Color(0.18, 0.20, 0.22, 0.75)
	_reload_bar_bg.visible = false
	_reload_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_reload_bar_bg)
	_reload_bar_fill = ColorRect.new()
	_reload_bar_fill.anchor_left = 0.0; _reload_bar_fill.anchor_top = 0.0
	_reload_bar_fill.anchor_right = 0.0; _reload_bar_fill.anchor_bottom = 1.0
	_reload_bar_fill.color = Color(0.94, 0.76, 0.34, 0.95)
	_reload_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reload_bar_bg.add_child(_reload_bar_fill)
	_hint_lbl = Label.new()
	_hint_lbl.text = "LMB Fire · RMB Aim · R Reload"
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	DetourUITheme.style_label(_hint_lbl, DetourUITheme.FONT_TECH, 9, Color(0.68, 0.70, 0.68, 0.72))
	vb.add_child(_hint_lbl)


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
	if _flash_t > 0.0 or _flash_frames > 0:
		_flash_t = maxf(0.0, _flash_t - delta)
		_flash_frames = maxi(0, _flash_frames - 1)
		var show_flash: bool = (_flash_t > 0.0 or _flash_frames > 0)
		if _muzzle_flash_mi != null:
			_muzzle_flash_mi.visible = show_flash
		if _muzzle_light != null:
			_muzzle_light.visible = show_flash
	if _tracer_t > 0.0 or _tracer_frames > 0:
		_tracer_t = maxf(0.0, _tracer_t - delta)
		_tracer_elapsed += delta
		_tracer_frames = maxi(0, _tracer_frames - 1)
		var show_tracer: bool = (_tracer_t > 0.0 or _tracer_frames > 0)
		if show_tracer and _tracer_mi != null:
			var t_frac: float = clampf(_tracer_elapsed / 0.085, 0.05, 0.90)
			var seg_v: Vector3 = _tracer_end - _tracer_start
			var seg_len: float = seg_v.length()
			if seg_len <= 0.45:
				_tracer_mi.visible = false
			else:
				var travel: float = clampf(maxf(1.8, seg_len * t_frac), 0.0, seg_len - 0.35)
				var t_pos: Vector3 = _tracer_start + seg_v.normalized() * travel
				if not _orient_tracer(t_pos, _tracer_end):
					_tracer_mi.visible = false
		elif not show_tracer:
			if _tracer_mi != null: _tracer_mi.visible = false
	if _impact_t > 0.0 and _impact_mi != null:
		_impact_t = maxf(0.0, _impact_t - delta)
		var it_n: float = clampf(_impact_t / 0.28, 0.0, 1.0)
		var ik: float = lerpf(2.15, 0.55, it_n)
		_impact_mi.scale = Vector3(ik, ik, ik)
		var base_c: Color = Color(1.0, 0.54, 0.24) if _impact_hit_entity else Color(0.76, 0.72, 0.64)
		base_c.a = it_n * 0.78
		_impact_mat.albedo_color = base_c
		_impact_mi.visible = _impact_t > 0.0
	if _smoke_t > 0.0 and _smoke_mi != null:
		_smoke_t = maxf(0.0, _smoke_t - delta)
		_smoke_mi.global_position += Vector3(0.0, delta * 0.45, 0.0)
		var sk: float = lerpf(1.9, 0.65, _smoke_t / 0.42)
		_smoke_mi.scale = Vector3(sk, sk, sk)
		_smoke_mat.albedo_color.a = clampf((_smoke_t / 0.42) * 0.34, 0.0, 0.34)
		_smoke_mi.visible = _smoke_t > 0.0
	if _hit_marker_t > 0.0:
		_hit_marker_t -= delta
		if _hit_x_lbl != null:
			_hit_x_lbl.visible = _hit_marker_t > 0.0
			_hit_x_lbl.modulate = Color(1.0, 0.25, 0.20) if _hit_kill else Color(0.95, 0.94, 0.88)

	# Damped recoil spring-back (recovers ~62% pitch and ~55% yaw smoothly after shot kick)
	if _ui_blocked():
		_recoil_pending = 0.0
		_recoil_y_pending = 0.0
	elif _player != null:
		var rec_rate: float = minf(1.0, delta * 9.5)
		if _recoil_pending > 0.0001:
			var step_p: float = _recoil_pending * rec_rate
			_player._pitch = clampf(_player._pitch - step_p, deg_to_rad(-82.0), deg_to_rad(80.0))
			_recoil_pending -= step_p
		else:
			_recoil_pending = 0.0
		if absf(_recoil_y_pending) > 0.0001:
			var step_y: float = _recoil_y_pending * rec_rate
			_player._yaw -= step_y
			_recoil_y_pending -= step_y
		else:
			_recoil_y_pending = 0.0
	_spread_kick = maxf(0.0, _spread_kick - delta * 34.0)

	var wid := _equipped_weapon()
	var show_hud := (wid != "") and (not _ui_blocked())
	if _ammo_panel != null: _ammo_panel.visible = show_hud
	if _crosshair_dot != null: _crosshair_dot.visible = show_hud
	for tk in _crosshair_ticks:
		tk.visible = show_hud

	if _reload_timer > 0.0:
		_reload_timer -= delta
		if wid != _reloading_id:
			_reload_timer = 0.0
		elif _reload_timer <= 0.0:
			_finish_reload(wid)

	if show_hud:
		var sp: Dictionary = WEAPON_SPECS[wid]
		var reloading: bool = _reload_timer > 0.0
		_weapon_lbl.text = String(sp["label"]) + (" · RELOADING" if reloading else "")
		var cur_mag: int = _inventory.mag_9mm if wid == "pistol" else _inventory.mag_762
		var reserve: int = _inventory.ammo_9mm if wid == "pistol" else _inventory.ammo_762
		_ammo_lbl.text = "%d / %d" % [cur_mag, reserve]
		var low_thresh: int = 2 if wid == "pistol" else 1
		var ammo_col: Color = Color(0.96, 0.30, 0.24) if cur_mag <= 0 else (Color(0.98, 0.72, 0.26) if cur_mag <= low_thresh else DetourUITheme.C_BONE)
		_ammo_lbl.add_theme_color_override("font_color", ammo_col)
		if _reload_bar_bg != null and _reload_bar_fill != null:
			_reload_bar_bg.visible = reloading
			if reloading:
				var total_r: float = maxf(0.05, float(sp["reload_s"]))
				_reload_bar_fill.anchor_right = clampf(1.0 - (_reload_timer / total_r), 0.0, 1.0)

	# Delegate ALL camera.fov ownership to ThirdPersonPlayer to avoid FOV fighting
	_ads_active = show_hud and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if show_hud and _crosshair_ticks.size() == 4:
		var base_gap: float = 5.0 if _ads_active else (7.0 if (_player != null and _player.is_crouching_now) else 10.5)
		if _player != null and _player.is_sprinting_now:
			base_gap += 6.5
		var gap: float = base_gap + _spread_kick
		var ln: float = 6.0 if not _ads_active else 4.5
		# Left, Right, Top, Bottom ticks
		_crosshair_ticks[0].offset_left = -(gap + ln); _crosshair_ticks[0].offset_right = -gap
		_crosshair_ticks[0].offset_top = -1.0; _crosshair_ticks[0].offset_bottom = 1.0
		_crosshair_ticks[1].offset_left = gap; _crosshair_ticks[1].offset_right = gap + ln
		_crosshair_ticks[1].offset_top = -1.0; _crosshair_ticks[1].offset_bottom = 1.0
		_crosshair_ticks[2].offset_left = -1.0; _crosshair_ticks[2].offset_right = 1.0
		_crosshair_ticks[2].offset_top = -(gap + ln); _crosshair_ticks[2].offset_bottom = -gap
		_crosshair_ticks[3].offset_left = -1.0; _crosshair_ticks[3].offset_right = 1.0
		_crosshair_ticks[3].offset_top = gap; _crosshair_ticks[3].offset_bottom = gap + ln
	if _player != null:
		if _ads_active and wid != "" and not _player.controls_locked:
			_player.ads_fov_override = float(WEAPON_SPECS[wid]["ads_fov"])
		else:
			_player.ads_fov_override = -1.0


func _exit_tree() -> void:
	if _player != null and is_instance_valid(_player):
		_player.ads_fov_override = -1.0


func set_strain_system(p_strain: MentalStrainSystem) -> void:
	_strain = p_strain


func set_impact_system(p_impacts: SurfaceImpactSystem) -> void:
	_impacts = p_impacts


func apply_origin_shift(shift_vec: Vector3) -> void:
	for b in _bullets:
		b["pos"] = (b["pos"] as Vector3) - shift_vec
		var mi := b.get("node") as Node3D
		if mi != null and is_instance_valid(mi):
			mi.position -= shift_vec


func _physics_process(delta: float) -> void:
	if _bullets.is_empty():
		return
	var keep: Array[Dictionary] = []
	for b in _bullets:
		if _step_bullet(b, delta):
			keep.append(b)
	_bullets = keep


func _step_bullet(b: Dictionary, dt: float) -> bool:
	var prev_p: Vector3 = b["pos"]
	var vel: Vector3 = b["vel"]
	var drag: float = float(b["drag"])
	vel *= maxf(0.15, 1.0 - drag * dt)
	vel.y -= 9.8 * dt
	var next_p := prev_p + vel * dt
	var seg := next_p - prev_p
	var seg_len := seg.length()
	if seg_len < 0.001:
		return false
	var dir := seg / seg_len
	b["dist"] = float(b["dist"]) + seg_len
	if float(b["dist"]) > float(b["max_d"]) or vel.length() < 28.0:
		var old_n := b.get("node") as Node3D
		if old_n != null and is_instance_valid(old_n):
			old_n.queue_free()
		return false

	# Swept entity checks first (wildlife & threats)
	var dmg: float = float(b["dmg"])
	var w_res: Dictionary = _wildlife.try_hit_ray(prev_p, dir, seg_len, dmg) if _wildlife != null else {"hit": false}
	var t_res: Dictionary = _threats.try_hit_ray(prev_p, dir, seg_len, dmg) if _threats != null else {"hit": false}
	var hit_entity := false
	var chosen: Dictionary = {"hit": false}
	var is_mycelial := false
	if bool(w_res.get("hit", false)) and (not bool(t_res.get("hit", false)) or float(w_res["dist"]) <= float(t_res["dist"])):
		chosen = w_res; hit_entity = true; is_mycelial = false
	elif bool(t_res.get("hit", false)):
		chosen = t_res; hit_entity = true; is_mycelial = true
	if hit_entity:
		var ep: Vector3 = chosen["pos"]
		_hit_marker_t = 0.16
		_hit_kill = bool(chosen.get("killed", false))
		_impact_hit_entity = true
		_impact_t = 0.28
		if _impact_mi != null:
			_impact_mi.global_position = ep
			_impact_mi.scale = Vector3.ONE * 0.55
			_impact_mi.visible = true
		if _impacts != null:
			_impacts.register_entity_hit(ep, dir, is_mycelial)
		var en := b.get("node") as Node3D
		if en != null and is_instance_valid(en):
			en.queue_free()
		return false

	# Swept world physics check (glass pierce, shallow ricochet, wood penetration, crater/puncture)
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	if space != null:
		var rq := PhysicsRayQueryParameters3D.create(prev_p, next_p)
		var ex: Array[RID] = []
		if _player != null: ex.append(_player.get_rid())
		for er in (b.get("exclude", []) as Array):
			ex.append(er as RID)
		rq.exclude = ex
		var hit := space.intersect_ray(rq)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			var hn: Vector3 = hit.get("normal", Vector3.UP)
			var col_n := hit.get("collider", null) as Node
			_impact_hit_entity = false
			if _impacts == null:
				_impact_t = 0.28
				if _impact_mi != null:
					_impact_mi.global_position = hp + hn * 0.08
					_impact_mi.scale = Vector3.ONE * 0.55
					_impact_mi.visible = true
			var surf := _impacts.register_impact(hp, hn, dir, col_n, "bullet", dmg) if _impacts != null else "concrete"
			# Glass shatters & round continues through at reduced velocity
			if surf == "glass":
				if col_n is CollisionObject3D:
					(b["exclude"] as Array).append((col_n as CollisionObject3D).get_rid())
				b["pos"] = hp + dir * 0.10
				b["vel"] = vel * 0.86
				b["dmg"] = dmg * 0.88
				return true
			# Shallow grazing ricochet off steel or concrete
			if int(b["ricochets"]) > 0 and (surf == "steel" or surf == "concrete") and absf(dir.dot(hn)) < 0.36:
				b["ricochets"] = int(b["ricochets"]) - 1
				var bounce_d := dir.bounce(hn).normalized()
				b["pos"] = hp + hn * 0.06
				b["vel"] = bounce_d * (vel.length() * 0.52)
				b["dmg"] = dmg * 0.48
				if _impacts != null:
					_impacts.spawn_ricochet(hp, hn, dir)
				return true
			# High-velocity 7.62mm rifle punches through thin wood surfaces once
			if bool(b["wood_pen"]) and int(b["pen_left"]) > 0 and surf == "wood":
				b["pen_left"] = int(b["pen_left"]) - 1
				if col_n is CollisionObject3D:
					(b["exclude"] as Array).append((col_n as CollisionObject3D).get_rid())
				b["pos"] = hp + dir * 0.28
				b["vel"] = vel * 0.62
				b["dmg"] = dmg * 0.60
				return true
			var bn := b.get("node") as Node3D
			if bn != null and is_instance_valid(bn):
				bn.queue_free()
			return false

	b["pos"] = next_p
	b["vel"] = vel
	var mi := b.get("node") as MeshInstance3D
	if mi != null and is_instance_valid(mi):
		var up_v := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
		mi.global_position = next_p - dir * 0.85
		mi.look_at(next_p + dir, up_v)
	return true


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
	var cam_origin := cam.global_position
	var fwd := -cam.global_transform.basis.z.normalized()
	var spread: float = float(sp["spread_ads"] if _ads_active else sp["spread_hip"])
	var dir := (fwd + cam.global_transform.basis.x * randf_range(-spread, spread) + cam.global_transform.basis.y * randf_range(-spread, spread)).normalized()

	# In third-person, start the ballistic ray past the player plane so walls behind the camera never eat shots
	var min_cam_dist: float = 0.0 if _player.is_first_person else maxf(0.0, (_player.global_position - cam_origin).dot(fwd) + 0.25)
	var origin := cam_origin + dir * min_cam_dist
	var muzzle_pos: Vector3 = _player.get_active_muzzle_world_pos()

	if _muzzle_light != null:
		_muzzle_light.global_position = muzzle_pos
		_muzzle_light.visible = true
	if _muzzle_flash_mi != null:
		_muzzle_flash_mi.global_position = muzzle_pos
		var mf_s: float = randf_range(0.82, 1.18) * (1.05 if wid == "rifle" else 0.72)
		_muzzle_flash_mi.scale = Vector3(mf_s, mf_s, mf_s)
		_muzzle_flash_mi.visible = true
	if _smoke_mi != null:
		_smoke_mi.global_position = muzzle_pos + dir * 0.14
		_smoke_mi.scale = Vector3(0.65, 0.65, 0.65)
		_smoke_mi.visible = true
		_smoke_t = 0.42
	_flash_t = 0.065
	_flash_frames = 2
	var rec_p: float = deg_to_rad(float(sp["recoil_p"]))
	var rec_y: float = deg_to_rad(randf_range(-float(sp["recoil_y"]), float(sp["recoil_y"])))
	_player._pitch = clampf(_player._pitch + rec_p, deg_to_rad(-82.0), deg_to_rad(80.0))
	_player._yaw += rec_y
	_recoil_pending = minf(_recoil_pending + rec_p * 0.62, deg_to_rad(10.0))
	_recoil_y_pending = clampf(_recoil_y_pending + rec_y * 0.55, deg_to_rad(-4.0), deg_to_rad(4.0))
	_spread_kick = minf(14.0, _spread_kick + (9.5 if wid == "rifle" else 6.0))
	_player.pulse_held_item_use()
	# Acoustic pressure: gunfire spikes stress, startles prey, and draws nearby Stage-3 contacts
	var shot_radius: float = 75.0 if wid == "rifle" else 48.0
	if _strain != null:
		_strain.add_strain(3.5 if wid == "rifle" else 2.0)
	if _wildlife != null:
		_wildlife.alert_gunshot(origin, 65.0 if wid == "rifle" else 42.0)
	if _threats != null:
		_threats.alert_gunshot(origin, shot_radius)

	# Eject spinning brass casing from weapon right side
	if _impacts != null:
		_impacts.spawn_shell_casing(muzzle_pos, cam.global_transform.basis.x.normalized(), cam.global_transform.basis.y.normalized(), fwd, wid == "rifle")

	# Spawn real physical ballistic projectile (velocity + gravity drop + drag + ricochet + penetration)
	var b_mi := MeshInstance3D.new()
	b_mi.mesh = _bullet_mesh
	b_mi.material_override = _bullet_mat
	b_mi.scale = Vector3(1.2, 1.2, 1.25) if wid == "rifle" else Vector3(0.85, 0.85, 0.85)
	b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b_mi)
	var b_up := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
	b_mi.global_position = origin
	b_mi.look_at(origin + dir * 2.0, b_up)
	var b_rec := {
		"node": b_mi,
		"pos": origin,
		"vel": dir * float(sp.get("muzzle_vel", 185.0)),
		"drag": float(sp.get("drag", 0.20)),
		"dmg": float(sp["dmg"]),
		"dist": 0.0,
		"max_d": float(sp["range"]),
		"ricochets": 1,
		"wood_pen": bool(sp.get("wood_pen", false)),
		"pen_left": 1 if bool(sp.get("wood_pen", false)) else 0,
		"exclude": [],
	}
	# Step initial 12ms immediately for zero-latency point-blank hits
	if _step_bullet(b_rec, 0.012):
		_bullets.append(b_rec)


func _orient_tracer(pos: Vector3, target: Vector3) -> bool:
	if _tracer_mi == null:
		return false
	var to_t: Vector3 = target - pos
	if to_t.length_squared() < 0.04:
		return false
	var up_vec: Vector3 = Vector3.RIGHT if absf(to_t.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
	_tracer_mi.global_position = pos
	_tracer_mi.look_at(target, up_vec)
	return true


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
