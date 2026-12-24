# ADR-001: Chunk-Aligned Floating Origin

- Status: Accepted
- Primary Files: `scripts/world/floating_origin.gd`

## 1. Context and Problem
Dead Reckoning spans a 64 km x 64 km basin (`[-32000, 32000]` m on X and Z). At 32 km from the origin, standard IEEE-754 32-bit floats used for rendering transforms, vertex positions, shadows, and Jolt/Godot physics lose sub-millimeter precision, producing visible jitter, z-fighting, and contact instability.

## 2. Requirements
- Keep the player, nearby terrain chunks, and physics colliders within a few hundred meters of local `(0, 0, 0)`.
- Prevent cumulative floating-point drift across hundreds of origin recenters.
- Provide one authoritative conversion API between global world coordinates, integer chunk coordinates, and local SceneTree coordinates.
- Leave vertical elevation `Y` unshifted because basin terrain height fits comfortably inside a small range near zero.

## 3. Alternatives Considered
- **Double-precision engine build (`precision=double`):** Supported by compiling custom Godot binaries, but complicates exports, increases memory bandwidth, and prevents running stock engine binaries. Not experimentally benchmarked in this repository.
- **Unquantized arbitrary recenter deltas:** Shifting by the exact player XZ position simplifies threshold triggers, but shifts chunk meshes away from exact `128 m` grid alignments and risks accumulating rounding error over many shifts.
- **Chunk-aligned integer origin (`origin_chunk: Vector2i`):** Keeps exact integer chunk coordinates and quantizes shifts to `CHUNK_SIZE` (`128 m`) multiples.

## 4. Selected Implementation
`FloatingOrigin` tracks `origin_chunk: Vector2i` representing the world chunk at local `(0, 0, 0)` and shifts only when `absf(focus_local_pos.x) > shift_threshold_m` or `absf(focus_local_pos.z) > shift_threshold_m` (default `256.0 m`). Shift deltas are rounded to whole multiples of `CHUNK_SIZE` (`128.0 m`). `local_to_world()`, `world_to_local()`, `world_to_chunk()`, and `chunk_to_local_origin()` provide the authoritative conversions. When shifting, `FloatingOrigin` invokes `apply_origin_shift(shift_vec)` (or subtracts `shift_vec` from `global_position`) on `tracked_nodes`, then emits `origin_shifted(shift_delta, new_origin_chunk)`.

## 5. Technical Justification
Storing the origin strictly as an integer `Vector2i` guarantees zero cumulative drift regardless of session length. Chunk alignment ensures every active chunk node lies at an exact integer multiple of `128 m` in local space, simplifying seam alignment and allowing `ChunkStreamer` to reposition active chunks directly via `chunk_to_local_origin(cx, cz)`.

## 6. Trade-offs
- Systems must follow a strict ownership contract: nodes storing absolute `world_pos` and calling `world_to_local(world_pos)` every frame (such as `ThreatsSystem`) must not be added to `tracked_nodes`, otherwise they suffer double-shifting.
- All persistent save coordinates must convert through `local_to_world()` before serialization.

## 7. Known Limitations
- Vertical `Y` is never shifted; if future content extended vertical elevation by tens of kilometers, `Y` shifting would be needed.
- Particle trails in world space can exhibit a one-frame discontinuity on origin shift unless attached/reset in local space.

## 8. Testing and Verification
- `tests/unit/world/test_chunk_coordinates.gd` verifies boundary rounding (`-0.01`, `127.99`, `128.0`), bucket seams, and `world <-> local` round-trips.
- `tests/unit/world/test_floating_origin.gd` verifies threshold gating, `128 m` quantization, zero `Y` shift, signal emission, relative position preservation, and stability across 6 chained shifts.

## 9. Conditions for Reconsidering the Decision
Reconsider if the engine migrates to stock double-precision builds across all target platforms or if vertical world bounds expand beyond a few kilometers.
