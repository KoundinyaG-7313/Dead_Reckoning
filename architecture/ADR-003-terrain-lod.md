# ADR-003: Terrain LOD Tiers and Edge Skirts

- Status: Accepted
- Primary Files: `scripts/world/chunk_mesher.gd`

## 1. Context and Problem
With `load_radius_chunks = 5` (`11 x 11 = 121` active chunks spanning `1.4 km` across), rendering every chunk at `2 m` vertex spacing (`64 x 64` grid, `8,704` tris including skirts) wastes geometry, memory, and CPU generation time on distant terrain where fine surface detail is invisible under Cascade fog and canopy.

## 2. Requirements
- Provide sharp collision and road/ditch profiles near the player.
- Cut triangle count and meshing cost substantially for mid- and far-field chunks.
- Prevent visible hairline cracks where a finer LOD chunk borders a coarser LOD chunk without rebuilding neighboring index buffers on every LOD transition.
- Keep physics collision limited strictly to unskirted surface triangles.

## 3. Alternatives Considered
- **Stitching index-buffer variants per neighbor LOD mask (CDLOD/border masks):** Eliminates skirt overdraw, but multiplies mesh configurations and requires remeshing or swapping indices whenever a neighbor changes LOD.
- **Continuous geometry clipmaps:** Strong GPU scaling for open vistas, but complicates per-chunk biome/road splat attributes and Godot `ConcavePolygonShape3D` chunk physics alignment.
- **Fixed power-of-two chunk grids (`64`, `32`, `16`) with downward `3.5 m` edge skirts:** Simple, stateless, and guarantees zero cracks at arbitrary neighbor LOD pairings.

## 4. Selected Implementation
`ChunkMesher` defines `LOD_GRIDS = [64, 32, 16]` for `128 m` chunks (`2 m`, `4 m`, and `8 m` spacing respectively). `ChunkStreamer` assigns LOD 0 within Chebyshev distance `<= 1` (`physics_radius_chunks = 1`), LOD 1 within `<= 3`, and LOD 2 beyond. Every chunk appends four downward edge skirts extending `SKIRT_DEPTH = 3.5 m` below boundary vertices with matching vertex attributes, while `col_faces` includes only the unskirted surface triangles (`surf_idx_count`).

## 5. Technical Justification
Baseline headless benchmarks show meshing time drops sharply per tier (`~262 ms` LOD 0 w/ collision, `~78 ms` LOD 1, `~23.5 ms` LOD 2), and triangle count drops from `8,704` (LOD 0) to `2,304` (LOD 1) to `640` (LOD 2). Skirts keep each chunk fully self-contained on worker threads with zero cross-chunk index dependencies.

## 6. Trade-offs
- Skirts add `stride * 4` vertices and `grid * 4 * 2` triangles per chunk (about 6% overhead at LOD 0).
- Extremely steep cliffs where a coarser LOD misses a ridge crest deeper than `3.5 m` could theoretically expose a thin gap.

## 7. Known Limitations
- Steep boundary normal estimation uses a fixed finite-difference step (`2.0 m`) on chunk borders, which matches LOD 0 spacing but can slightly smooth very tight ditches on LOD 2 silhouettes.
- River surface meshes are generated only for chunks passing the `has_river` check and do not currently receive skirts.

## 8. Testing and Verification
- `tests/unit/world/test_chunk_mesher.gd` validates vertex/normal counts (including skirts), index ranges, clockwise `+Y` surface winding, unit finite normals, exact edge height equality between adjacent chunks `(0, 0)` and `(1, 0)`, skirt exclusion from `col_faces`, and LOD 0/1/2 validity.

## 9. Conditions for Reconsidering the Decision
Reconsider if terrain draw distance expands substantially into alpine panoramas lacking fog or if skirt seams become visible across steep `> 3.5 m` escarpment height deltas at LOD 0/2 boundaries.
