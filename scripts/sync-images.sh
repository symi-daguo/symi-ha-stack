#!/usr/bin/env bash
# sync-images.sh — copy container images from Docker into Kiri.
#
# Kiri has no registry client of its own; images are moved with the
# standard `docker save` / `docker load` pipe.
#
#   ./sync-images.sh              # sync every image the stack needs
#   ./sync-images.sh <image>...   # sync specific images
set -euo pipefail

STACK_DIR="${STACK_DIR:-/opt/ha-stack}"
KIRI_SOCK="${KIRI_SOCK:-unix:///run/kiri/docker.sock}"
KIRI_DOCKER="${KIRI_DOCKER:-docker}"

# Image list comes from docker-compose.yml (the single source of truth);
# fall back to the repo's examples copy when run from a fresh checkout.
compose="$STACK_DIR/docker-compose.yml"
[ -f "$compose" ] || compose="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/examples/docker-compose.yml"

compose_images() {
  local line img
  [ -f "$compose" ] || return 0
  [ -f "$STACK_DIR/.env" ] && { set -a; . "$STACK_DIR/.env" 2>/dev/null; set +a; }
  while IFS= read -r line; do
    img=$(printf '%s' "$line" | sed -E 's/^[[:space:]]*image:[[:space:]]*//')
    [ -z "$img" ] && continue
    img=$(printf '%s' "$img" | sed -E \
      -e "s|\\$\{MATTER_HUB_VERSION:-[^}]*\}|${MATTER_HUB_VERSION:-1.7.18}|")
    printf '%s\n' "$img"
  done < <(grep -E '^[[:space:]]*image:' "$compose")
}

IMAGES=()
while IFS= read -r img; do IMAGES+=("$img"); done < <(compose_images)
[ $# -gt 0 ] && IMAGES=("$@")

for img in "${IMAGES[@]}"; do
  echo "=== $img ==="
  if docker image inspect "$img" >/dev/null 2>&1; then
    echo "  本地已有，直接加载"
  else
    echo "  拉取…"
    docker pull "$img"
  fi
  docker save "$img" | env "DOCKER_HOST=$KIRI_SOCK" "$KIRI_DOCKER" load
  echo "  ✓ 已同步到 Kiri"
done

echo
echo "完成。验证："
echo "  DOCKER_HOST=$KIRI_SOCK $KIRI_DOCKER images"
