# ADR-002: Asynchronous Chunk Streaming Lifecycle

- Status: Accepted
- Primary Files: `scripts/world/chunk_streamer.gd`, `scripts/data/chunk_gen_request.gd`, `scripts/data/chunk_gen_result.gd`

## 1. Context and Problem
A 64 km x 64 km world contains `500 x 500 = 250,000` chunks (`128 m` each). Generating terrain meshes, collision triangles, river surfaces, and foliage scatter synchronously on the main thread stalls frame times (~260 ms per LOD 0 chunk on headless CPU). At the same time, rapid player movement or world resets can cause completed worker tasks to become obsolete before they are committed.

## 2. Requirements
- Generate chunk geometry and scatter data off the main thread without touching the SceneTree.
- Bound concurrent worker tasks and per-frame main-thread commits.
- Prevent duplicate in-flight requests for the same chunk and LOD.
- Invalidate and discard obsolete results across rapid movement or `clear_all_chunks()`.
- Prioritize nearby collision chunks over distant visual refinement.

## 3. Alternatives Considered
- **Synchronous main-thread streaming:** Simpler lifecycle, but unacceptable hitches during movement.
- **Unbounded fire-and-forget worker pool:** Risk of starving frame budget during commit spikes and committing stale chunks after resets or teleports.
- **Epoch-stamped request state machine with bounded pool and commit budget:** Explicit tracking of every job from enqueue to commit or cancellation.

## 4. Selected Implementation
`ChunkStreamer` assigns each `ChunkGenRequest` a monotonic `request_id`, an `origin_epoch` matching `_stream_epoch`, and an explicit state (`QUEUED`, `IN_FLIGHT`, `COMPLETED`, `CANCELLED`, `FAILED`). Worker jobs execute `ChunkMesher.build_chunk_data()` and validate output via `ChunkGenResult.from_dict()`. `max_in_flight_tasks` (default `8`) caps active workers; `max_commits_per_frame` (default `2`) caps main-thread SceneTree commits; proximity priority adds tier offsets (`0` for missing collision, `+200` for missing visual, `+500` for LOD upgrade). `clear_all_chunks()` increments `_stream_epoch`, cancels active requests, waits for active worker handles, and resets `task_id = -1`.

## 5. Technical Justification
Epoch checks across `step_streaming()`, `wait_for_all_pending_and_commit()`, and `_commit_chunk_job()` guarantee that no stale completion can overwrite newer world state or resurrect unloaded chunks. Atomic swapping removes an old LOD chunk node only after the replacement node is added to the tree, avoiding holes during upgrades.

## 6. Trade-offs
- Wait-free cancellation cannot preempt a `ChunkMesher` call already mid-execution on a worker; obsolete jobs finish computing before being discarded at harvest time.
- Landmark instantiation (`CascadeLandmarks.build_landmark()`) still runs on the main thread under `max_landmark_budget_per_frame` (default `2`).

## 7. Known Limitations
- Because `preload_initial_chunks()` commits all `121` radius-5 chunks in one blocking phase, initial load takes several seconds (baseline ~5.16 s wall time headless).
- No disk cache of generated chunks exists; revisiting unloaded chunks regenerates them deterministically from `WorldBlueprint`.

## 8. Testing and Verification
- `tests/integration/test_chunk_streaming.gd` covers repeated `step_streaming()` calls respecting `max_in_flight_tasks`, epoch increment and cleanup on `clear_all_chunks()`, direct stale-epoch commit rejection, synchronous 3x3 physics ring completion, and rapid-jump unloading.
- `tests/benchmarks/benchmark_chunk_streaming.gd` records preload wall time, worker sum, commit max, unload time, and static memory.

## 9. Conditions for Reconsidering the Decision
Reconsider if profiling shows chunk regeneration stalls during fast travel/vehicles or if Godot introduces safe multithreaded SceneTree node construction or mesh-server caching across persistent worlds.
