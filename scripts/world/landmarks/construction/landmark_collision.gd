class_name LandmarkCollision
extends RefCounted

# Static collision box helpers and interactable volume tagging for landmark assemblies.


static func add_box_col(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	LandmarkPrimitives.add_box_col(parent, pos, size, mat)


static func attach_box_col(parent: Node3D, pos: Vector3, size: Vector3, rot: Vector3) -> void:
	LandmarkPrimitives.attach_box_col(parent, pos, size, rot)


static func tag_interactable(parent: Node3D, pos: Vector3, size: Vector3, itype: String, ilabel: String, extra: Dictionary = {}) -> StaticBody3D:
	return LandmarkPrimitives.tag_interactable(parent, pos, size, itype, ilabel, extra)
