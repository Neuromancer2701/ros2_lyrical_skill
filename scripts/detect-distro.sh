#!/usr/bin/env bash
# detect-distro.sh — identify the ROS 2 distro in play.
# Always exits 0. Output is a single parseable line.

set -u

emit() {
  local distro="$1"
  local source="$2"
  local confidence="$3"
  local extra="${4:-}"
  if [ -n "$extra" ]; then
    echo "distro=${distro} source=${source} confidence=${confidence} ${extra}"
  else
    echo "distro=${distro} source=${source} confidence=${confidence}"
  fi
  exit 0
}

# Source 1: ROS_DISTRO env var
if [ -n "${ROS_DISTRO:-}" ]; then
  emit "$ROS_DISTRO" "env" "high"
fi

# Fallback (placeholder until later sources are added)
emit "unknown" "none" "low"
