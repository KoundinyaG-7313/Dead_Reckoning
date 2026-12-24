# ADR-004: Continuous Procedural Terrain Sampling

- Status: Accepted
- Primary Files: `scripts/world/terrain_sampler.gd`

## 1. Context and Problem
Both `ChunkMesher` (worker threads) and gameplay systems (player grounding, wildlife, props, audio surface detection, radio terrain reception) need identical, deterministic terrain heights, normals, biome IDs, and road/river distances at arbitrary world coordinates across a 64 km x 64 km basin without storing a multi-gigabyte prebaked heightmap.

## 2. Requirements
- Pure functional evaluation given `(x, z)` and an immutable `WorldBlueprint`.
- Deterministic output for identical seeds.
- Smooth integration of roads (crowns, ditches, ruts, ballast), flattened building pads, carved riverbeds, and biome enclaves.
- Finite outputs with no NaN or infinity across `[-32000, 32000]` m.
- Thread-safe read-only access from `WorkerThreadPool`.

## 3. Alternatives Considered
- **Prebaked global heightmap texture:** Fast O(1) lookup, but a `2 m` grid over `64 km x 64 km` requires `32768 x 32768` (`~4 GB` in 32-bit float) before biome/road/river layers.
- **Chunk-local noise without macro routing:** Cannot support continuous basin-spanning highways, rivers, and sightline ridges.
- **Layered analytical noise + bucketed vector modifiers:** Zero multi-GB memory footprint, exact coordinate evaluation anywhere, and fast chunk slicing.

## 4. Selected Implementation
`TerrainSampler` combines domain-warped macro/ridge `FastNoiseLite` elevation with detail/micro relief, enclave height deltas, road/rail bed cross-profiles, flattened structure pad lerping, and wobbled river carving (documented mathematically in `Docs/devlogs/terrain_and_shader_audit.md`). `BiomeRegistry.get_all_specs()` is called eagerly in `_init()` so worker threads read an already-initialized immutable table. `collect_chunk_slices()` pre-gathers overlapping `512 m` buckets padded by `4 m` for each chunk so `sample_point_sliced()` avoids repeated hash lookups across 4,225 vertices.

## 5. Technical Justification
Evaluating the exact same function for rendering meshes, collision triangles, flora placement, and gameplay queries prevents floating props and mismatched footstep surfaces. Pre-slicing buckets keeps per-sample latency around `0.05 ms` un-sliced and substantially less inside `ChunkMesher`.

## 6. Trade-offs
- Evaluating 11 noise layers and vector segment projections per vertex costs ~250 ms CPU per LOD 0 chunk on a single thread.
- Analytical river carving subtracts depth locally rather than running a full hydraulic erosion simulation, so riverbeds can occasionally climb slightly over gentle ridges if blueprint flow bias overrides local descent.

## 7. Known Limitations
- Single-bucket point sampling relies on `WorldBlueprint` padding every inserted circle/segment beyond the sampler's query reach (audited exact in `Docs/devlogs/terrain_and_shader_audit.md`).
- `WorldBlueprint._sync_single_site_y()` approximates enclave height delta radially rather than using `TerrainSampler._eval_enclaves_list()`'s warped ellipse, leaving small edge transitions handled by the pad apron lerp.

## 8. Testing and Verification
- `tests/unit/world/test_terrain_sampler.gd` asserts identical-seed determinism, distinct-seed variation, finite values, unit `+Y` normals, rim mountain elevation rise, and `TerrainSampleData` validity.
- `tests/benchmarks/benchmark_terrain_sampling.gd` records 4,000-iteration avg/median/p95 timings and checksums.

## 9. Conditions for Reconsidering the Decision
Reconsider if terrain sculpting/digging at runtime is introduced, or if profiling demands a cached tile heightmap pyramid for distant LODs.
