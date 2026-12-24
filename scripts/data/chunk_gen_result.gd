class_name ChunkGenResult
extends RefCounted

# Worker-to-main-thread data contract for a finished terrain chunk build.
# Contains only CPU-side arrays and plain metadata; no SceneTree nodes are built off-thread.

var request_id: int = 0
var coord: Vector2i = Vector2i.ZERO
var lod: int = 0
var has_collision: bool = false
var mesh_arrays: Array = []
var water_arrays: Array = []
var collision_faces: PackedVector3Array = PackedVector3Array()
var foliage_batches: Dictionary = {}
var dominant_biome: int = 0
var min_y: float = 0.0
var max_y: float = 0.0
var has_road: bool = false
var has_river: bool = false
var gen_ms: int = 0
var valid: bool = false
var error_message: String = ""


static func from_dict(request_id_val: int, coord_val: Vector2i, lod_val: int, d: Dictionary) -> ChunkGenResult:
	var r := ChunkGenResult.new()
	r.request_id = request_id_val
	r.coord = coord_val
	r.lod = lod_val
	r.has_collision = bool(d.get("has_collision", false))
	r.mesh_arrays = d.get("mesh_arrays", []) as Array
	r.water_arrays = d.get("water_arrays", []) as Array
	var cf = d.get("col_faces", d.get("collision_faces", PackedVector3Array()))
	if cf is PackedVector3Array:
		r.collision_faces = cf
	r.foliage_batches = d.get("foliage_batches", {}) as Dictionary
	r.dominant_biome = int(d.get("dominant_biome", 0))
	r.min_y = float(d.get("min_y", 0.0))
	r.max_y = float(d.get("max_y", 0.0))
	r.has_road = bool(d.get("has_road", false))
	r.has_river = bool(d.get("has_river", false))
	r.gen_ms = int(d.get("gen_ms", 0))
	r.valid = r.validate_arrays()
	return r


func validate_arrays() -> bool:
	if mesh_arrays.size() <= Mesh.ARRAY_INDEX:
		error_message = "mesh_arrays missing required slots"
		return false
	var verts = mesh_arrays[Mesh.ARRAY_VERTEX]
	var norms = mesh_arrays[Mesh.ARRAY_NORMAL]
	var idx = mesh_arrays[Mesh.ARRAY_INDEX]
	if not (verts is PackedVector3Array) or not (norms is PackedVector3Array) or not (idx is PackedInt32Array):
		error_message = "mesh_arrays contains unexpected array types"
		return false
	var va := verts as PackedVector3Array
	var na := norms as PackedVector3Array
	var ia := idx as PackedInt32Array
	if va.is_empty() or va.size() != na.size() or ia.is_empty() or (ia.size() % 3) != 0:
		error_message = "mesh_arrays size mismatch or incomplete triangles"
		return false
	var max_idx: int = va.size() - 1
	for k in range(ia.size()):
		if ia[k] < 0 or ia[k] > max_idx:
			error_message = "triangle index out of bounds"
			return false
	return true
