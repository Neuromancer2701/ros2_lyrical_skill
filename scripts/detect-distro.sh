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

# Source 2: package.xml ros_distro attribute (search CWD recursively, shallow)
PACKAGE_XML="$(find . -maxdepth 3 -name package.xml -print -quit 2>/dev/null)"
if [ -n "$PACKAGE_XML" ]; then
  DISTRO_FROM_XML="$(grep -oE 'ros_distro="[a-z]+"' "$PACKAGE_XML" | head -1 | sed -E 's/ros_distro="([a-z]+)"/\1/')"
  if [ -n "$DISTRO_FROM_XML" ]; then
    emit "$DISTRO_FROM_XML" "package_xml" "high"
  fi
fi

# Source 3: /opt/ros/<distro>/setup.bash (test override via ROS_LYRICAL_SKILL_OPT_ROS)
OPT_ROS="${ROS_LYRICAL_SKILL_OPT_ROS:-/opt/ros}"
if [ -d "$OPT_ROS" ]; then
  INSTALLED="$(find "$OPT_ROS" -mindepth 1 -maxdepth 1 -type d -exec test -e {}/setup.bash \; -print 2>/dev/null \
    | xargs -n1 basename 2>/dev/null | sort -r)"
  if [ -n "$INSTALLED" ]; then
    PRIMARY="$(echo "$INSTALLED" | head -1)"
    OTHERS="$(echo "$INSTALLED" | tail -n +2 | sort | paste -sd,)"
    if [ -n "$OTHERS" ]; then
      emit "$PRIMARY" "opt_ros" "medium" "also_installed=${OTHERS}"
    else
      emit "$PRIMARY" "opt_ros" "medium"
    fi
  fi
fi

# Source 4: colcon.meta
if [ -f colcon.meta ]; then
  DISTRO_FROM_COLCON="$(grep -oE '"ros_distro"[[:space:]]*:[[:space:]]*"[a-z]+"' colcon.meta | head -1 | sed -E 's/.*"([a-z]+)"$/\1/')"
  if [ -n "$DISTRO_FROM_COLCON" ]; then
    emit "$DISTRO_FROM_COLCON" "colcon" "medium"
  fi
fi

# Source 5: heuristic — repo name or README mentions a distro
HEURISTIC_TARGETS=("README.md" "package.xml")
for f in "${HEURISTIC_TARGETS[@]}"; do
  [ -f "$f" ] || continue
  for d in lyrical kilted jazzy iron humble rolling; do
    if grep -qiE "ros[- ]?2?[[:space:]]+${d}( luth| kaiju| jalisco| irwini| hawksbill)?" "$f"; then
      emit "$d" "heuristic" "low"
    fi
  done
done

# Final fallback
emit "unknown" "none" "low"
