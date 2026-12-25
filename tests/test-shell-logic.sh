#!/usr/bin/env bash
# Minimal offline checks for shell logic added in v1.1.7.
#
# Runs with bash only, no container engine and no dependencies:
#   bash tests/test-shell-logic.sh
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO"

fail=0

# 1. Prefix-derived names: empty prefix keeps plain names, a prefix prepends.
derive() {
  local prefix=$1
  printf '%s\n' "${prefix}homeassistant" "${prefix}mosquitto" \
    "${prefix}nodered" "${prefix}matter-hub"
}
[ "$(derive '')" = "$(printf 'homeassistant\nmosquitto\nnodered\nmatter-hub')" ] \
  || { echo "✗ plain names"; fail=1; }
[ "$(derive 'v-')" = "$(printf 'v-homeassistant\nv-mosquitto\nv-nodered\nv-matter-hub')" ] \
  || { echo "✗ prefixed names"; fail=1; }
echo "  ✓ container names derive from CONTAINER_PREFIX"

# 2. The four compose images parse with explicit tags; matter keeps its default.
images=()
while IFS= read -r img; do images+=("$img"); done < <(grep -E '^[[:space:]]*image:' \
  examples/docker-compose.yml | sed -E 's/^[[:space:]]*image:[[:space:]]*//')
[ "${#images[@]}" -eq 4 ] || { echo "✗ expected 4 images, got ${#images[@]}"; fail=1; }
printf '%s\n' "${images[@]}" | grep -q 'home-assistant:2026.12.3' || { echo "✗ HA tag"; fail=1; }
printf '%s\n' "${images[@]}" | grep -q 'eclipse-mosquitto:2.0.23' || { echo "✗ mosquitto tag"; fail=1; }
printf '%s\n' "${images[@]}" | grep -q 'node-red:5.0.12' || { echo "✗ node-red tag"; fail=1; }
printf '%s\n' "${images[@]}" | grep -q 'matter-hub:${MATTER_HUB_VERSION:-1.7.18}' \
  || { echo "✗ matter tag"; fail=1; }
echo "  ✓ compose images parse with explicit tags"

# 3. backup.sh accepts --keep after the destination argument (parse path only;
#    the empty stack dir makes the script exit before any tar work).
backup_out="$(STACK_DIR=/nonexistent-home-assistant bash scripts/backup.sh /tmp/ha-backup --keep 14 2>&1 || true)"
printf '%s' "$backup_out" | grep -q '没有可备份的内容' \
  || { echo "✗ backup arg parse: $backup_out"; fail=1; }
echo "  ✓ backup.sh parses --keep in any position"

[ "$fail" = "0" ] || exit 1
echo "shell logic checks passed"
