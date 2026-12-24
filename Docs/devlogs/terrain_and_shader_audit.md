# Terrain, Streaming, Floating-Origin, and Shader Audit

Date: 2026-12-24
Branch: `engineering/refactor`

## 1. Procedural Terrain (`scripts/world/terrain_sampler.gd`)

### Mathematical Height Function
For world coordinate `(x, z)` in `[-32000, 32000]` m:

1. Domain warp (`WorldBlueprint._warp_coords`):
   - `wx = x + noise_warp_x(x, z) * 1650.0` (`freq = 0.00014`, 2-octave FBM simplex)
   - `wz = z + noise_warp_z(x + 4100.0, z - 3700.0) * 1650.0` (`freq = 0.00014`, 2-octave FBM simplex)
2. Macro basin elevation (`WorldBlueprint.eval_macro_height`):
   - `macro_n = noise_elev_macro(wx, wz)` (`freq = 0.00009`, 4-octave FBM)
   - `ridge_n = max(0, noise_elev_ridge(1.12 * wx, 1.12 * wz))` (`freq = 0.00013`, 4-octave ridged)
   - `basin_h = (macro_n * 0.5 + 0.5) * 95.0 + pow(ridge_n, 1.45) * 195.0`
   - Rim wall beyond `RIM_START = 27840 m` up to `HALF_WORLD = 32000 m`: adds `t^2 * 280.0` where `t = clamp((edge_d - RIM_START) / 4160.0, 0, 1)`.
3. Local detail layers (`TerrainSampler._compute_height_from_fields`):
   - `noise_elev_detail(x, z) * 4.2` (`freq = 0.0014`, 3-octave FBM)
   - `noise_micro(x, z) * 0.65` (`freq = 0.0065`, 2-octave FBM)
   - `noise_elev_detail(7.5x, 7.5z) * 1.45` + `noise_micro(4.2x, 4.2z) * 0.48`
4. Enclave relief: adds `enclave_height_delta * enclave_weight` (sinkholes lower, Green Islands lift slightly). Multiple overlapping enclaves normalize weighted deltas when `total_w > 1.0`.
5. Road/rail cross-section smoothing (within `half_width + 7.5 m`): blends `88%` toward `road_base_y` (omitting high-frequency micro/fine relief), then applies:
   - Paved highway: parabolic crown `+0.09 m` on deck, Gaussian roadside ditch `-0.40 m` centered at `hw + 1.65 m`.
   - Dirt logging trail: dual wheel ruts `-0.11 m` at `|dist| = 0.92 m`.
   - Rail spur: raised ballast bed `+0.34 m`.
6. Flattened structure pads: lerps toward `site["pos"].y` by smoothstep weight `sw` over `[0.62 * rad, 1.62 * rad]`. Bridges are excluded from pad flattening.
7. River channel carving (within `riv_hw + 11.0 m`): subtracts `(2.6 + riv_hw * 0.25) * (1.0 - sw * 0.55)` weighted by bank smoothstep with organic `noise_micro(3.2x, 3.2z) * 1.9` shoreline wobble.

### Climate Fields & Biome Classification
- `elev_norm = clamp(macro_h / 270.0, 0, 1)`
- `moist = clamp(noise_moisture(w) * 0.65 + 0.5 + (1 - elev_norm) * 0.22 - 0.10, 0, 1)` (`freq = 0.00018`, 3-octave FBM)
- `blight = max(clamp(noise_blight(1.25w) * 0.76 + 0.48, 0, 1), smoothstep(0.66, 0.92, clamp(noise_fault_vein(w), 0, 1)) * 0.74)`
- `human = clamp(noise_human(w) * 0.72 + 0.42, 0, 1)` (`freq = 0.00024`, 3-octave FBM)
- `region = clamp(noise_region(w) * 0.75 + 0.5, 0, 1)` (`freq = 0.000085`, 3-octave FBM)
- Biome override precedence: base climate biome -> enclave (`weight > 0.42`) or micro-pocket (`micro > 0.52 && elev_norm < 0.65 && != GREEN_ISLAND`) -> forced site biome (`weight > 0.35`) -> telemetry power swath (`power_dist < 7.5 && elev_norm < 0.78`).

### Noise Source Table (`WorldBlueprint._setup_noises`)
| Field | Seed Offset | Frequency | Octaves | Fractal Type |
|---|---:|---:|---:|---|
| `noise_warp_x` | +11 | 0.00014 | 2 | FBM |
| `noise_warp_z` | +29 | 0.00014 | 2 | FBM |
| `noise_elev_macro` | +47 | 0.00009 | 4 | FBM |
| `noise_elev_ridge` | +83 | 0.00013 | 4 | Ridged |
| `noise_elev_detail` | +131 | 0.0014 | 3 | FBM |
| `noise_moisture` | +193 | 0.00018 | 3 | FBM |
| `noise_blight` | +257 | 0.00020 | 4 | FBM |
| `noise_fault_vein` | +311 | 0.00032 | 3 | Ridged |
| `noise_human` | +401 | 0.00024 | 3 | FBM |
| `noise_micro` | +503 | 0.0065 | 2 | FBM |
| `noise_region` | +613 | 0.000085 | 3 | FBM |

## 2. World Blueprint & Spatial Indexing (`scripts/world/world_blueprint.gd`)

- All 11 `FastNoiseLite` instances use `TYPE_SIMPLEX_SMOOTH`, `lacunarity = 2.05`, `gain = 0.50`, configured exclusively during `_init()`.
- Spatial buckets are `512 m x 512 m` keyed by `Vector2i(floor(x / 512), floor(z / 512))`.
- Padding audit (insertion reach vs maximum query reach):
  - Enclaves: inserted with `max_reach = rad_a * 1.65`; queried within `max_reach`. Exact.
  - Rivers: inserted with `half_width + 24.0 m`; queried up to `half_width + 11.0 m` plus `1.9 m` wobble. Exact.
  - Roads: inserted with `half_width + 24.0 m`; queried up to `half_width + 7.5 m`. Exact.
  - Sites: inserted with `pad_radius * 2.1`; queried up to `pad_radius * 1.65` (point) and `pad_radius * 1.85` (chunk slice). Exact.
- Known discrepancy (documented, intentionally not altered to preserve seeded world layout): `_sync_single_site_y()` evaluates enclave elevation delta using radial distance instead of the warped ellipse equation used by `TerrainSampler._eval_enclaves_list()`. Impact is minor because the site apron smoothly lerps surrounding ground toward `site["pos"].y`.
- `collect_chunk_slices()` iterates all buckets overlapping `[x0 - 4, x0 + 132] x [z0 - 4, z0 + 132]` and deduplicates references so chunk-border finite-difference normals remain continuous.

## 3. Chunk Mesher (`scripts/world/chunk_mesher.gd`)

- Pure-data static builder safe for `WorkerThreadPool` execution; never touches the SceneTree.
- LOD grid densities: LOD 0 = `64` (`2 m` step), LOD 1 = `32` (`4 m` step), LOD 2 = `16` (`8 m` step).
- Triangle winding: `(i0, i1, i2)` and `(i1, i3, i2)` produce clockwise front faces with `+Y` outward normals in Godot.
- Edge skirts: 4 downward `3.5 m` skirts along chunk boundaries mask cracks across adjacent LOD mismatches and are excluded from `col_faces`.
- Collision geometry: `col_faces` contains the exact unskirted surface triangles when `build_collision` is true.
- Vertex attributes: `UV` tiles every `8.0 m` (16 repeats per chunk); `COLOR = (mud, leaf, rock, wet)`; `UV2 = (ash, myco)`; `CUSTOM0 = (asphalt, gravel, signed_highway_offset, 0)`.

## 4. Asynchronous Chunk Streaming (`scripts/world/chunk_streamer.gd`)

Hardening applied on `engineering/refactor`:
- Introduced unique monotonic `request_id` per `ChunkGenRequest` with explicit states (`QUEUED`, `IN_FLIGHT`, `COMPLETED`, `CANCELLED`, `FAILED`).
- Added `_stream_epoch` incremented on `clear_all_chunks()` so late worker completions from prior world states are discarded rather than committed.
- Added staleness filtering across `step_streaming()`, `wait_for_all_pending_and_commit()`, and `_commit_chunk_job()`.
- Cancelled obsolete in-flight requests when focus moves outside `load_radius_chunks + 1`.
- Reset `job.task_id = -1` immediately after `WorkerThreadPool.wait_for_task_completion()`.
- Validated worker outputs via `ChunkGenResult.from_dict()` (mesh arrays, index count, vertex count, collision faces key `col_faces`).
- Kept all SceneTree and GPU/Physics resource mutations strictly on the main thread.
- Added `get_stream_stats()` exposing active, pending, ready, epoch, total commits, failed tasks, and cancelled-stale counters.

## 5. Floating Origin (`scripts/world/floating_origin.gd`)

- `origin_chunk` stores integer chunk indices (`CHUNK_SIZE = 128 m`) so cumulative floating-point drift is zero.
- Vertical axis `Y` is never shifted.
- `check_and_shift()` fires only when focus exceeds `shift_threshold_m` (default `256 m`) on `X` or `Z`, snapping strictly to `128 m` increments.
- Known contract constraint: nodes storing absolute `world_pos` and recomputing `world_to_local(world_pos)` every frame (such as `ThreatsSystem`) must not be added to `tracked_nodes`, preventing double-shifting.

## 6. Shader Audit (`shaders/*.gdshader`)

All 5 shaders verified with zero unused uniforms (`unused=[]`).

| Shader | Type | Key Uniforms & Inputs | Findings & Fixes Applied |
|---|---|---|---|
| `cascade_terrain.gdshader` | spatial | 5 PBR texture sets, `COLOR`, `UV2`, `CUSTOM0`, `snow_cover`, `rain_wetness`, `rain_ripple_strength` | Fixed `pow(x, 2.0)` on potentially negative `(dist - radius)` in `compute_rain_ripples()` and lane/glint math by using explicit squaring; removed decorative dash in comment; added contract header. |
| `cascade_sky.gdshader` | sky | `sun_dir`/`moon_dir`, elevations, `moon_phase`, `sidereal_angle`, cloud/haze/aurora uniforms | Fixed `pow((sun_elevation + 0.015) / 0.145, 2.0)` negative base at night by explicit squaring; floored `pow()` bases at `0.0001` for strict Vulkan/SPIR-V safety; restored missing closing brace at end of `void sky()` caught by `test_material_parameters.gd`; added contract header. |
| `cascade_water.gdshader` | spatial | `wave_normal`, `rough_tex`, `depth_tex`, `screen_tex`, `beer_factor`, `rain_ripple_strength` | Fixed `pow((dist - radius) * 24.0, 2.0)` negative base by explicit squaring; guarded `view_pos.w` division against near-zero; added contract header. |
| `blight_tendril.gdshader` | spatial | Bark PBR textures, mesh bounds, 4 pose weights, `u_sulfur_glow` | Previously fixed reversed `smoothstep` NaN/Inf bloom; confirmed `safe_norm()` and `max(0.0001, ...)` guards are in place; added contract header. |
| `forest_terrain.gdshader` | spatial | 4 PBR texture sets, `uv_scale`, `detail_uv_scale`, `COLOR` | Clean legacy terrain shader for `ForestWorld.tscn`; no negative `pow()` or reversed `smoothstep`; added contract header. |

Note: `cascade_terrain.gdshader` samples 5 PBR texture sets in the fragment stage with optional rotated dual-sampling. Texture fetches remain as authored to preserve visual quality on Forward+; profiling on low-end GPUs (e.g., MX450) should prioritize reducing `load_radius_chunks` or disabling optional shadow/fog features via quality presets before altering terrain texture richness.
