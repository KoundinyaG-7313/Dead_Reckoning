# Architecture Decision Records — Dead Reckoning

This directory records the active architectural decisions in the Godot 4 Forward+ codebase (`engineering/refactor`).
Each ADR describes the actual implementation present in the repository rather than retroactive design claims or unexecuted experiments.

| ADR | Title | Primary Implementation |
|---|---|---|
| [ADR-001](ADR-001-floating-origin.md) | Chunk-Aligned Floating Origin | `scripts/world/floating_origin.gd` |
| [ADR-002](ADR-002-chunk-streaming.md) | Asynchronous Chunk Streaming Lifecycle | `scripts/world/chunk_streamer.gd`, `scripts/data/chunk_gen_request.gd`, `scripts/data/chunk_gen_result.gd` |
| [ADR-003](ADR-003-terrain-lod.md) | Terrain LOD Tiers and Edge Skirts | `scripts/world/chunk_mesher.gd` |
| [ADR-004](ADR-004-terrain-sampling.md) | Continuous Procedural Terrain Sampling | `scripts/world/terrain_sampler.gd` |
| [ADR-005](ADR-005-world-generation.md) | Deterministic Macro World Blueprint & Spatial Buckets | `scripts/world/world_blueprint.gd` |
| [ADR-006](ADR-006-threading-model.md) | Pure-Data Worker Threading Model | `ChunkMesher`, `ChunkStreamer`, `TerrainSampler` |
| [ADR-007](ADR-007-save-state-architecture.md) | Schema v2 Delta-Based Save State | `scripts/systems/chunk_delta_store.gd`, `scripts/systems/save_slot_manager.gd`, `scripts/systems/survival/persistence/survival_serializer.gd` |

## Standard Template Sections
Every ADR contains:
1. Context and problem
2. Requirements
3. Alternatives considered
4. Selected implementation
5. Technical justification
6. Trade-offs
7. Known limitations
8. Testing and verification
9. Conditions for reconsidering the decision
