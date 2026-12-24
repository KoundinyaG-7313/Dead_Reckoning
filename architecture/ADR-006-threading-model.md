# ADR-006: Pure-Data Worker Threading Model

- Status: Accepted
- Primary Files: `scripts/world/chunk_mesher.gd`, `scripts/world/chunk_streamer.gd`, `scripts/world/terrain_sampler.gd`

## 1. Context and Problem
Godot's SceneTree and most RenderingServer/PhysicsServer operations are not safe to mutate concurrently from arbitrary background threads. However, CPU-heavy terrain sampling, mesh array generation, and foliage scatter solving must run off the main thread to keep frame pacing smooth during exploration.

## 2. Requirements
- Zero SceneTree mutations from worker threads.
- Zero unsynchronized mutation of shared noise fields, biome tables, or spatial buckets during worker execution.
- Clean synchronization, validation, and handle release when tasks complete or worlds unload.

## 3. Alternatives Considered
- **Creating `ArrayMesh`, `ConcavePolygonShape3D`, and `Node3D` on worker threads:** Violates Godot threading safety assumptions across some drivers/platforms and risks race conditions on server RIDs.
- **Dedicated custom `Thread` ring buffer:** Offers explicit shutdown control, but duplicates Godot's built-in `WorkerThreadPool` scheduling and core-count balancing.
- **Pure-data `WorkerThreadPool` tasks with main-thread SceneTree commit:** Matches Godot's documented concurrency model with zero locks during chunk generation.

## 4. Selected Implementation
- Worker thread boundary (`ChunkStreamer.ChunkBuildJob.run()`): calls `ChunkMesher.build_chunk_data()` and `ChunkGenResult.from_dict()`, producing only `Packed*Array` buffers and plain `Dictionary` data.
- Shared read-only inputs: `WorldBlueprint` is fully populated in `_init()` before workers start; `BiomeRegistry.get_all_specs()` is initialized eagerly in `TerrainSampler._init()`; `asset_bank.get_variant_counts()` passes an immutable snapshot dictionary into each job.
- Main thread boundary (`ChunkStreamer._commit_chunk_job()`): creates `ArrayMesh`, `ConcavePolygonShape3D`, `MultiMesh`, `Node3D`, and attaches them to the SceneTree inside `max_commits_per_frame`.

## 5. Technical Justification
Lock-free reads against immutable data eliminate mutex contention, deadlocks, and subtle race bugs while saturating available CPU cores via `WorkerThreadPool`.

## 6. Trade-offs
- Allocating and uploading `ArrayMesh`, `ConcavePolygonShape3D`, and `MultiMesh` instances remains on the main thread (reflected in `max_single_commit_ms` during blocking preload).
- Each job stores an intermediate `Dictionary` + `ChunkGenResult` wrapper until committed or discarded.

## 7. Known Limitations
- `_exit_tree()` waits synchronously for pending worker tasks via `_flush_pending_tasks()`, which can briefly stall scene teardown if 8 LOD 0 jobs just started.
- `CascadeLandmarks.build_landmark()` runs strictly on the main thread rather than pre-computing pure-data descriptors on workers.

## 8. Testing and Verification
- `tests/integration/test_chunk_streaming.gd` exercises concurrent submission, epoch cancellation, task handle reset (`pending_tasks == 0`), and clean teardown without errors.

## 9. Conditions for Reconsidering the Decision
Reconsider if main-thread commit spikes exceed frame budget targets during fast movement, at which point `ArrayMesh`/physics uploads could be staggered across multiple frames per chunk.
