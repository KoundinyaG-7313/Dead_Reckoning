# Benchmark Comparison: Baseline vs. Post-Refactor

Date: 2026-12-24
Reference Branch: `main` (`b53a4c5`)
Refactored Branch: `engineering/refactor`

## Test Environment (Identical for Both Runs)
- Godot Engine: `4.8-stable (arch_linux)`
- CPU: `11th Gen Intel(R) Core(TM) i5-1135G7 @ 2.40GHz`
- RAM: `15,750 MiB`
- GPU: `headless_dummy` (`display_driver="headless"`)
- Renderer Setting: `forward_plus`
- World Seed: `4041994`
- Chunk Size: `128.0 m`

## Terrain Sampling (`4,000` iterations)
| Metric | Baseline | Post-Refactor | Note |
|---|---:|---:|---|
| Checksum | `6395705614.6` | `6395705614.6` | Exact match; zero terrain math drift |
| `WorldBlueprint` gen | `4,872.72 ms` | `4,709.11 ms` | Within normal single-run CPU jitter |
| `sample_point` avg / med / p95 | `0.0502 / 0.0480 / 0.0710 ms` | `0.0515 / 0.0490 / 0.0700 ms` | Essentially identical |
| Spatial road+river avg / med / p95 | `0.0102 / 0.0070 / 0.0210 ms` | `0.0103 / 0.0080 / 0.0220 ms` | Essentially identical |
| Peak static memory | `69.00 MB` | `69.05 MB` | Essentially identical |

## Chunk Meshing (`12` iterations per LOD)
| Config | Tris | Col Faces (Base / Post) | Baseline avg / med / p95 | Post-Refactor avg / med / p95 |
|---|---:|---:|---:|---:|
| `lod0_col` (`64x64`) | `8,704` | `0* / 8,192` | `262.09 / 264.26 / 329.81 ms` | `255.64 / 257.44 / 292.90 ms` |
| `lod0_nocol` (`64x64`) | `8,704` | `0 / 0` | `248.66 / 249.79 / 267.62 ms` | `237.29 / 232.90 / 281.06 ms` |
| `lod1_nocol` (`32x32`) | `2,304` | `0 / 0` | `77.97 / 73.65 / 101.11 ms` | `70.11 / 70.80 / 78.38 ms` |
| `lod2_nocol` (`16x16`) | `640` | `0 / 0` | `23.50 / 23.06 / 26.67 ms` | `21.19 / 21.12 / 22.30 ms` |

`*` Baseline JSON recorded `collision_faces: 0` solely because `benchmark_chunk_meshing.gd` queried `"collision_faces"` instead of `ChunkMesher`'s actual `"col_faces"` key. Collision generation itself was active in both runs.

## Chunk Streaming (`121` chunks, radius `5`, LOD 0 `<= 1`, LOD 1 `<= 3`, physics `<= 1`)
| Metric | Baseline | Post-Refactor |
|---|---:|---:|
| `preload_wall_ms` | `5,159.15 ms` | `4,555.09 ms` |
| `worker_cpu_ms_sum` | `9,745 ms` | `8,484 ms` |
| `max_single_commit_ms` | `2,443 ms` | `2,024 ms` |
| `unload_all_ms` | `3.53 ms` | `3.58 ms` |
| Static memory before / loaded / after unload / peak | `1,002.56 / 1,258.02 / 1,257.86 / 1,270.78 MB` | `1,002.77 / 1,258.23 / 1,258.07 / 1,271.18 MB` |

## Honest Interpretation
This refactor prioritized architecture, explicit data contracts, lifecycle safety, shader stability, and automated verification rather than algorithmic optimization. The small wall-time reductions observed in single headless runs (~3-10% on meshing and preload) fall within normal thermal/scheduler variation and must not be claimed as optimization wins without multi-run statistical profiling. Memory overhead from adding `ChunkGenRequest` and `ChunkGenResult` tracking objects is negligible (`+0.40 MB` peak across `121` chunks).
