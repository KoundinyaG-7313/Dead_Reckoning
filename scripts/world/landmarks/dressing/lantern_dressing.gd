class_name LanternDressing
extends RefCounted

# Storm lantern swaying rigs, glass emissive tinting, and oil lamp flame/glass overrides.


static func attach_swaying_lantern(parent: Node3D, hook_pos: Vector3, _assets: CascadeAssetBank, swaying: Array, flickers: Array, col: Color, energy: float) -> void:
	var hook := Node3D.new()
	hook.position = hook_pos
	parent.add_child(hook)
	var ps: PackedScene = AssetPlacement.load_scene(AssetPlacement.PROPS_BASE + "Lantern_01/Lantern_01.gltf")
	if ps != null:
		var ln: Node3D = ps.instantiate() as Node3D
		ln.scale = Vector3.ONE * 1.2
		ln.position = Vector3(0.0, -0.35, 0.0)
		var mat_g: StandardMaterial3D = ForestMaterials.build_emissive_material(col, 4.0)
		glow_lantern_glass(ln, mat_g)
		hook.add_child(ln)
	var lt := OmniLight3D.new()
	lt.position = Vector3(0.0, -0.25, 0.0)
	lt.light_color = col
	lt.light_energy = energy
	lt.light_volumetric_fog_energy = 2.6
	lt.omni_range = 14.0
	lt.shadow_enabled = false
	hook.add_child(lt)
	swaying.append({"node": hook, "speed": 1.25, "amp": 0.05, "phase": hook_pos.x})
	flickers.append({"light": lt, "base": energy, "speed": 5.2, "phase": hook_pos.z})


static func glow_lantern_glass(n: Node, mat: Material) -> void:
	for c in n.get_children():
		glow_lantern_glass(c, mat)
		if c is MeshInstance3D and str(c.name).contains("glass"):
			(c as MeshInstance3D).material_override = mat


static func glow_oil_lamp(n: Node, flame_mat: Material) -> void:
	var clear_glass := StandardMaterial3D.new()
	clear_glass.albedo_color = Color(0.86, 0.90, 0.94, 0.24)
	clear_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear_glass.roughness = 0.08
	clear_glass.metallic_specular = 0.92
	for c in n.get_children():
		glow_oil_lamp(c, flame_mat)
		if c is MeshInstance3D:
			if str(c.name).contains("flame"):
				(c as MeshInstance3D).material_override = flame_mat
			elif str(c.name).contains("glass"):
				(c as MeshInstance3D).material_override = clear_glass
