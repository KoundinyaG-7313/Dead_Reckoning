class_name ClothingCacheBuilder
extends RefCounted

# Spawns interactable garment and repair-kit crates with formatted tier labels.


static func spawn_clothing_cache(parent: Node3D, pos: Vector3, pickup_id: String, gear_id: String, _assets: CascadeAssetBank, rot_y: float = 0.35) -> void:
	var prop_path: String = AssetPlacement.PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf"
	var p_scale: Vector3 = Vector3(0.58, 0.42, 0.48)
	if gear_id == "repair_kit":
		prop_path = AssetPlacement.PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf"
		p_scale = Vector3(0.75, 0.75, 0.75)
	AssetPlacement.place_gltf(prop_path, parent, "Gear_" + pickup_id, pos, Vector3(0.0, rot_y, 0.0), p_scale, 0)
	var label_name: String = ItemRegistry.get_display_name(gear_id)
	var prompt_txt: String = "Take %s" % label_name
	if ItemRegistry.is_clothing(gear_id):
		var gs: Dictionary = ItemRegistry.get_gear_spec(gear_id)
		prompt_txt = "Take %s [%s]" % [label_name, String(gs.get("tier", "GEAR"))]
	LandmarkCollision.tag_interactable(parent, pos + Vector3(0.0, 0.24, 0.0), Vector3(0.75, 0.55, 0.75), "pickup", prompt_txt, {"pickup_id": pickup_id, "loot_kind": gear_id, "linked_visual": "Gear_" + pickup_id})
