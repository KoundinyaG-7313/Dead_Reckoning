class_name ThreatsSystem
extends Node3D

## Blight Threats & Woodland Beings Controller.
## Strictly keeps the two horrors separate - zero self-generated geometry or audio:
## - BLIGHT TENDRILS (dry infected biomes only): CC0 root_cluster_01 / single_root / dry_branches_medium_01
## darkened with sulfur-ochre tint. Clear 1.1s shudder/hiss telegraph, paused by warmth/torch/Green Islands.
## - WOODLAND BEINGS (independent, ambiguous): CC0 base_body_anim.glb scaled tall & narrow (2.5m sapling
## silhouette), matte wet-bark charcoal. Tier 0-1 passive treeline sightings; Tier 2 stalking; Tier 3 pursuit.

signal threat_caption(speaker: String, text: String)

const DRY_BRANCH_PATH: String = "res://assets/models/forest/dry_branches_medium_01/dry_branches_medium_01.gltf"
const TENDRIL_SHADER_PATH: String = "res://shaders/blight_tendril.gdshader"
const BEING_BODY_PATH: String = "res://assets/models/entities/woodland_being_hd.glb"
const BEING_FALLBACK_PATH: String = "res://assets/characters/base_body_anim.glb"
const BEING_GARMENTS: Array[String] = [
	"res://assets/characters/clothing_shirt.glb",
	"res://assets/characters/clothing_jeans.glb",
	"res://assets/characters/clothing_boots.glb",
	"res://assets/characters/clothing_jacket.glb",
]
const CLICK_SFX_PATH: String = "res://assets/audio/sfx/compass_click.ogg"
const HISS_SFX_PATH: String = "res://assets/audio/sfx/radio_squelch/Electromagnetic_Car_Dashboard_Loop_Mono_Elektrousi_03.wav"
const DRONE_SFX_PATH: String = "res://assets/audio/sfx/van_warning/Vehicle_Car_Warning_Interior_Loop_Mono_02.wav"

const BLIGHT_BIOMES: Array[int] = [
	BiomeRegistry.Id.PALE_BONEWOOD,
	BiomeRegistry.Id.MYCORRHIZAL_SINKHOLE,
	BiomeRegistry.Id.SULFUR_RAVINE,
	BiomeRegistry.Id.BURN_SCAR,
	BiomeRegistry.Id.FISSURE_SCAR,
	BiomeRegistry.Id.PETRIFIED_TIMBER_STAND,
]

var active_tendrils: Array[Dictionary] = []
var active_beings: Array[Dictionary] = []
var finale_ring_active: bool = false

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore
var _sampler: TerrainSampler
var _origin: FloatingOrigin
var _strain: MentalStrainSystem
var _world_audio: WorldAudioController
var _radio_music: RadioMusicSystem

var _branch_ps: PackedScene = null
var _tendril_seg_mesh: Mesh = null
var _tendril_base_mesh: Mesh = null
var _tendril_shader: Shader = null
var _tendril_alb: Texture2D = null
var _tendril_nor: Texture2D = null
var _tendril_arm: Texture2D = null
var _tendril_aabb: AABB = AABB()
var _being_ps: PackedScene = null
var _garment_scenes: Array[PackedScene] = []
var _blueprint: WorldBlueprint = null
var _click_clip: AudioStream = null
var _hiss_clip: AudioStream = null
var _drone_clip: AudioStream = null

var _tendril_spawn_timer: float = 4.0
var _being_spawn_timer: float = 18.0
var _being_attack_cooldown: float = 0.0
var _flare_caption_cd: float = 0.0
var _mat_blight_dark: StandardMaterial3D
var _mat_being_bark: StandardMaterial3D


func setup(
	p_player: ThirdPersonPlayer,
	p_inventory: SurvivalInventory,
	p_delta_store: ChunkDeltaStore,
	p_sampler: TerrainSampler,
	p_origin: FloatingOrigin,
	p_strain: MentalStrainSystem,
	p_world_audio: WorldAudioController,
	p_radio_music: RadioMusicSystem
) -> void:
	_player = p_player
	_inventory = p_inventory
	_delta_store = p_delta_store
	_sampler = p_sampler
	_origin = p_origin
	_strain = p_strain
	_world_audio = p_world_audio
	_radio_music = p_radio_music

	_branch_ps = ResourceLoader.load(DRY_BRANCH_PATH) as PackedScene
	_tendril_shader = ResourceLoader.load(TENDRIL_SHADER_PATH) as Shader
	_tendril_seg_mesh = null
	_tendril_base_mesh = null
	if _branch_ps != null:
		var tmp_br := _branch_ps.instantiate()
		var sub_mis := tmp_br.find_children("*", "MeshInstance3D", true, false)
		for smi_n in sub_mis:
			var smi := smi_n as MeshInstance3D
			var nm := String(smi.name).to_lower()
			# Prefer slender 1.04m organic branch "_b" (~5.2k tris) for continuous vertex-bent arms
			if nm.ends_with("_b"):
				_tendril_seg_mesh = smi.mesh
			elif nm.ends_with("_c"):
				_tendril_base_mesh = smi.mesh
		if _tendril_seg_mesh == null and not sub_mis.is_empty():
			_tendril_seg_mesh = (sub_mis[0] as MeshInstance3D).mesh
		if _tendril_base_mesh == null:
			_tendril_base_mesh = _tendril_seg_mesh
		if _tendril_seg_mesh != null:
			_tendril_aabb = _tendril_seg_mesh.get_aabb()
			var src_mat := _tendril_seg_mesh.surface_get_material(0)
			if src_mat is StandardMaterial3D:
				var sm := src_mat as StandardMaterial3D
				_tendril_alb = sm.albedo_texture
				_tendril_nor = sm.normal_texture
				_tendril_arm = sm.roughness_texture
		tmp_br.free()
	_being_ps = ResourceLoader.load(BEING_BODY_PATH) as PackedScene
	if _being_ps == null:
		_being_ps = ResourceLoader.load(BEING_FALLBACK_PATH) as PackedScene
	_garment_scenes.clear()
	if _being_ps != null and BEING_BODY_PATH.ends_with("base_body_anim.glb"):
		for gp in BEING_GARMENTS:
			var gps := ResourceLoader.load(gp) as PackedScene
			if gps != null:
				_garment_scenes.append(gps)
	var parent_world := get_parent()
	if parent_world is CascadeWorldBuilder:
		_blueprint = (parent_world as CascadeWorldBuilder).blueprint
	_click_clip = ResourceLoader.load(CLICK_SFX_PATH) as AudioStream
	_hiss_clip = ResourceLoader.load(HISS_SFX_PATH) as AudioStream
	_drone_clip = ResourceLoader.load(DRONE_SFX_PATH) as AudioStream

	_mat_blight_dark = StandardMaterial3D.new()
	if _tendril_alb != null:
		_mat_blight_dark.albedo_texture = _tendril_alb
	if _tendril_nor != null:
		_mat_blight_dark.normal_enabled = true
		_mat_blight_dark.normal_texture = _tendril_nor
	if _tendril_arm != null:
		_mat_blight_dark.roughness_texture = _tendril_arm
		_mat_blight_dark.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	_mat_blight_dark.albedo_color = Color(0.36, 0.30, 0.21)
	_mat_blight_dark.roughness = 0.88
	_mat_blight_dark.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mat_being_bark = StandardMaterial3D.new()
	_mat_being_bark.albedo_color = Color(0.18, 0.17, 0.15)
	_mat_being_bark.roughness = 0.94
	_mat_being_bark.metallic = 0.0
	_mat_being_bark.metallic_specular = 0.12
	_mat_being_bark.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_being_bark.rim_enabled = true
	_mat_being_bark.rim = 0.07
	_mat_being_bark.rim_tint = 0.18
	var bark_norm_path := "res://assets/textures/knotted_pine_bark/knotted_pine_bark_nor_gl.png"
	if ResourceLoader.exists(bark_norm_path):
		_mat_being_bark.normal_enabled = true
		_mat_being_bark.normal_texture = ResourceLoader.load(bark_norm_path) as Texture2D
		_mat_being_bark.normal_scale = 1.4

	if _strain != null and not _strain.hallucination_glimpse_requested.is_connected(_on_hallucination_glimpse):
		_strain.hallucination_glimpse_requested.connect(_on_hallucination_glimpse)


func _on_hallucination_glimpse(world_pos: Vector3) -> void:
	if active_beings.size() >= 2:
		return
	spawn_woodland_being(world_pos, true)


func _too_close_to_structure(wx: float, wz: float, pad: float = 8.5) -> bool:
	if _blueprint == null:
		return false
	for st in _blueprint.structures:
		var kind := int(st.get("kind", -1))
		if kind == WorldBlueprint.StructureKind.FINALE_CACHE:
			continue
		var sp: Vector3 = st["pos"]
		if Vector2(wx - sp.x, wz - sp.z).length() < pad:
			return true
	return false


func spawn_blight_tendril(world_pos: Vector3) -> Node3D:
	if _origin == null or (_tendril_seg_mesh == null and _branch_ps == null):
		return null
	var local_p: Vector3 = _origin.world_to_local(world_pos)
	var holder := Node3D.new()
	holder.name = "BlightTendril_%d" % Time.get_ticks_msec()
	holder.position = local_p
	add_child(holder)

	# Low grounded dark bark mound/collar anchoring all 3 continuous vertex-bent root arms into soil
	for m_i in range(2):
		var base_mound := MeshInstance3D.new()
		base_mound.mesh = _tendril_base_mesh if _tendril_base_mesh != null else _tendril_seg_mesh
		base_mound.position = Vector3(0.0, -0.015, 0.0)
		base_mound.rotation = Vector3(0.08 * float(m_i), float(m_i) * 1.45 + randf_range(-0.3, 0.3), 0.0)
		base_mound.scale = Vector3(2.2, 1.35, 1.05)
		base_mound.material_override = _mat_blight_dark
		holder.add_child(base_mound)

	var aabb_ctr: Vector3 = _tendril_aabb.get_center()
	var z_min: float = _tendril_aabb.position.z
	var z_len: float = maxf(0.001, _tendril_aabb.size.z)

	var arms: Array = []
	var arm_count: int = 3
	for i in range(arm_count):
		var base_yaw: float = (TAU / float(arm_count)) * float(i) + randf_range(-0.28, 0.28)
		var fan_off: float = (float(i) - 1.0) * 0.58
		var ph: float = randf_range(0.0, TAU)
		var len_sc: float = randf_range(0.92, 1.18)
		var thick: float = randf_range(0.92, 1.16)

		var arm_mi := MeshInstance3D.new()
		arm_mi.name = "TendrilArm_%d" % i
		arm_mi.mesh = _tendril_seg_mesh
		arm_mi.rotation.y = base_yaw
		arm_mi.extra_cull_margin = 2.6
		arm_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

		var sh_mat: Material = _mat_blight_dark
		if _tendril_shader != null:
			var sm := ShaderMaterial.new()
			sm.shader = _tendril_shader
			if _tendril_alb != null:
				sm.set_shader_parameter("albedo_tex", _tendril_alb)
			if _tendril_nor != null:
				sm.set_shader_parameter("normal_tex", _tendril_nor)
			if _tendril_arm != null:
				sm.set_shader_parameter("arm_tex", _tendril_arm)
			sm.set_shader_parameter("u_z_min", z_min)
			sm.set_shader_parameter("u_z_len", z_len)
			sm.set_shader_parameter("u_x_center", aabb_ctr.x)
			sm.set_shader_parameter("u_y_center", aabb_ctr.y)
			sm.set_shader_parameter("u_phase", ph)
			sm.set_shader_parameter("u_fan", fan_off)
			sm.set_shader_parameter("u_len_scale", len_sc)
			sm.set_shader_parameter("u_thickness", thick)
			sm.set_shader_parameter("u_coil_w", 1.0)
			sm.set_shader_parameter("u_rear_w", 0.0)
			sm.set_shader_parameter("u_lash_w", 0.0)
			sm.set_shader_parameter("u_slump_w", 0.0)
			sm.set_shader_parameter("u_sulfur_glow", 0.03)
			sh_mat = sm
		arm_mi.material_override = sh_mat
		holder.add_child(arm_mi)

		arms.append({
			"node": arm_mi,
			"mat": sh_mat,
			"rest_yaw": base_yaw,
			"phase": ph,
			"cur_yaw": base_yaw,
		})

	var sfx := AudioStreamPlayer3D.new()
	sfx.bus = &"Threats" if AudioServer.get_bus_index("Threats") >= 0 else &"Master"
	WorldAudioController.configure_spatial_player(sfx, 6.5, 26.0, 5600.0, -20.0, 1.2, false)
	sfx.volume_db = -8.0
	if _hiss_clip != null:
		sfx.stream = _hiss_clip
	holder.add_child(sfx)

	var rec := {
		"node": holder,
		"world_pos": world_pos,
		"state": "coiled", # coiled -> warning -> lash -> recover
		"timer": 0.0,
		"age": randf_range(0.0, 10.0),
		"base_yaw": randf_range(0.0, TAU),
		"arms": arms,
		"coil_w": 1.0,
		"rear_w": 0.0,
		"lash_w": 0.0,
		"slump_w": 0.0,
		"glow": 0.03,
		"sfx": sfx,
	}
	active_tendrils.append(rec)
	return holder


func spawn_woodland_being(world_pos: Vector3, is_glimpse: bool = false, force_ring_mode: bool = false) -> Node3D:
	if _origin == null or _being_ps == null:
		return null
	var local_p: Vector3 = _origin.world_to_local(world_pos)
	var holder := Node3D.new()
	holder.name = "WoodlandBeing_%d" % Time.get_ticks_msec()
	holder.position = local_p
	add_child(holder)

	var inst := _being_ps.instantiate() as Node3D
	# Gaunt ~2.33m charred-bark horror silhouette (woodland_being_hd.glb is solid full mesh, no garments needed)
	var is_hd_being := (_being_ps.resource_path == BEING_BODY_PATH)
	inst.scale = Vector3(0.92, 1.06, 0.92) if is_hd_being else Vector3(0.92, 1.24, 0.92)
	inst.position.y = 0.004
	inst.rotation.y = PI
	holder.add_child(inst)

	if not is_hd_being:
		var skels := inst.find_children("*", "Skeleton3D", true, false)
		if not skels.is_empty():
			var skel := skels[0] as Skeleton3D
			for gps in _garment_scenes:
				var g_inst := gps.instantiate()
				for gmi in g_inst.find_children("*", "MeshInstance3D", true, false):
					var src_m := gmi as MeshInstance3D
					if src_m.mesh != null:
						var dup := src_m.duplicate() as MeshInstance3D
						dup.skin = src_m.skin
						skel.add_child(dup)
						dup.skeleton = NodePath("..")
				g_inst.free()

	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var nm := String(m.name).to_lower()
		if nm.contains("teeth") or nm.contains("tongue") or nm.contains("eyebrow") or nm.contains("eyelash"):
			m.visible = false
			continue
		m.extra_cull_margin = 2.0
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if m.mesh != null:
			for s in range(m.mesh.get_surface_count()):
				if is_hd_being:
					var src := m.get_active_material(s)
					var bm := (src as StandardMaterial3D).duplicate() as StandardMaterial3D if src is StandardMaterial3D else _mat_being_bark.duplicate() as StandardMaterial3D
					# Blend its sculpted dark sinew/ribbed 2K PBR maps into wet matte PNW charred bark
					bm.albedo_color = Color(0.28, 0.27, 0.24)
					bm.roughness = 0.94
					bm.metallic = 0.0
					bm.metallic_specular = 0.12
					bm.clearcoat_enabled = false
					bm.normal_scale = 1.25
					bm.rim_enabled = true
					bm.rim = 0.07
					bm.rim_tint = 0.18
					m.set_surface_override_material(s, bm)
				else:
					m.set_surface_override_material(s, _mat_being_bark)

	var ap: AnimationPlayer = null
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		ap = aps[0] as AnimationPlayer
		if ap.has_animation("idle"):
			ap.play("idle")

	var sfx := AudioStreamPlayer3D.new()
	sfx.bus = &"Threats" if AudioServer.get_bus_index("Threats") >= 0 else &"Master"
	WorldAudioController.configure_spatial_player(sfx, 10.5, 52.0, 4200.0, -22.0, 1.2, true)
	sfx.volume_db = -10.0
	if _drone_clip != null:
		sfx.stream = _drone_clip
	sfx.pitch_scale = 0.36
	holder.add_child(sfx)

	var tier: int = _delta_store.relay_escalation_tier if _delta_store != null else 0
	var mode: String = "ring" if force_ring_mode else ("glimpse" if is_glimpse else ("pursue" if tier >= 3 else ("stalk" if tier == 2 else "observe")))
	var rec := {
		"node": holder,
		"anim": ap,
		"sfx": sfx,
		"world_pos": world_pos,
		"mode": mode,
		"gaze_sec": 0.0,
		"life": 3.2 if is_glimpse else 32.0,
		"hit_done": false,
		"tap_timer": 4.5,
	}
	active_beings.append(rec)
	if not is_glimpse and _delta_store != null:
		_delta_store.finale_state["being_sightings"] = int(_delta_store.finale_state.get("being_sightings", 0)) + 1
	return holder


func spawn_hf01_perimeter_ring(center_world: Vector3, radius_m: float = 16.5, count: int = 4) -> void:
	finale_ring_active = true
	clear_all_beings()
	for i in range(count):
		var ang: float = (TAU / float(count)) * float(i) + 0.35
		var wx: float = center_world.x + cos(ang) * radius_m
		var wz: float = center_world.z + sin(ang) * radius_m
		var wy: float = _sampler.get_height(wx, wz) if _sampler != null else center_world.y
		spawn_woodland_being(Vector3(wx, wy, wz), false, true)


func clear_all_beings() -> void:
	for b in active_beings:
		var n_raw = b.get("node", null)
		if n_raw != null and is_instance_valid(n_raw):
			(n_raw as Node3D).queue_free()
	active_beings.clear()


## Hitscan ballistic damage routing for Woodland Beings & Blight Tendrils.
func try_hit_ray(ray_origin_local: Vector3, ray_dir: Vector3, max_dist: float, dmg: float) -> Dictionary:
	var best_t: float = max_dist
	var hit_kind: String = ""
	var hit_idx: int = -1
	var hit_pos: Vector3 = Vector3.ZERO
	for i in range(active_beings.size()):
		var b: Dictionary = active_beings[i]
		var n := b.get("node") as Node3D
		if n == null or not is_instance_valid(n): continue
		var center := n.global_position + Vector3(0.0, 1.15, 0.0)
		var oc := center - ray_origin_local
		var t := oc.dot(ray_dir)
		if t < 0.0 or t > best_t: continue
		if (oc.length_squared() - t * t) <= 0.62 * 0.62:
			best_t = t; hit_kind = "being"; hit_idx = i; hit_pos = ray_origin_local + ray_dir * t
	for j in range(active_tendrils.size()):
		var tn: Dictionary = active_tendrils[j]
		var nd := tn.get("node") as Node3D
		if nd == null or not is_instance_valid(nd): continue
		var center := nd.global_position + Vector3(0.0, 0.45, 0.0)
		var oc := center - ray_origin_local
		var t := oc.dot(ray_dir)
		if t < 0.0 or t > best_t: continue
		if (oc.length_squared() - t * t) <= 0.78 * 0.78:
			best_t = t; hit_kind = "tendril"; hit_idx = j; hit_pos = ray_origin_local + ray_dir * t
	if hit_kind == "being":
		var b: Dictionary = active_beings[hit_idx]
		var hp := float(b.get("stagger_hp", 120.0)) - dmg
		b["stagger_hp"] = hp
		var nd := b["node"] as Node3D
		if _world_audio != null:
			_world_audio.play_world_sfx_3d("door_creak", hit_pos, -4.0, false)
		if hp <= 0.0:
			if nd != null and is_instance_valid(nd): nd.queue_free()
			active_beings.remove_at(hit_idx)
			threat_caption.emit("WOODLAND CONTACT", "Staggered by gunfire — vanished back into the rain fog")
			return {"hit": true, "killed": true, "dist": best_t, "pos": hit_pos, "target": "Woodland Being"}
		# Push slightly back away from bullet impact while staying grounded & clear of buildings
		var wp: Vector3 = b["world_pos"]
		var push_xz := Vector3(ray_dir.x, 0.0, ray_dir.z)
		if push_xz.length_squared() > 0.001:
			var next_wp := wp + push_xz.normalized() * 0.85
			if not _too_close_to_structure(next_wp.x, next_wp.z, 6.2):
				wp = next_wp
				if _sampler != null:
					wp.y = _sampler.get_height(wp.x, wp.z)
		b["world_pos"] = wp
		if nd != null and is_instance_valid(nd):
			nd.position = _origin.world_to_local(wp)
			# Brief dark-bark recoil tilt tracked in _step_beings (avoids dangling timer lambda if killed)
			b["hit_recoil_t"] = 0.14
			nd.rotation.x = -0.18
		return {"hit": true, "killed": false, "dist": best_t, "pos": hit_pos, "target": "Woodland Being"}
	elif hit_kind == "tendril":
		var tn: Dictionary = active_tendrils[hit_idx]
		tn["state"] = "recover"
		tn["timer"] = 0.0
		if _world_audio != null:
			_world_audio.play_world_sfx_3d("land_heavy", hit_pos, -6.5, false)
		return {"hit": true, "killed": false, "dist": best_t, "pos": hit_pos, "target": "Blight Tendril"}
	return {"hit": false}


func get_active_counts() -> Dictionary:
	return {"tendrils": active_tendrils.size(), "beings": active_beings.size()}


func _physics_process(delta: float) -> void:
	if _player == null or _sampler == null or _origin == null or _delta_store == null:
		return
	if _flare_caption_cd > 0.0:
		_flare_caption_cd = maxf(0.0, _flare_caption_cd - delta)
	if _being_attack_cooldown > 0.0:
		_being_attack_cooldown -= delta

	var p_world := _origin.local_to_world(_player.global_position)
	var sp := _sampler.sample_point(p_world.x, p_world.z)
	var bid: int = int(sp.get("biome_id", 0))
	var tier: int = _delta_store.relay_escalation_tier

	_step_tendril_spawning(delta, p_world, bid)
	_step_tendrils(delta, p_world)
	_step_being_spawning(delta, p_world, bid, tier)
	_step_beings(delta, p_world, tier)


func _step_tendril_spawning(delta: float, p_world: Vector3, bid: int) -> void:
	if not BLIGHT_BIOMES.has(bid):
		return
	if active_tendrils.size() >= 4:
		return
	_tendril_spawn_timer -= delta
	if _tendril_spawn_timer > 0.0:
		return
	_tendril_spawn_timer = randf_range(7.0, 12.0)
	var ang := randf_range(0.0, TAU)
	var d := randf_range(9.0, 18.0)
	var wx := p_world.x + cos(ang) * d
	var wz := p_world.z + sin(ang) * d
	if _too_close_to_structure(wx, wz, 10.0):
		return
	var tsp := _sampler.sample_point(wx, wz)
	if BLIGHT_BIOMES.has(int(tsp.get("biome_id", -1))):
		spawn_blight_tendril(Vector3(wx, _sampler.get_height(wx, wz), wz))


func _nearest_flare_info(local_pos: Vector3, max_range: float) -> Dictionary:
	var pw := get_parent()
	if pw == null:
		return {"found": false, "dist": INF, "pos": Vector3.ZERO}
	var flares_root := pw.get_node_or_null("ActiveRoadFlares")
	if flares_root == null:
		return {"found": false, "dist": INF, "pos": Vector3.ZERO}
	var best_d := max_range
	var best_p := Vector3.ZERO
	var found := false
	for ch in flares_root.get_children():
		if ch is Node3D and is_instance_valid(ch):
			var fp := (ch as Node3D).global_position
			var d := Vector2(local_pos.x - fp.x, local_pos.z - fp.z).length()
			if d < best_d:
				best_d = d
				best_p = fp
				found = true
	return {"found": found, "dist": best_d, "pos": best_p}


func _has_los_to_player(wp: Vector3) -> bool:
	if _player == null or _origin == null or get_world_3d() == null:
		return true
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var from_p := _origin.world_to_local(wp) + Vector3(0.0, 1.65, 0.0)
	var to_p := _player.global_position + Vector3(0.0, 1.35, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from_p, to_p, 1)
	if _player.get_rid().is_valid():
		q.exclude = [_player.get_rid()]
	return space.intersect_ray(q).is_empty()


func alert_gunshot(shot_local: Vector3, radius_m: float) -> void:
	if _origin == null:
		return
	var shot_world := _origin.local_to_world(shot_local)
	for b in active_beings:
		var mode := String(b.get("mode", "observe"))
		if mode == "ring" or mode == "glimpse":
			continue
		var wp: Vector3 = b["world_pos"]
		if Vector2(wp.x - shot_world.x, wp.z - shot_world.z).length() <= radius_m:
			if mode == "observe" or mode == "peek":
				b["mode"] = "investigate"
			b["investigate_pos"] = shot_world
			b["life"] = maxf(float(b.get("life", 20.0)), 34.0)
			if not b.has("flank_sign"):
				var nid: int = (b["node"] as Node).get_instance_id() if is_instance_valid(b.get("node")) else 0
				b["flank_sign"] = 1.0 if (nid % 2 == 0) else -1.0
			if _flare_caption_cd <= 0.0:
				_flare_caption_cd = 6.0
				threat_caption.emit("STAGE-3 CONTACT", "Something past the ridge shifted toward the noise")


func _step_tendrils(delta: float, p_world: Vector3) -> void:
	var forward_dir := -Basis(Vector3.UP, _player._yaw).z.normalized()
	var safe_warm := (_inventory != null and _inventory.warmth > 95.0)
	var keep: Array[Dictionary] = []

	for t in active_tendrils:
		var node: Node3D = t["node"]
		if node == null or not is_instance_valid(node):
			continue
		var wp: Vector3 = t["world_pos"]
		var local_p := _origin.world_to_local(wp)
		node.position = local_p
		var to_player := p_world - wp
		var dist := Vector2(to_player.x, to_player.z).length()
		if dist > 48.0:
			node.queue_free()
			continue

		var to_tendril_xz := Vector3(-to_player.x, 0.0, -to_player.z).normalized()
		var flashed := _player.flashlight_enabled and dist < 11.0 and forward_dir.dot(to_tendril_xz) > 0.84
		var flared := bool(_nearest_flare_info(local_p, 11.0)["found"])
		var state := String(t["state"])
		var tm: float = float(t["timer"]) + delta
		t["timer"] = tm
		var age: float = float(t.get("age", 0.0)) + delta
		t["age"] = age
		var aim_yaw: float = atan2(to_player.x, to_player.z) # Local +Z points toward player
		var arms: Array = t.get("arms", [])
		var glow_tgt: float = 0.03

		match state:
			"coiled":
				glow_tgt = 0.0
				if dist < 5.4 and not safe_warm and not flashed and not flared:
					t["state"] = "warning"
					t["timer"] = 0.0
					tm = 0.0
					var sfx := t["sfx"] as AudioStreamPlayer3D
					if sfx != null and sfx.stream != null:
						sfx.pitch_scale = 0.62
						sfx.play()
					threat_caption.emit("BLIGHT TENDRIL", "Dry sulfur roots hiss and uncoil along the ground")
			"warning":
				if safe_warm or flashed or flared:
					if flared and _flare_caption_cd <= 0.0:
						_flare_caption_cd = 7.0
						threat_caption.emit("BLIGHT TENDRIL", "Sulfur roots recoil from the burning magnesium flare")
					t["state"] = "recover"
					t["timer"] = 0.0
					tm = 0.0
				else:
					glow_tgt = 0.14 + sin(tm * 18.0) * 0.06
					if tm >= 1.1:
						t["state"] = "lash"
						t["timer"] = 0.0
						tm = 0.0
			"lash":
				glow_tgt = 0.28
				if dist < 2.8 and not safe_warm and tm < 0.26:
					if _inventory != null:
						_inventory.apply_hazard_damage(10.0, 18.0, 0.0, "Blight Tendril Lash")
					if _strain != null:
						_strain.add_strain(8.0)
					if _delta_store != null:
						_delta_store.finale_state["blight_hits"] = int(_delta_store.finale_state.get("blight_hits", 0)) + 1
					t["timer"] = 0.27
				if tm >= 0.56:
					t["state"] = "recover"
					t["timer"] = 0.0
					tm = 0.0
			"recover":
				glow_tgt = 0.02
				if tm >= 2.8:
					t["state"] = "coiled"
					t["timer"] = 0.0
					tm = 0.0

		# Blend continuous vertex-shader pose weights smoothly without hard joint kinks
		var cur_st := String(t["state"])
		var blend_rate: float = 16.0 if cur_st == "lash" else (6.5 if cur_st == "warning" else 3.4)
		var cw: float = lerpf(float(t.get("coil_w", 1.0)), 1.0 if cur_st == "coiled" else 0.0, minf(1.0, delta * blend_rate))
		var rw: float = lerpf(float(t.get("rear_w", 0.0)), 1.0 if cur_st == "warning" else 0.0, minf(1.0, delta * blend_rate))
		var lw: float = lerpf(float(t.get("lash_w", 0.0)), 1.0 if cur_st == "lash" else 0.0, minf(1.0, delta * blend_rate))
		var sw: float = lerpf(float(t.get("slump_w", 0.0)), 1.0 if cur_st == "recover" else 0.0, minf(1.0, delta * blend_rate))
		var gw: float = lerpf(float(t.get("glow", 0.03)), glow_tgt, minf(1.0, delta * 8.0))
		t["coil_w"] = cw
		t["rear_w"] = rw
		t["lash_w"] = lw
		t["slump_w"] = sw
		t["glow"] = gw

		for a_idx in range(arms.size()):
			var arm: Dictionary = arms[a_idx]
			var arm_mi: Node3D = arm["node"]
			var rest_y: float = float(arm["rest_yaw"])
			var fan_yaw: float = (float(a_idx) - 1.0) * 0.22
			var tgt_yaw: float = rest_y if (cur_st == "coiled" or cur_st == "recover") else (aim_yaw + fan_yaw)
			arm["cur_yaw"] = lerp_angle(float(arm["cur_yaw"]), tgt_yaw, delta * (10.5 if cur_st == "lash" else (4.6 if cur_st == "warning" else 1.8)))
			arm_mi.rotation.y = float(arm["cur_yaw"])
			var sm := arm["mat"] as ShaderMaterial
			if sm != null:
				sm.set_shader_parameter("u_time", age)
				sm.set_shader_parameter("u_coil_w", cw)
				sm.set_shader_parameter("u_rear_w", rw)
				sm.set_shader_parameter("u_lash_w", lw)
				sm.set_shader_parameter("u_slump_w", sw)
				sm.set_shader_parameter("u_whip_t", tm if cur_st == "lash" else 0.0)
				sm.set_shader_parameter("u_sulfur_glow", gw)
		var sfx_t := t.get("sfx") as AudioStreamPlayer3D
		if sfx_t != null and is_instance_valid(sfx_t) and sfx_t.playing and _world_audio != null:
			var t_occ := _world_audio.sample_occlusion_to(sfx_t.global_position)
			sfx_t.attenuation_filter_cutoff_hz = lerpf(5600.0, 1100.0, t_occ)
			sfx_t.volume_db = lerpf(-8.0, -15.5, t_occ)
		keep.append(t)
	active_tendrils = keep


func _step_being_spawning(delta: float, p_world: Vector3, bid: int, tier: int) -> void:
	if finale_ring_active or bid == BiomeRegistry.Id.GREEN_ISLAND:
		return
	if active_beings.size() >= (2 if tier >= 3 else 1):
		return
	_being_spawn_timer -= delta
	if _being_spawn_timer > 0.0:
		return
	_being_spawn_timer = lerpf(58.0, 22.0, float(tier) / 3.0)
	var dist := randf_range(34.0, 52.0) if tier <= 1 else randf_range(22.0, 34.0)
	var ang := _player.rotation.y + (randf_range(-0.95, 0.95) if tier <= 1 else randf_range(1.6, 4.6))
	var wx := p_world.x - sin(ang) * dist
	var wz := p_world.z - cos(ang) * dist
	if _too_close_to_structure(wx, wz, 18.0):
		return
	spawn_woodland_being(Vector3(wx, _sampler.get_height(wx, wz), wz), false, false)


func _step_beings(delta: float, p_world: Vector3, tier: int) -> void:
	var forward_dir := -Basis(Vector3.UP, _player._yaw).z.normalized()
	var radio_mask: float = _radio_music.current_masking_factor if _radio_music != null else 0.0
	var keep: Array[Dictionary] = []

	for b in active_beings:
		var node: Node3D = b["node"]
		if node == null or not is_instance_valid(node):
			continue
		var hr_t: float = float(b.get("hit_recoil_t", 0.0))
		if hr_t > 0.0:
			hr_t = maxf(0.0, hr_t - delta)
			b["hit_recoil_t"] = hr_t
			node.rotation.x = lerpf(0.0, -0.18, hr_t / 0.14)
		var wp: Vector3 = b["world_pos"]
		var mode := String(b["mode"])
		b["life"] = float(b["life"]) - delta
		var to_b := wp - p_world
		var dist := Vector2(to_b.x, to_b.z).length()
		var dir_to_b := Vector3(to_b.x, 0.0, to_b.z).normalized() if dist > 0.01 else Vector3.FORWARD
		var looked_at := forward_dir.dot(dir_to_b) > 0.85
		var ap: AnimationPlayer = b["anim"]

		# Face player calmly
		if dist > 0.25:
			node.rotation.y = atan2(-(p_world.x - wp.x), -(p_world.z - wp.z))

		if mode == "ring":
			# Slowly step inward during HF-01 climax without attacking
			if dist > 10.5:
				wp -= dir_to_b * (0.45 * delta)
				wp.y = _sampler.get_height(wp.x, wp.z)
				if ap != null and ap.has_animation("walk") and ap.current_animation != "walk":
					ap.play("walk")
			elif ap != null and ap.has_animation("idle") and ap.current_animation != "idle":
				ap.play("idle")
			b["world_pos"] = wp
			node.position = _origin.world_to_local(wp)
			keep.append(b)
			continue

		if float(b["life"]) <= 0.0 or dist > 85.0:
			node.queue_free()
			continue

		if mode == "glimpse":
			if looked_at:
				b["gaze_sec"] = float(b["gaze_sec"]) + delta
			if float(b["gaze_sec"]) > 0.45:
				node.queue_free()
				continue
			node.position = _origin.world_to_local(wp)
			keep.append(b)
			continue

		# Ambient triple guy-wire tap warning
		b["tap_timer"] = float(b["tap_timer"]) - delta
		if float(b["tap_timer"]) <= 0.0:
			b["tap_timer"] = randf_range(9.0, 15.0)
			if _world_audio != null:
				_world_audio.play_world_sfx_3d("metal_tap", node.position, -9.0)

		var has_los: bool = (dist < 56.0) and _has_los_to_player(wp)
		var strain_val: float = _strain.strain if _strain != null else 0.0
		if not b.has("flank_sign"):
			b["flank_sign"] = 1.0 if (node.get_instance_id() % 2 == 0) else -1.0
		var flank_s: float = float(b["flank_sign"])
		if mode == "observe":
			var beam_alive: bool = _player.flashlight_enabled and (_inventory == null or _inventory.flashlight_battery > 0.5)
			if looked_at and has_los and beam_alive and dist < 44.0:
				b["gaze_sec"] = float(b["gaze_sec"]) + delta
				var banish_t: float = 1.45 if (tier >= 2 or strain_val > 55.0) else 0.85
				if float(b["gaze_sec"]) > banish_t:
					if tier >= 2 or strain_val > 55.0:
						b["mode"] = "flank"
						b["flank_sign"] = -flank_s
						b["peek_timer"] = 1.8
						b["life"] = maxf(float(b["life"]), 30.0)
					else:
						node.queue_free()
						continue
			elif not looked_at and (tier >= 1 or strain_val > 42.0) and dist < 38.0:
				b["mode"] = "flank"
				b["life"] = maxf(float(b["life"]), 28.0)
			elif not has_los and dist < 34.0 and dist > 14.0:
				b["mode"] = "peek"
				b["peek_timer"] = randf_range(1.6, 3.0)
			if dist < 12.0:
				node.queue_free()
				continue
		elif mode == "investigate":
			var tgt_w: Vector3 = b.get("investigate_pos", p_world)
			var to_inv := Vector3(tgt_w.x - wp.x, 0.0, tgt_w.z - wp.z)
			var d_inv := to_inv.length()
			if has_los and dist < 24.0:
				b["mode"] = "flank" if not looked_at else "peek"
				b["peek_timer"] = randf_range(1.2, 2.2)
			elif d_inv > 2.2:
				var next_inv := wp + to_inv.normalized() * (2.05 * delta)
				if not _too_close_to_structure(next_inv.x, next_inv.z, 6.2):
					wp = next_inv
					wp.y = _sampler.get_height(wp.x, wp.z)
				if ap != null and ap.has_animation("walk") and ap.current_animation != "walk":
					ap.play("walk")
			else:
				b["peek_timer"] = float(b.get("peek_timer", 2.0)) - delta
				if float(b["peek_timer"]) <= 0.0:
					b["mode"] = "flank" if dist < 44.0 else "observe"
					b["peek_timer"] = 2.0
		elif mode == "peek":
			b["peek_timer"] = float(b.get("peek_timer", 2.0)) - delta
			if ap != null and ap.has_animation("idle") and ap.current_animation != "idle":
				ap.play("idle")
			if float(b["peek_timer"]) <= 0.0:
				b["mode"] = "flank" if not looked_at or not has_los else "stalk"
				b["flank_sign"] = -flank_s
			var peek_fl := _nearest_flare_info(_origin.world_to_local(wp), 11.5)
			if bool(peek_fl["found"]):
				b["mode"] = "stalk"
		elif mode == "flank":
			var f_chk: Dictionary = _nearest_flare_info(_origin.world_to_local(wp), 11.5)
			if bool(f_chk["found"]):
				var f_w := _origin.local_to_world(f_chk["pos"] as Vector3)
				var tang := Vector3(wp.z - f_w.z, 0.0, -(wp.x - f_w.x)).normalized() * flank_s
				var away := Vector3(wp.x - f_w.x, 0.0, wp.z - f_w.z).normalized()
				var step_f := wp + (tang * 0.72 + away * 0.58).normalized() * (2.2 * delta)
				if not _too_close_to_structure(step_f.x, step_f.z, 6.2):
					wp = step_f; wp.y = _sampler.get_height(wp.x, wp.z)
			else:
				var tangent := Vector3(-dir_to_b.z, 0.0, dir_to_b.x) * flank_s
				var radial := -dir_to_b * (0.42 if dist > 16.0 else 0.12)
				var move_d := (tangent * 0.85 + radial).normalized()
				var fl_spd := (2.45 if tier >= 3 else 1.95) * (1.15 if radio_mask > 0.25 else 1.0)
				var next_fl := wp + move_d * (fl_spd * delta)
				if not _too_close_to_structure(next_fl.x, next_fl.z, 6.2):
					wp = next_fl; wp.y = _sampler.get_height(wp.x, wp.z)
				if ap != null and ap.has_animation("walk") and ap.current_animation != "walk":
					ap.play("walk")
				# Transition to decisive stalk once slipped outside forward sight cone
				if forward_dir.dot(dir_to_b) < 0.25 or dist < 13.0:
					b["mode"] = "stalk"
				elif looked_at and has_los and dist > 15.0:
					b["mode"] = "peek"
					b["peek_timer"] = randf_range(1.1, 2.2)
		elif mode == "stalk" or mode == "pursue":
			var flare_hit: Dictionary = _nearest_flare_info(_origin.world_to_local(wp), 11.5)
			if bool(flare_hit["found"]):
				var f_world := _origin.local_to_world(flare_hit["pos"] as Vector3)
				var away_f := Vector3(wp.x - f_world.x, 0.0, wp.z - f_world.z)
				if away_f.length_squared() < 0.01:
					away_f = dir_to_b
				away_f = away_f.normalized()
				var orbit_f := Vector3(-away_f.z, 0.0, away_f.x) * flank_s
				var back_wp := wp + (away_f * 0.72 + orbit_f * 0.58).normalized() * (2.25 * delta)
				if not _too_close_to_structure(back_wp.x, back_wp.z, 6.2):
					wp = back_wp
					wp.y = _sampler.get_height(wp.x, wp.z)
				if _flare_caption_cd <= 0.0:
					_flare_caption_cd = 7.5
					threat_caption.emit("STAGE-3 CONTACT", "The pale figure circles outside the flare glare")
				b["world_pos"] = wp
				node.position = _origin.world_to_local(wp)
				keep.append(b)
				continue
			var should_advance: bool = (mode == "pursue") or (not looked_at) or (not has_los) or (radio_mask > 0.25) or (strain_val > 72.0)
			var spd: float = (2.65 if tier >= 3 else 1.85) * (1.2 if radio_mask > 0.28 else 1.0)
			if should_advance and dist > 1.8:
				var adv_dir := -dir_to_b
				if not has_los:
					adv_dir = (-dir_to_b * 0.65 + Vector3(-dir_to_b.z, 0.0, dir_to_b.x) * flank_s * 0.55).normalized()
				var next_wp := wp + adv_dir * (spd * delta)
				if not _too_close_to_structure(next_wp.x, next_wp.z, 6.2):
					wp = next_wp
					wp.y = _sampler.get_height(wp.x, wp.z)
				if ap != null and ap.has_animation("walk") and ap.current_animation != "walk":
					ap.play("walk")
				var sfx_raw = b.get("sfx", null)
				if sfx_raw != null and is_instance_valid(sfx_raw):
					var sfx := sfx_raw as AudioStreamPlayer3D
					if sfx.stream != null and not sfx.playing and dist < 24.0:
						sfx.play()
			elif ap != null and ap.has_animation("idle") and ap.current_animation != "idle":
				ap.play("idle")
			if _world_audio != null:
				var bsfx_raw = b.get("sfx", null)
				if bsfx_raw != null and is_instance_valid(bsfx_raw):
					var bsfx := bsfx_raw as AudioStreamPlayer3D
					if bsfx.playing:
						var b_occ := _world_audio.sample_occlusion_to(bsfx.global_position)
						bsfx.attenuation_filter_cutoff_hz = lerpf(4200.0, 920.0, b_occ)
						bsfx.volume_db = lerpf(-10.0, -18.0, b_occ)
			if dist < 2.2 and _being_attack_cooldown <= 0.0 and not bool(b["hit_done"]):
				_being_attack_cooldown = 8.0
				b["hit_done"] = (mode == "stalk")
				if _inventory != null:
					_inventory.apply_hazard_damage(16.0, 22.0, 1.5, "Unknown Contact")
				if _strain != null:
					_strain.add_strain(18.0)
				if _delta_store != null:
					_delta_store.finale_state["being_hits"] = int(_delta_store.finale_state.get("being_hits", 0)) + 1
				threat_caption.emit("WOODLAND CONTACT", "Breathless cold pressure behind your shoulder — break line of sight")
				if mode == "stalk":
					node.queue_free()
					continue

		if _strain != null and dist < 28.0:
			_strain.add_strain(delta * (0.45 + float(tier) * 0.28))

		# Subtle eerie stalking gait / breathing / peek lean for static HD entity mesh
		if ap == null:
			var g_t: float = Time.get_ticks_msec() * 0.001 + float(node.get_instance_id() % 17)
			var is_moving: bool = (mode == "stalk" or mode == "pursue" or mode == "flank" or mode == "investigate" or (mode == "ring" and dist > 10.5))
			var mesh_inst := node.get_child(0) as Node3D if node.get_child_count() > 0 else null
			if mesh_inst != null:
				if mode == "peek":
					mesh_inst.position.y = 0.004 + sin(g_t * 1.4) * 0.015
					mesh_inst.rotation.z = lerpf(mesh_inst.rotation.z, flank_s * 0.16 + sin(g_t * 0.9) * 0.02, minf(1.0, delta * 3.5))
					mesh_inst.rotation.x = 0.04
				elif is_moving:
					mesh_inst.position.y = 0.004 + absf(sin(g_t * 3.1)) * 0.045
					mesh_inst.rotation.z = sin(g_t * 1.55) * 0.038
					mesh_inst.rotation.x = -0.055 + sin(g_t * 3.1) * 0.015
				else:
					mesh_inst.position.y = 0.004 + sin(g_t * 1.1) * 0.012
					mesh_inst.rotation.z = sin(g_t * 0.65) * 0.020
					mesh_inst.rotation.x = sin(g_t * 0.85) * 0.015

		b["world_pos"] = wp
		node.position = _origin.world_to_local(wp)
		keep.append(b)
	active_beings = keep
