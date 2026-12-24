class_name LandmarkInstance
extends RefCounted

# Runtime handle for an instantiated landmark tracked by ChunkStreamer / LandmarkRegistry.
# Ownership: created on main thread when a landmark streams in; released on chunk unload.

var id: int = -1
var coord: Vector2i = Vector2i.ZERO
var anchor_world: Vector3 = Vector3.ZERO
var node: Node3D = null
var beacons: Array = []
var swaying: Array = []
var flickers: Array = []


static func from_dict(coord_val: Vector2i, d: Dictionary) -> LandmarkInstance:
	var inst := LandmarkInstance.new()
	inst.id = int(d.get("id", -1))
	inst.coord = coord_val
	inst.anchor_world = d.get("anchor_world", Vector3.ZERO) as Vector3
	inst.node = d.get("node", null) as Node3D
	inst.beacons = (d.get("beacons", []) as Array).duplicate()
	inst.swaying = (d.get("swaying", []) as Array).duplicate()
	inst.flickers = (d.get("flickers", []) as Array).duplicate()
	return inst


func to_dict() -> Dictionary:
	return {
		"id": id,
		"coord": coord,
		"anchor_world": anchor_world,
		"node": node,
		"beacons": beacons,
		"swaying": swaying,
		"flickers": flickers,
	}


func is_valid() -> bool:
	return id >= 0 and node != null and is_instance_valid(node)
