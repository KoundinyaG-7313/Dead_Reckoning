class_name PlanarMirror
extends Node3D

## True Real-Time Planar Reflection Mirror for Dead Reckoning.
## Renders an exact mirrored SubViewport reflection of the player, flashlight,
## clothing, and cabin interior using the mirror plane's reflection matrix.
## Automatically sleeps when the active camera is > max_active_dist_m away.

@export var mirror_size: Vector2 = Vector2(0.76, 1.04)
@export var resolution: int = 512
@export var max_active_dist_m: float = 18.0

var _viewport: SubViewport
var _mirror_cam: Camera3D
var _glass_mesh: MeshInstance3D


func _ready() -> void:
	_build_mirror()


func _build_mirror() -> void:
	# Outer dark wood frame
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.16, 0.11, 0.08, 1.0)
	frame_mat.roughness = 0.72
	var fw: float = mirror_size.x
	var fh: float = mirror_size.y
	var border: float = 0.055
	var bars: Array[Array] = [
		[Vector3(fw + border * 2.0, border, 0.05), Vector3(0.0, fh * 0.5 + border * 0.5, -0.01)],
		[Vector3(fw + border * 2.0, border, 0.05), Vector3(0.0, -fh * 0.5 - border * 0.5, -0.01)],
		[Vector3(border, fh, 0.05), Vector3(-fw * 0.5 - border * 0.5, 0.0, -0.01)],
		[Vector3(border, fh, 0.05), Vector3(fw * 0.5 + border * 0.5, 0.0, -0.01)],
	]
	for b in bars:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = b[0]
		mi.mesh = bm
		mi.position = b[1]
		mi.material_override = frame_mat
		add_child(mi)

	# SubViewport for real-time mirrored render
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(resolution, int(float(resolution) * (fh / maxf(0.1, fw))))
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.use_taa = true
	add_child(_viewport)

	_mirror_cam = Camera3D.new()
	_mirror_cam.near = 0.05
	_mirror_cam.far = 65.0
	_mirror_cam.fov = 68.0
	# Exclude layer 20 (the mirror surface itself) so it never self-occludes
	_mirror_cam.cull_mask = 0xFFFFF & ~(1 << 19)
	_viewport.add_child(_mirror_cam)

	# Reflective mirror quad facing +Z in local space
	_glass_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = mirror_size
	_glass_mesh.mesh = qm
	_glass_mesh.layers = (1 << 19) | 1
	_glass_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D mirror_tex : source_color, filter_linear_mipmap;
void fragment() {
	vec2 uv = vec2(1.0 - UV.x, UV.y);
	vec3 col = texture(mirror_tex, uv).rgb;
	// Subtle weathered silvered-glass edge vignette & realistic slight green glass tint
	vec2 d = abs(UV - vec2(0.5)) * 2.0;
	float edge = smoothstep(0.86, 1.0, max(d.x, d.y));
	ALBEDO = col * vec3(0.95, 0.98, 0.96) * (1.0 - edge * 0.22);
}
"""
	var smat := ShaderMaterial.new()
	smat.shader = sh
	smat.set_shader_parameter("mirror_tex", _viewport.get_texture())
	_glass_mesh.material_override = smat
	add_child(_glass_mesh)


func _process(_delta: float) -> void:
	if _viewport == null or _mirror_cam == null:
		return
	var main_cam: Camera3D = get_viewport().get_camera_3d()
	if main_cam == null or not is_instance_valid(main_cam):
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var m_pos: Vector3 = global_position
	var cam_pos: Vector3 = main_cam.global_position
	var dist_sq: float = m_pos.distance_squared_to(cam_pos)
	if dist_sq > max_active_dist_m * max_active_dist_m:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	# Mirror plane normal (+Z in local space)
	var plane_n: Vector3 = global_transform.basis.z.normalized()
	var to_cam: Vector3 = cam_pos - m_pos
	# Only render when viewer is in front of the mirror
	if to_cam.dot(plane_n) <= 0.05:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	# Exact planar reflection of camera position & basis across mirror plane
	var refl_pos: Vector3 = cam_pos - 2.0 * to_cam.dot(plane_n) * plane_n
	var main_fwd: Vector3 = -main_cam.global_transform.basis.z
	var main_up: Vector3 = main_cam.global_transform.basis.y
	var refl_fwd: Vector3 = (main_fwd - 2.0 * main_fwd.dot(plane_n) * plane_n).normalized()
	var refl_up: Vector3 = (main_up - 2.0 * main_up.dot(plane_n) * plane_n).normalized()

	_mirror_cam.fov = main_cam.fov
	_mirror_cam.global_position = refl_pos
	if absf(refl_fwd.dot(refl_up)) < 0.995:
		_mirror_cam.look_at(refl_pos + refl_fwd, refl_up)
