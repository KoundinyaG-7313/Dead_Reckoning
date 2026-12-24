class_name UIThumbnailStudio
extends Node

# Off-screen isolated 3D studio viewport rendering item and garment thumbnails asynchronously.

signal thumbnail_ready(item_id: String, texture: Texture2D)

var queue_state := UIThumbnailQueue.new()
var _vp: SubViewport
var _cam: Camera3D
var _stage: Node3D


func initialize(inventory: SurvivalInventory = null) -> void:
	if _vp != null:
		return
	_vp = SubViewport.new()
	_vp.size = Vector2i(160, 160)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.80, 0.86)
	env.ambient_light_energy = 1.90
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)

	var key_lt := DirectionalLight3D.new()
	key_lt.rotation_degrees = Vector3(-42, 34, 0)
	key_lt.light_energy = 2.15
	_vp.add_child(key_lt)

	var fill_lt := DirectionalLight3D.new()
	fill_lt.rotation_degrees = Vector3(-12, 165, 0)
	fill_lt.light_energy = 1.35
	_vp.add_child(fill_lt)

	var rim_lt := DirectionalLight3D.new()
	rim_lt.rotation_degrees = Vector3(22, -145, 0)
	rim_lt.light_color = Color(0.78, 0.88, 1.0)
	rim_lt.light_energy = 1.25
	_vp.add_child(rim_lt)

	_cam = Camera3D.new()
	_cam.fov = 34.0
	_cam.transform = Transform3D(Basis.looking_at(Vector3(0.0, -0.20, -2.30), Vector3.UP), Vector3(0.0, 0.20, 2.30))
	_vp.add_child(_cam)

	_stage = Node3D.new()
	_vp.add_child(_stage)

	for iid in [
		"flashlight", "ration", "water", "canteen", "medkit", "flare", "battery", "compass",
		"radio", "knife", "tools", "mechanic_tools", "diesel", "repair_kit", "rucksack", "duffel",
		"canned_stew", "trail_mix", "alpine_meal", "purification_tabs", "water_filter",
		"camp_stove", "stove_fuel", "bivvy_sack", "sleeping_bag",
		"bandage", "splint", "antibiotics", "electrolytes", "hand_warmer",
	]:
		request_thumbnail(iid)
	if inventory != null:
		for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
			var gid: String = String(inventory.equipped_gear.get(slot_name, ""))
			if gid != "":
				request_thumbnail(gid)


func request_thumbnail(iid: String) -> void:
	queue_state.enqueue(iid)


func get_item_icon(iid: String) -> Texture2D:
	return queue_state.get_icon(iid)


func step_queue() -> void:
	if DisplayServer.get_name().contains("headless"):
		queue_state.clear_pending()
		return
	if not queue_state.inflight.is_empty():
		queue_state.wait_frames -= 1
		if queue_state.wait_frames <= 0:
			var iid: String = String(queue_state.inflight["id"])
			var tex_img: Image = _vp.get_texture().get_image()
			if tex_img != null and not tex_img.is_empty() and _image_has_visible_pixels(tex_img):
				var tex := ImageTexture.create_from_image(tex_img)
				queue_state.cache[iid] = tex
				thumbnail_ready.emit(iid, tex)
			queue_state.inflight.clear()
		return

	if queue_state.queue.is_empty() or _stage == null:
		return

	var next_item: Dictionary = queue_state.queue.pop_front()
	var item_id: String = String(next_item["id"])
	for c in _stage.get_children():
		c.queue_free()

	var studio_spec: Dictionary = ItemRegistry.get_studio_spec(item_id)
	var model_root := _instantiate_studio_item(studio_spec)
	if model_root == null:
		return
	var pivot := Node3D.new()
	_stage.add_child(pivot)
	pivot.add_child(model_root)
	_center_and_frame_studio_node(pivot, model_root, studio_spec)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_state.inflight = next_item
	queue_state.wait_frames = 2


func _image_has_visible_pixels(tex_img: Image) -> bool:
	for sy in range(0, tex_img.get_height(), 8):
		for sx in range(0, tex_img.get_width(), 8):
			if tex_img.get_pixel(sx, sy).a > 0.05:
				return true
	return false


func _instantiate_studio_item(studio_spec: Dictionary) -> Node3D:
	var path: String = String(studio_spec.get("model", ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	if ps == null:
		return null
	var root_n: Node3D = ps.instantiate() as Node3D
	if root_n == null:
		return null
	var tint: Color = studio_spec.get("tint", Color.WHITE) as Color
	var rough: float = float(studio_spec.get("roughness", -1.0))
	if tint != Color.WHITE or rough >= 0.0:
		_apply_studio_material_tuning(root_n, tint, rough)
	return root_n


func _apply_studio_material_tuning(n: Node, tint: Color, rough: float) -> void:
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var src: Material = mi.get_active_material(s)
					var mat: StandardMaterial3D = (src as StandardMaterial3D).duplicate() as StandardMaterial3D if src is StandardMaterial3D else StandardMaterial3D.new()
					if tint != Color.WHITE:
						mat.albedo_color = tint
					if rough >= 0.0:
						mat.roughness = rough
					mi.set_surface_override_material(s, mat)
		for ch in cur.get_children():
			stack.append(ch)


func _center_and_frame_studio_node(pivot: Node3D, n: Node3D, studio_spec: Dictionary) -> void:
	var aabb := AABB()
	var has_aabb: bool = false
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var ma := (cur as MeshInstance3D).mesh.get_aabb()
			var xf: Transform3D = Transform3D.IDENTITY
			var p: Node = cur
			while p != null and p != n:
				if p is Node3D:
					xf = (p as Node3D).transform * xf
				p = p.get_parent()
			for corner_i in 8:
				var wp: Vector3 = xf * ma.get_endpoint(corner_i)
				if not has_aabb:
					aabb = AABB(wp, Vector3.ZERO)
					has_aabb = true
				else:
					aabb = aabb.expand(wp)
		for ch in cur.get_children():
			stack.append(ch)
	if not has_aabb:
		return
	var max_dim: float = maxf(0.01, maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z)))
	var is_wide: bool = bool(studio_spec.get("wide", false))
	var target_span: float = 1.24 if is_wide else 1.04
	var sc: float = target_span / max_dim
	n.scale = Vector3.ONE * sc
	n.position = -aabb.get_center() * sc
	pivot.rotation_degrees = studio_spec.get("rot", Vector3(18.0, -34.0, 10.0)) as Vector3
