class_name LandmarkDefinition
extends RefCounted

# Typed contract for procedural site entries emitted by WorldBlueprint.
# Ownership: created during world blueprint generation; immutable at runtime.

var id: int = -1
var kind: int = 0
var name: String = ""
var subtype: String = ""
var world_pos: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var radius: float = 16.0
var forced_biome: int = -1
var is_mountain_exit: bool = false
var raw_extra: Dictionary = {}


static func from_dict(d: Dictionary) -> LandmarkDefinition:
	var def := LandmarkDefinition.new()
	def.id = int(d.get("id", -1))
	def.kind = int(d.get("kind", 0))
	def.name = String(d.get("name", ""))
	def.subtype = String(d.get("subtype", ""))
	def.world_pos = d.get("pos", Vector3.ZERO) as Vector3
	def.yaw = float(d.get("yaw", 0.0))
	def.radius = maxf(0.0, float(d.get("radius", 16.0)))
	def.forced_biome = int(d.get("forced_biome", -1))
	def.is_mountain_exit = bool(d.get("is_mountain_exit", false))
	def.raw_extra = d.duplicate()
	return def


func to_dict() -> Dictionary:
	var out := raw_extra.duplicate()
	out["id"] = id
	out["kind"] = kind
	out["name"] = name
	out["subtype"] = subtype
	out["pos"] = world_pos
	out["yaw"] = yaw
	out["radius"] = radius
	out["forced_biome"] = forced_biome
	out["is_mountain_exit"] = is_mountain_exit
	return out


func is_valid() -> bool:
	return id >= 0 and name != "" and is_finite(world_pos.x) and is_finite(world_pos.y) and is_finite(world_pos.z)
