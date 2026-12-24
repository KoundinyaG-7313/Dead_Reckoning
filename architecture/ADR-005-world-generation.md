# ADR-005: Deterministic Macro World Blueprint & Spatial Buckets

- Status: Accepted
- Primary Files: `scripts/world/world_blueprint.gd`

## 1. Context and Problem
A 64 km x 64 km Pacific Northwest basin requires coherent macro infrastructure: continuous highways passing through the Km 0 crash site, industrial hubs connected by rail spurs, ridge-mounted relay towers, safe houses (including Green Island sanctuaries), quarantine gates (with one northern mountain exit), rivers with bridges, and ~960 warped biome enclaves. Generating these dynamically per chunk would break global connectivity.

## 2. Requirements
- Deterministic generation from a single integer `world_seed`.
- Global connectivity across highways, rail spurs, dirt trails, and power lines without expensive runtime pathfinding.
- Sub-millisecond spatial lookup of overlapping enclaves, roads, rivers, and sites from any coordinate.
- Read-only immutability once `_init()` completes.

## 3. Alternatives Considered
- **Per-chunk procedural Voronoi/grid roads:** Fast per chunk, but produces artificial orthogonal grids or awkward dead-ends rather than terrain-following Cascade highways.
- **Unindexed linear arrays for feature queries:** Checking hundreds of enclaves and thousands of road/river segments per terrain vertex is O(N) and far too slow for real-time streaming.
- **Up-front 250 m A* + MST macro blueprint indexed into 512 m spatial hash buckets:** Pays ~4.9 s once during world load to make all runtime spatial queries near-constant time.

## 4. Selected Implementation
`WorldBlueprint._init(seed_val)` runs a fixed 6-stage deterministic pipeline: (1) configure 11 `FastNoiseLite` fields, (2) trace 12 meandering rivers, (3) place up to 960 warped elliptical enclaves, (4) place 14 `StructureKind` groups (`CRASH_SITE`, 10 `QUARANTINE_GATE` with 1 northern `mountain_pass` exit, 8 `INDUSTRIAL_HUB`, 28 `RELAY_TOWER`, 16 `RANGER_OUTPOST`, 24 `FORESTRY_WORKSITE`, 32 `TUNNEL_PORTAL`, 90 `SAFE_HOUSE`, 200 `CAMPSITE_OR_DECOY`, `FINALE_CACHE`), (5) route networks over a `256 x 256` (`250 m`) slope-weighted A* grid connected via Prim's MST, and (6) detect river bridges and place abandoned vehicles, barricades, and wilderness discoveries. Features are inserted into `512 m` spatial buckets padded beyond each feature's maximum query radius.

## 5. Technical Justification
The fixed pipeline order combined with a seeded `RandomNumberGenerator` guarantees identical world geometry and story structure locations for identical seeds. `512 m` buckets (`4 x 4` chunks per bucket) keep bucket lists short while minimizing duplicated cross-bucket references.

## 6. Trade-offs
- World initialization takes ~4.9 s on headless single-threaded CPU before streaming begins.
- `ROUTER_GRID = 256` (`250 m` cells) prioritizes build speed over fine hairpin switchbacks; smoothing iterations mitigate stair-stepping visually.
- Changing any step order or RNG call count shifts generated world layouts for existing seeds.

## 7. Known Limitations
- `_sync_single_site_y()` evaluates enclave height offset radially rather than with warped ellipse coordinates.
- No spatial serialization exists for `WorldBlueprint` itself; loading a save regenerates the blueprint from `world_seed` and overlays `ChunkDeltaStore`.

## 8. Testing and Verification
- `tests/integration/test_world_generation.gd` verifies identical-seed determinism, distinct-seed displacement, required story counts (`10` gates, `1` mountain exit, `28` relays, `90` safe houses), HF-01 distance from Km 0, and populated spatial buckets.

## 9. Conditions for Reconsidering the Decision
Reconsider if initial load time exceeds platform startup targets (in which case blueprint generation could be cached per seed or offloaded to a background task behind a loading screen).
