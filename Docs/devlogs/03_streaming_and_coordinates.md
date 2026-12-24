# Devlog 03: Streaming Lifecycle, Terrain Documentation, and Shader Stability

Date: 2026-12-24
Branch: `engineering/refactor`
Commit: `a6132c0`

## Goals
Harden asynchronous chunk streaming against stale results and task leaks, document the exact mathematics and invariants of terrain generation and floating origin, and harden GLSL `pow()` calls across shaders for strict Vulkan/SPIR-V compliance.

## Chunk Streamer Hardening (`scripts/world/chunk_streamer.gd`)
- Added monotonic `request_id` tracking and `ChunkGenRequest` lifecycle states (`QUEUED`, `IN_FLIGHT`, `COMPLETED`, `CANCELLED`, `FAILED`).
- Added `_stream_epoch` incremented on `clear_all_chunks()` so late worker completions from prior world states are discarded instead of committed.
- Cancelled in-flight requests when focus leaves `load_radius_chunks + 1`.
- Filtered stale/cancelled/failed jobs in `step_streaming()`, `wait_for_all_pending_and_commit()`, and `_commit_chunk_job()`.
- Reset `job.task_id = -1` immediately after `WorkerThreadPool.wait_for_task_completion()`.
- Added `ChunkGenResult.from_dict()` output validation and `get_stream_stats()` telemetry.

## Terrain, Blueprint, Mesher, and Floating Origin Documentation
- Added factual class contract headers to `terrain_sampler.gd`, `world_blueprint.gd`, `chunk_mesher.gd`, and `floating_origin.gd`.
- Audited spatial bucket padding vs query reach across enclaves, rivers, roads, and sites (all exact).
- Documented the minor discrepancy between `WorldBlueprint._sync_single_site_y()` radial enclave estimation and `TerrainSampler._eval_enclaves_list()` lobe-warped ellipses without changing world generation output.
- Detailed full formulas and noise table in `Docs/devlogs/terrain_and_shader_audit.md`.

## Shader Stability Audit (`shaders/*.gdshader`)
- **`cascade_terrain.gdshader`:** Replaced `pow(x, 2.0)` on potentially negative `(dist - radius)` in `compute_rain_ripples()` and on lane/glint factors with explicit squaring; removed decorative dash in comment; added contract header.
- **`cascade_sky.gdshader`:** Replaced `pow((sun_elevation + 0.015) / 0.145, 2.0)` (negative at night) and anti-sun `pow(..., 2.0)` with explicit squaring; floored `pow()` bases at `0.0001`; added contract header.
- **`cascade_water.gdshader`:** Replaced `pow((dist - radius) * 24.0, 2.0)` with explicit squaring; guarded `view_pos.w` division against near-zero; added contract header.
- **`blight_tendril.gdshader` & `forest_terrain.gdshader`:** Verified reversed `smoothstep` fixes remain intact and added contract headers.
