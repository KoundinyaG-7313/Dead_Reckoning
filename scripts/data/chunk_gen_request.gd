class_name ChunkGenRequest
extends RefCounted

# Immutable request payload passed from ChunkStreamer (main thread) to WorkerThreadPool.
# Ownership: created on main thread; read-only fields during worker execution.

enum State {
	QUEUED = 0,
	IN_FLIGHT = 1,
	COMPLETED = 2,
	CANCELLED = 3,
	FAILED = 4,
}

var request_id: int = 0
var coord: Vector2i = Vector2i.ZERO
var lod: int = 0
var build_collision: bool = false
var origin_epoch: int = 0
var priority_dist_sq: float = 0.0
var task_id: int = -1
var state: int = State.QUEUED
var error_message: String = ""


func _init(
	p_request_id: int,
	p_coord: Vector2i,
	p_lod: int,
	p_build_collision: bool,
	p_origin_epoch: int = 0
) -> void:
	request_id = p_request_id
	coord = p_coord
	lod = clampi(p_lod, 0, ChunkMesher.LOD_GRIDS.size() - 1)
	build_collision = p_build_collision
	origin_epoch = p_origin_epoch
	state = State.QUEUED


func is_valid() -> bool:
	return (
		request_id > 0
		and coord.x >= ChunkStreamer.MIN_CHUNK
		and coord.x <= ChunkStreamer.MAX_CHUNK
		and coord.y >= ChunkStreamer.MIN_CHUNK
		and coord.y <= ChunkStreamer.MAX_CHUNK
		and lod >= 0
		and lod < ChunkMesher.LOD_GRIDS.size()
	)


func cancel() -> void:
	if state == State.QUEUED or state == State.IN_FLIGHT:
		state = State.CANCELLED
