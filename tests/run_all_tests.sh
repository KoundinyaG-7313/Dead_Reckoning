#!/usr/bin/env bash
set -uo pipefail

GODOT_BIN="${GODOT_BIN:-godot}"
TOTAL=0
FAILED=0
LOG_DIR="${TEST_LOG_DIR:-/tmp/dead_reckoning_test_logs}"
mkdir -p "$LOG_DIR"

TESTS=(
  "res://tests/unit/world/test_terrain_sampler.gd"
  "res://tests/unit/world/test_chunk_mesher.gd"
  "res://tests/unit/world/test_chunk_coordinates.gd"
  "res://tests/unit/world/test_floating_origin.gd"
  "res://tests/unit/world/test_biome_classification.gd"
  "res://tests/unit/systems/test_inventory.gd"
  "res://tests/unit/systems/test_save_system.gd"
  "res://tests/unit/systems/test_radio_system.gd"
  "res://tests/unit/systems/test_weather.gd"
  "res://tests/unit/rendering/test_material_parameters.gd"
  "res://tests/integration/test_chunk_streaming.gd"
  "res://tests/integration/test_world_generation.gd"
  "res://tests/integration/test_save_load_roundtrip.gd"
  "res://tests/integration/test_player_world_interaction.gd"
)

for t in "${TESTS[@]}"; do
  TOTAL=$((TOTAL + 1))
  base="$(basename "$t" .gd)"
  log_file="$LOG_DIR/${base}.log"
  if timeout 60 "$GODOT_BIN" --headless --path . -s "$t" >"$log_file" 2>&1; then
    grep -E '^\[(PASS|FAIL)\]' "$log_file" || echo "[PASS] $base"
  else
    rc=$?
    FAILED=$((FAILED + 1))
    if [ "$rc" -eq 124 ]; then
      echo "[FAIL] $base (timed out after 60s; see $log_file)"
    else
      echo "[FAIL] $base (rc=$rc; see $log_file)"
    fi
    tail -n 20 "$log_file"
  fi
done

echo "SUMMARY: $((TOTAL - FAILED))/${TOTAL} passed, ${FAILED} failed"
exit "$FAILED"
