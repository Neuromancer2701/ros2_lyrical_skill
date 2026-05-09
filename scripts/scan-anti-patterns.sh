#!/usr/bin/env bash
# scan-anti-patterns.sh — grep CWD for known stale ROS 2 idioms.
# Always exits 0. Prints findings one per line, or "no_findings".

set -u

FOUND=0
SECTION_REF="SKILL.md#top-traps"

# Build the file list (respect .gitignore inside git repos; include untracked-but-not-ignored)
list_files() {
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git ls-files --others --cached --exclude-standard
  else
    find . -type d \( -name build -o -name install -o -name log -o -name .git \) -prune -o -type f -print | sed 's|^\./||'
  fi
}

emit() {
  local file="$1"
  local line="$2"
  local severity="$3"
  local id="$4"
  local desc="$5"
  echo "${file}:${line} [${severity}] ${id} — ${desc} (see: ${SECTION_REF})"
  FOUND=1
}

# Pattern: twist-on-cmd-vel
# Match a Twist publication or subscription whose topic name is "cmd_vel".
scan_twist_on_cmd_vel() {
  local files
  files="$(list_files | grep -E '\.(cpp|hpp|cc|h|py|launch\.py)$' || true)"
  [ -z "$files" ] && return 0
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    # Find Twist references in the same file as a "cmd_vel" topic literal.
    if grep -qE 'geometry_msgs[/:]:?[mM]sg[/:]:?Twist\b' "$f" && grep -qE '"cmd_vel"' "$f"; then
      local line
      line="$(grep -nE 'geometry_msgs[/:]:?[mM]sg[/:]:?Twist\b' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "SILENT-FAIL" "twist-on-cmd-vel" \
        "plain Twist on cmd_vel; Nav 2 default is TwistStamped since Kilted"
    fi
  done <<< "$files"
}

scan_error_code_names_bt() {
  local files
  files="$(list_files | grep -E '\.(xml|yaml|yml)$' || true)"
  [ -z "$files" ] && return 0
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    if grep -qE '\berror_code_names\b' "$f"; then
      local line
      line="$(grep -nE '\berror_code_names\b' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "RUNTIME-CRASH" "error-code-names-bt" \
        "Nav 2 BT param renamed to error_code_name_prefixes in Kilted"
    fi
  done <<< "$files"
}

scan_gripper_controllers() {
  local files
  files="$(list_files | grep -E '\.(yaml|yml|xml)$' || true)"
  [ -z "$files" ] && return 0
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    if grep -qE 'effort_controllers/GripperActionController' "$f"; then
      local line
      line="$(grep -nE 'effort_controllers/GripperActionController' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "BUILD-BREAK" "gripper-effort" \
        "use parallel_gripper_action_controller/GripperActionController (Kilted+)"
    fi
    if grep -qE 'position_controllers/GripperActionController' "$f"; then
      local line
      line="$(grep -nE 'position_controllers/GripperActionController' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "BUILD-BREAK" "gripper-position" \
        "use parallel_gripper_action_controller/GripperActionController (Kilted+)"
    fi
  done <<< "$files"
}

scan_nav2_lifecycle() {
  local files
  files="$(list_files | grep -E '\.(cpp|hpp|cc|h)$' || true)"
  [ -z "$files" ] && return 0
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    if grep -qE '\bnav2_util::LifecycleNode\b' "$f"; then
      local line; line="$(grep -nE '\bnav2_util::LifecycleNode\b' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "BUILD-BREAK" "nav2-util-lifecycle" \
        "Nav 2 plugins must derive from nav2::LifecycleNode (Lyrical+)"
    fi
    # Only flag rclcpp_lifecycle::LifecycleNode in files under a nav2_* package.
    if [[ "$f" == *nav2_* ]] && grep -qE '\brclcpp_lifecycle::LifecycleNode\b' "$f"; then
      local line; line="$(grep -nE '\brclcpp_lifecycle::LifecycleNode\b' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "BUILD-BREAK" "nav2-rclcpp-lifecycle" \
        "Nav 2 plugins must derive from nav2::LifecycleNode + nav2:: factory wrappers (Lyrical+)"
    fi
  done <<< "$files"
}

scan_pid_antiwindup_old() {
  local files
  files="$(list_files | grep -E '\.(yaml|yml)$' || true)"
  [ -z "$files" ] && return 0
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    if grep -qE '^\s*(antiwindup|i_clamp_max|i_clamp_min)\s*:' "$f"; then
      local line; line="$(grep -nE '^\s*(antiwindup|i_clamp_max|i_clamp_min)\s*:' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "BUILD-BREAK" "pid-antiwindup-old" \
        "control_toolbox PID uses AntiWindupStrategy enum since Kilted"
    fi
  done <<< "$files"
}

scan_cmake_legacy() {
  local files
  files="$(list_files | grep -E 'CMakeLists\.txt$' || true)"
  [ -z "$files" ] && return 0
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    if grep -qE '\bament_target_dependencies\s*\(' "$f"; then
      local line; line="$(grep -nE '\bament_target_dependencies\s*\(' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "DEPRECATION" "ament-target-deps" \
        "use target_link_libraries(target PUBLIC rclcpp::rclcpp ...) since Kilted"
    fi
    if grep -qE '\bfind_package\s*\(\s*fastrtps\b' "$f"; then
      local line; line="$(grep -nE '\bfind_package\s*\(\s*fastrtps\b' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "SILENT-FAIL" "find-package-fastrtps" \
        "package renamed to fastdds in Kilted (RMW name unchanged)"
    fi
  done <<< "$files"
}

scan_rclcpp_legacy() {
  local files
  files="$(list_files | grep -E '\.(cpp|hpp|cc|h)$' || true)"
  [ -z "$files" ] && return 0
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    # EventsExecutor (without EventsCBGExecutor)
    if grep -qE '\bEventsExecutor\b' "$f" && ! grep -qE '\bEventsCBGExecutor\b' "$f"; then
      local line; line="$(grep -nE '\bEventsExecutor\b' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "DEPRECATION" "events-executor-old" \
        "use EventsCBGExecutor (Lyrical+); EventsExecutor is deprecated"
    fi
    # rclcpp/qos_event.hpp removed in Jazzy
    if grep -qE '#include\s+"rclcpp/qos_event\.hpp"' "$f"; then
      local line; line="$(grep -nE '#include\s+"rclcpp/qos_event\.hpp"' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "BUILD-BREAK" "rclcpp-qos-event-header" \
        "use rclcpp/event_handler.hpp since Jazzy"
    fi
    # Non-const subscriber callback signature: void <name>(std::shared_ptr<T>)
    if grep -qE 'void\s+\w+\s*\(\s*std::shared_ptr\s*<\s*[^>]+\s*>\s*[a-zA-Z_]' "$f" \
       && ! grep -qE 'std::shared_ptr\s*<\s*const' "$f"; then
      local line; line="$(grep -nE 'void\s+\w+\s*\(\s*std::shared_ptr\s*<' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "BUILD-BREAK" "subscriber-non-const" \
        "subscriber callbacks must accept std::shared_ptr<const T> since Jazzy"
    fi
  done <<< "$files"
}

scan_cpp_pre20_on_lyrical() {
  local files
  files="$(list_files | grep -E 'CMakeLists\.txt$' || true)"
  [ -z "$files" ] && return 0
  # Only fire when a package.xml in the same dir targets lyrical.
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    local dir; dir="$(dirname "$f")"
    [ -f "$dir/package.xml" ] || continue
    grep -qE 'ros_distro="lyrical"' "$dir/package.xml" || continue
    if grep -qE 'CMAKE_CXX_STANDARD\s+(14|17)\b' "$f"; then
      local line; line="$(grep -nE 'CMAKE_CXX_STANDARD\s+(14|17)\b' "$f" | head -1 | cut -d: -f1)"
      emit "$f" "$line" "BUILD-BREAK" "cpp-pre20-on-lyrical" \
        "Lyrical requires C++20 minimum"
    fi
  done <<< "$files"
}

scan_twist_on_cmd_vel
scan_error_code_names_bt
scan_gripper_controllers
scan_nav2_lifecycle
scan_pid_antiwindup_old
scan_cmake_legacy
scan_rclcpp_legacy
scan_cpp_pre20_on_lyrical

if [ "$FOUND" -eq 0 ]; then
  echo "no_findings"
fi
exit 0
