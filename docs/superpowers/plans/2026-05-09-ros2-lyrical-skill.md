# ROS 2 Lyrical Skill Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a dual-format (Gemini CLI extension + Claude Code plugin) skill that injects post-Jazzy ROS 2 knowledge — covering Kilted Kaiju and Lyrical Luth — into AI coding agents so they stop emitting deprecated, removed, or silently-broken patterns.

**Architecture:** A single canonical `SKILL.md` body holds the frontmatter, the 15-entry severity-sorted Top traps section, and per-package reference sections. Deeper edge-case content lives in `references/<package>.md`. Two POSIX bash scripts (`scripts/detect-distro.sh`, `scripts/scan-anti-patterns.sh`) ground the agent in the user's actual distro and codebase. The Gemini CLI extension manifest and the Claude Code plugin manifest both point at the same `SKILL.md`. Tests are bats-core fixtures + a manual behavioral checklist.

**Tech Stack:** POSIX bash (scripts), bats-core (script tests), markdown (skill content), JSON (manifests), GitHub Actions (CI), git tags + semver (releases).

**Spec:** `docs/superpowers/specs/2026-05-08-ros2-lyrical-skill-design.md` is the source of truth. When this plan and the spec disagree, the spec wins; flag the conflict to the user.

---

## Phase 1 — Foundation

### Task 1: Initialize VERSION and CHANGELOG

**Files:**
- Create: `VERSION`
- Create: `CHANGELOG.md`

- [ ] **Step 1: Create the VERSION file**

```bash
echo "0.1.0" > VERSION
```

- [ ] **Step 2: Create the initial CHANGELOG**

```markdown
# Changelog

All notable changes to this project are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Initial scaffolding for the ROS 2 Lyrical Skill.
```

Write this content to `CHANGELOG.md`.

- [ ] **Step 3: Verify**

```bash
cat VERSION
# Expected: 0.1.0
ls CHANGELOG.md
# Expected: CHANGELOG.md
```

- [ ] **Step 4: Commit**

```bash
git add VERSION CHANGELOG.md
git commit -m "chore: initialize VERSION (0.1.0) and CHANGELOG"
```

---

## Phase 2 — Bats test infrastructure

### Task 2: Set up bats-core and verify on a smoke test

**Files:**
- Create: `tests/test_smoke.bats`
- Create: `tests/fixtures/.gitkeep`

- [ ] **Step 1: Verify bats-core is available**

```bash
which bats || echo "NOT INSTALLED"
```

If not installed:

```bash
sudo apt-get update && sudo apt-get install -y bats
```

(On macOS: `brew install bats-core`. The plan assumes Linux per the working environment.)

- [ ] **Step 2: Create fixtures directory placeholder**

```bash
mkdir -p tests/fixtures
touch tests/fixtures/.gitkeep
```

- [ ] **Step 3: Write a smoke bats test**

Create `tests/test_smoke.bats` with this content:

```bash
#!/usr/bin/env bats

@test "bats is wired up" {
  result="hello"
  [ "$result" = "hello" ]
}
```

- [ ] **Step 4: Run the smoke test**

```bash
bats tests/test_smoke.bats
```

Expected: `1 test, 0 failures`. If it fails, fix bats setup before proceeding.

- [ ] **Step 5: Commit**

```bash
git add tests/test_smoke.bats tests/fixtures/.gitkeep
git commit -m "test: add bats smoke test and fixtures dir"
```

---

## Phase 3 — `scripts/detect-distro.sh` (TDD, one source per task)

The script always exits `0` and prints a single line in the format:
`distro=<...> source=<...> confidence=<high|medium|low> [also_installed=<csv>]`

Each task below adds detection of one resolution source. The priority order in the spec is: env → package_xml → opt_ros → colcon → heuristic → unknown.

### Task 3: detect-distro skeleton + env-var path

**Files:**
- Create: `scripts/detect-distro.sh`
- Create: `tests/test_detect.bats`

- [ ] **Step 1: Write the failing bats test**

Create `tests/test_detect.bats`:

```bash
#!/usr/bin/env bats

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/../scripts/detect-distro.sh"
  TMP="$(mktemp -d)"
  cd "$TMP"
}

teardown() {
  rm -rf "$TMP"
}

@test "env var ROS_DISTRO=lyrical resolves to lyrical with high confidence" {
  ROS_DISTRO=lyrical run "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == "distro=lyrical source=env confidence=high" ]]
}

@test "env var ROS_DISTRO=kilted resolves to kilted" {
  ROS_DISTRO=kilted run "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"distro=kilted"* ]]
  [[ "$output" == *"source=env"* ]]
}
```

- [ ] **Step 2: Run the test, verify FAIL**

```bash
bats tests/test_detect.bats
```

Expected: failure, `scripts/detect-distro.sh` does not exist.

- [ ] **Step 3: Implement the script**

Create `scripts/detect-distro.sh`:

```bash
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
```

```bash
chmod +x scripts/detect-distro.sh
```

- [ ] **Step 4: Run the test, verify PASS**

```bash
bats tests/test_detect.bats
```

Expected: `2 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add scripts/detect-distro.sh tests/test_detect.bats
git commit -m "feat(detect-distro): scaffold script + env-var resolution"
```

---

### Task 4: detect-distro — package.xml resolution

**Files:**
- Modify: `scripts/detect-distro.sh`
- Modify: `tests/test_detect.bats`

- [ ] **Step 1: Add failing tests**

Append to `tests/test_detect.bats`:

```bash
@test "package.xml ros_distro attribute resolves" {
  cat > package.xml <<'EOF'
<?xml version="1.0"?>
<package format="3">
  <name>my_pkg</name>
  <version>0.0.1</version>
  <description>test</description>
  <maintainer email="x@y.com">x</maintainer>
  <license>Apache-2.0</license>
  <depend ros_distro="lyrical">rclcpp</depend>
</package>
EOF
  unset ROS_DISTRO
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"distro=lyrical"* ]]
  [[ "$output" == *"source=package_xml"* ]]
  [[ "$output" == *"confidence=high"* ]]
}

@test "env wins over package.xml" {
  cat > package.xml <<'EOF'
<?xml version="1.0"?>
<package format="3"><depend ros_distro="kilted">rclcpp</depend></package>
EOF
  ROS_DISTRO=lyrical run "$SCRIPT"
  [[ "$output" == *"distro=lyrical"* ]]
  [[ "$output" == *"source=env"* ]]
}
```

- [ ] **Step 2: Run, verify the new tests fail**

```bash
bats tests/test_detect.bats
```

Expected: 2 new failures (env-wins test will pass coincidentally because env-var path already returns env first; verify both expected lines).

- [ ] **Step 3: Add package.xml resolution**

In `scripts/detect-distro.sh`, replace the "Fallback" comment block with:

```bash
# Source 2: package.xml ros_distro attribute (search CWD recursively, shallow)
PACKAGE_XML="$(find . -maxdepth 3 -name package.xml -print -quit 2>/dev/null)"
if [ -n "$PACKAGE_XML" ]; then
  DISTRO_FROM_XML="$(grep -oE 'ros_distro="[a-z]+"' "$PACKAGE_XML" | head -1 | sed -E 's/ros_distro="([a-z]+)"/\1/')"
  if [ -n "$DISTRO_FROM_XML" ]; then
    emit "$DISTRO_FROM_XML" "package_xml" "high"
  fi
fi

# Fallback (still placeholder)
emit "unknown" "none" "low"
```

- [ ] **Step 4: Run tests, verify all pass**

```bash
bats tests/test_detect.bats
```

Expected: `4 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add scripts/detect-distro.sh tests/test_detect.bats
git commit -m "feat(detect-distro): resolve from package.xml ros_distro"
```

---

### Task 5: detect-distro — /opt/ros installed-distros resolution

**Files:**
- Modify: `scripts/detect-distro.sh`
- Modify: `tests/test_detect.bats`

- [ ] **Step 1: Add failing tests**

Append to `tests/test_detect.bats`:

```bash
@test "opt-ros single distro resolves to medium confidence" {
  unset ROS_DISTRO
  FAKE_OPT="$TMP/opt/ros"
  mkdir -p "$FAKE_OPT/kilted"
  touch "$FAKE_OPT/kilted/setup.bash"
  ROS_LYRICAL_SKILL_OPT_ROS="$FAKE_OPT" run "$SCRIPT"
  [[ "$output" == *"distro=kilted"* ]]
  [[ "$output" == *"source=opt_ros"* ]]
  [[ "$output" == *"confidence=medium"* ]]
}

@test "opt-ros multiple distros: most-recent primary, others in also_installed" {
  unset ROS_DISTRO
  FAKE_OPT="$TMP/opt/ros"
  mkdir -p "$FAKE_OPT/jazzy" "$FAKE_OPT/kilted" "$FAKE_OPT/lyrical"
  touch "$FAKE_OPT/jazzy/setup.bash" "$FAKE_OPT/kilted/setup.bash" "$FAKE_OPT/lyrical/setup.bash"
  ROS_LYRICAL_SKILL_OPT_ROS="$FAKE_OPT" run "$SCRIPT"
  [[ "$output" == *"distro=lyrical"* ]]
  [[ "$output" == *"source=opt_ros"* ]]
  [[ "$output" == *"also_installed=jazzy,kilted"* ]]
}
```

The `ROS_LYRICAL_SKILL_OPT_ROS` env var is a test-only override so we don't depend on the real `/opt/ros`. Implement it in the script.

- [ ] **Step 2: Run, verify fail**

```bash
bats tests/test_detect.bats
```

Expected: 2 new failures.

- [ ] **Step 3: Add opt-ros resolution**

In `scripts/detect-distro.sh`, replace the placeholder fallback with:

```bash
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

# Fallback (still placeholder)
emit "unknown" "none" "low"
```

Note: `sort -r` sorts alphabetically descending, which gives Lyrical > Kilted > Jazzy correctly. Verify on the test fixture — if alpha order ever conflicts with chronological order in a future release, switch to an explicit ranked list.

- [ ] **Step 4: Run, verify all pass**

```bash
bats tests/test_detect.bats
```

Expected: `6 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add scripts/detect-distro.sh tests/test_detect.bats
git commit -m "feat(detect-distro): resolve from /opt/ros installed distros"
```

---

### Task 6: detect-distro — colcon.meta + heuristic + unknown fallback

**Files:**
- Modify: `scripts/detect-distro.sh`
- Modify: `tests/test_detect.bats`

- [ ] **Step 1: Add failing tests**

```bash
@test "colcon.meta with distro key resolves" {
  unset ROS_DISTRO
  cat > colcon.meta <<'EOF'
{ "names": { "default": { "ros_distro": "kilted" } } }
EOF
  ROS_LYRICAL_SKILL_OPT_ROS="$TMP/none" run "$SCRIPT"
  [[ "$output" == *"distro=kilted"* ]]
  [[ "$output" == *"source=colcon"* ]]
  [[ "$output" == *"confidence=medium"* ]]
}

@test "heuristic: README mentioning Lyrical Luth" {
  unset ROS_DISTRO
  echo "This package is for ROS 2 Lyrical Luth." > README.md
  ROS_LYRICAL_SKILL_OPT_ROS="$TMP/none" run "$SCRIPT"
  [[ "$output" == *"distro=lyrical"* ]]
  [[ "$output" == *"source=heuristic"* ]]
  [[ "$output" == *"confidence=low"* ]]
}

@test "nothing found: unknown" {
  unset ROS_DISTRO
  ROS_LYRICAL_SKILL_OPT_ROS="$TMP/none" run "$SCRIPT"
  [[ "$output" == "distro=unknown source=none confidence=low" ]]
}
```

- [ ] **Step 2: Run, verify fail**

```bash
bats tests/test_detect.bats
```

- [ ] **Step 3: Add colcon, heuristic, unknown fallback**

Replace the trailing `emit "unknown" ...` with:

```bash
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
```

- [ ] **Step 4: Run, verify all pass**

```bash
bats tests/test_detect.bats
```

Expected: `9 tests, 0 failures`.

- [ ] **Step 5: Commit**

```bash
git add scripts/detect-distro.sh tests/test_detect.bats
git commit -m "feat(detect-distro): add colcon, heuristic, and unknown fallback"
```

---

## Phase 4 — `scripts/scan-anti-patterns.sh` (TDD, grouped patterns)

Each pattern (or group of closely-related patterns) is one task. The script scans the user's repo (CWD), respects `.gitignore` if in a git repo, and prints one finding per line in the format:

```
<file>:<line> [SEVERITY] <pattern_id> — <description> (see: <skill_section>)
```

If no findings: prints `no_findings`. Always exits 0.

### Task 7: scan-anti-patterns scaffolding + first pattern (twist-on-cmd-vel)

**Files:**
- Create: `scripts/scan-anti-patterns.sh`
- Create: `tests/test_scan.bats`
- Create: `tests/fixtures/twist_on_cmd_vel/teleop.cpp`
- Create: `tests/fixtures/twist_on_cmd_vel/.no-anti-patterns` (control fixture)

- [ ] **Step 1: Write the fixture**

`tests/fixtures/twist_on_cmd_vel/teleop.cpp`:

```cpp
#include "rclcpp/rclcpp.hpp"
#include "geometry_msgs/msg/twist.hpp"

class TeleopNode : public rclcpp::Node {
  rclcpp::Publisher<geometry_msgs::msg::Twist>::SharedPtr pub_;
public:
  TeleopNode() : Node("teleop") {
    pub_ = create_publisher<geometry_msgs::msg::Twist>("cmd_vel", 10);
  }
};
```

- [ ] **Step 2: Write the failing bats test**

Create `tests/test_scan.bats`:

```bash
#!/usr/bin/env bats

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/../scripts/scan-anti-patterns.sh"
  FIXTURES="$BATS_TEST_DIRNAME/fixtures"
}

@test "no findings on empty fixture" {
  TMP="$(mktemp -d)"
  cd "$TMP"
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "no_findings" ]
  rm -rf "$TMP"
}

@test "twist-on-cmd-vel detected in fixture" {
  cd "$FIXTURES/twist_on_cmd_vel"
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"teleop.cpp"* ]]
  [[ "$output" == *"[SILENT-FAIL]"* ]]
  [[ "$output" == *"twist-on-cmd-vel"* ]]
}
```

- [ ] **Step 3: Run, verify fail**

```bash
bats tests/test_scan.bats
```

- [ ] **Step 4: Implement scaffolding + first pattern**

Create `scripts/scan-anti-patterns.sh`:

```bash
#!/usr/bin/env bash
# scan-anti-patterns.sh — grep CWD for known stale ROS 2 idioms.
# Always exits 0. Prints findings one per line, or "no_findings".

set -u

FOUND=0
SECTION_REF="SKILL.md#top-traps"

# Build the file list (respect .gitignore inside git repos)
list_files() {
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git ls-files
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

scan_twist_on_cmd_vel

if [ "$FOUND" -eq 0 ]; then
  echo "no_findings"
fi
exit 0
```

```bash
chmod +x scripts/scan-anti-patterns.sh
```

- [ ] **Step 5: Run, verify all pass**

```bash
bats tests/test_scan.bats
```

Expected: `2 tests, 0 failures`.

- [ ] **Step 6: Commit**

```bash
git add scripts/scan-anti-patterns.sh tests/test_scan.bats tests/fixtures/twist_on_cmd_vel
git commit -m "feat(scan): scaffold script + twist-on-cmd-vel pattern"
```

---

### Task 8: scan-anti-patterns — error-code-names-bt

**Files:**
- Create: `tests/fixtures/error_code_names/bt.xml`
- Modify: `scripts/scan-anti-patterns.sh`
- Modify: `tests/test_scan.bats`

- [ ] **Step 1: Fixture**

`tests/fixtures/error_code_names/bt.xml`:

```xml
<root BTCPP_format="4" main_tree_to_execute="MainTree">
  <BehaviorTree ID="MainTree">
    <ComputePathToPose goal="{goal}" path="{path}"
                      error_code_names="{path_error_code}" />
  </BehaviorTree>
</root>
```

- [ ] **Step 2: Failing test**

```bash
@test "error-code-names-bt detected in BT XML" {
  cd "$FIXTURES/error_code_names"
  run "$SCRIPT"
  [[ "$output" == *"bt.xml"* ]]
  [[ "$output" == *"[RUNTIME-CRASH]"* ]]
  [[ "$output" == *"error-code-names-bt"* ]]
}
```

- [ ] **Step 3: Run, verify fail**

- [ ] **Step 4: Add the pattern function**

In `scripts/scan-anti-patterns.sh`, before the `scan_twist_on_cmd_vel` invocation:

```bash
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
```

Then call it after `scan_twist_on_cmd_vel`:

```bash
scan_error_code_names_bt
```

- [ ] **Step 5: Run, verify pass**

- [ ] **Step 6: Commit**

```bash
git add scripts/scan-anti-patterns.sh tests/test_scan.bats tests/fixtures/error_code_names
git commit -m "feat(scan): error-code-names-bt pattern"
```

---

### Task 9: scan-anti-patterns — gripper controllers (effort + position)

**Files:**
- Create: `tests/fixtures/gripper_controllers/controllers.yaml`
- Modify: `scripts/scan-anti-patterns.sh`
- Modify: `tests/test_scan.bats`

- [ ] **Step 1: Fixture**

`tests/fixtures/gripper_controllers/controllers.yaml`:

```yaml
controller_manager:
  ros__parameters:
    update_rate: 100
    left_gripper:
      type: effort_controllers/GripperActionController
    right_gripper:
      type: position_controllers/GripperActionController
```

- [ ] **Step 2: Failing tests**

```bash
@test "gripper-effort detected" {
  cd "$FIXTURES/gripper_controllers"
  run "$SCRIPT"
  [[ "$output" == *"gripper-effort"* ]]
  [[ "$output" == *"[BUILD-BREAK]"* ]]
}

@test "gripper-position detected" {
  cd "$FIXTURES/gripper_controllers"
  run "$SCRIPT"
  [[ "$output" == *"gripper-position"* ]]
}
```

- [ ] **Step 3: Run, verify fail**

- [ ] **Step 4: Add patterns**

```bash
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
```

Add the call: `scan_gripper_controllers`.

- [ ] **Step 5: Run, verify pass**

- [ ] **Step 6: Commit**

```bash
git add scripts/scan-anti-patterns.sh tests/test_scan.bats tests/fixtures/gripper_controllers
git commit -m "feat(scan): gripper controller migration patterns"
```

---

### Task 10: scan-anti-patterns — Nav 2 base-class migration

**Files:**
- Create: `tests/fixtures/nav2_lifecycle_old/my_planner.cpp`
- Modify: `scripts/scan-anti-patterns.sh`
- Modify: `tests/test_scan.bats`

- [ ] **Step 1: Fixture**

`tests/fixtures/nav2_lifecycle_old/my_planner.cpp` (note the file lives under a path with `nav2_` to trigger the second pattern):

```cpp
#include "nav2_util/lifecycle_node.hpp"
#include "rclcpp_lifecycle/lifecycle_node.hpp"

class MyPlanner : public nav2_util::LifecycleNode {
public:
  MyPlanner() : nav2_util::LifecycleNode("my_planner") {}
};

class OtherPlanner : public rclcpp_lifecycle::LifecycleNode {
public:
  OtherPlanner() : rclcpp_lifecycle::LifecycleNode("other") {}
};
```

The fixture path must contain `nav2_` for the rclcpp-lifecycle-inside-nav2 pattern to fire. Place it under `tests/fixtures/nav2_lifecycle_old/nav2_my_planner/my_planner.cpp` instead of the path above.

- [ ] **Step 2: Failing tests**

```bash
@test "nav2-util-lifecycle detected" {
  cd "$FIXTURES/nav2_lifecycle_old"
  run "$SCRIPT"
  [[ "$output" == *"nav2-util-lifecycle"* ]]
  [[ "$output" == *"[BUILD-BREAK]"* ]]
}

@test "nav2-rclcpp-lifecycle detected only inside nav2_* paths" {
  cd "$FIXTURES/nav2_lifecycle_old"
  run "$SCRIPT"
  [[ "$output" == *"nav2-rclcpp-lifecycle"* ]]
}
```

- [ ] **Step 3: Run, verify fail**

- [ ] **Step 4: Add patterns**

```bash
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
```

Call it.

- [ ] **Step 5: Run, verify pass**

- [ ] **Step 6: Commit**

```bash
git add scripts/scan-anti-patterns.sh tests/test_scan.bats tests/fixtures/nav2_lifecycle_old
git commit -m "feat(scan): Nav 2 lifecycle base-class migration patterns"
```

---

### Task 11: scan-anti-patterns — PID anti-windup config

**Files:**
- Create: `tests/fixtures/pid_antiwindup/pid.yaml`
- Modify: `scripts/scan-anti-patterns.sh`
- Modify: `tests/test_scan.bats`

- [ ] **Step 1: Fixture**

`tests/fixtures/pid_antiwindup/pid.yaml`:

```yaml
my_controller:
  ros__parameters:
    pid:
      p: 1.0
      i: 0.1
      d: 0.0
      antiwindup: true
      i_clamp_max: 5.0
      i_clamp_min: -5.0
```

- [ ] **Step 2: Failing test**

```bash
@test "pid-antiwindup-old detected" {
  cd "$FIXTURES/pid_antiwindup"
  run "$SCRIPT"
  [[ "$output" == *"pid-antiwindup-old"* ]]
  [[ "$output" == *"[BUILD-BREAK]"* ]]
}
```

- [ ] **Step 3: Run, verify fail**

- [ ] **Step 4: Add pattern**

```bash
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
```

Call it.

- [ ] **Step 5: Run, verify pass**

- [ ] **Step 6: Commit**

```bash
git add scripts/scan-anti-patterns.sh tests/test_scan.bats tests/fixtures/pid_antiwindup
git commit -m "feat(scan): PID anti-windup config pattern"
```

---

### Task 12: scan-anti-patterns — ament_target_dependencies + find_package fastrtps

**Files:**
- Create: `tests/fixtures/cmake_legacy/CMakeLists.txt`
- Modify: `scripts/scan-anti-patterns.sh`
- Modify: `tests/test_scan.bats`

- [ ] **Step 1: Fixture**

`tests/fixtures/cmake_legacy/CMakeLists.txt`:

```cmake
cmake_minimum_required(VERSION 3.20)
project(legacy)

find_package(ament_cmake REQUIRED)
find_package(fastrtps REQUIRED)
find_package(rclcpp REQUIRED)

add_executable(node src/node.cpp)
ament_target_dependencies(node rclcpp)

ament_package()
```

- [ ] **Step 2: Failing tests**

```bash
@test "ament-target-deps detected" {
  cd "$FIXTURES/cmake_legacy"
  run "$SCRIPT"
  [[ "$output" == *"ament-target-deps"* ]]
  [[ "$output" == *"[DEPRECATION]"* ]]
}

@test "find-package-fastrtps detected" {
  cd "$FIXTURES/cmake_legacy"
  run "$SCRIPT"
  [[ "$output" == *"find-package-fastrtps"* ]]
  [[ "$output" == *"[SILENT-FAIL]"* ]]
}
```

- [ ] **Step 3: Run, verify fail**

- [ ] **Step 4: Add patterns**

```bash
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
```

Call it.

- [ ] **Step 5: Run, verify pass**

- [ ] **Step 6: Commit**

```bash
git add scripts/scan-anti-patterns.sh tests/test_scan.bats tests/fixtures/cmake_legacy
git commit -m "feat(scan): CMake legacy patterns (ament_target_deps, fastrtps)"
```

---

### Task 13: scan-anti-patterns — EventsExecutor deprecation + qos_event header + non-const subscriber callback

**Files:**
- Create: `tests/fixtures/rclcpp_legacy/node.cpp`
- Modify: `scripts/scan-anti-patterns.sh`
- Modify: `tests/test_scan.bats`

- [ ] **Step 1: Fixture**

`tests/fixtures/rclcpp_legacy/node.cpp`:

```cpp
#include "rclcpp/rclcpp.hpp"
#include "rclcpp/qos_event.hpp"
#include "std_msgs/msg/string.hpp"

void on_msg(std::shared_ptr<std_msgs::msg::String> msg) { (void)msg; }

int main(int argc, char ** argv) {
  rclcpp::init(argc, argv);
  rclcpp::experimental::executors::EventsExecutor exec;
  return 0;
}
```

- [ ] **Step 2: Failing tests**

```bash
@test "events-executor-old detected" {
  cd "$FIXTURES/rclcpp_legacy"
  run "$SCRIPT"
  [[ "$output" == *"events-executor-old"* ]]
}

@test "rclcpp-qos-event-header detected" {
  cd "$FIXTURES/rclcpp_legacy"
  run "$SCRIPT"
  [[ "$output" == *"rclcpp-qos-event-header"* ]]
}

@test "subscriber-non-const detected" {
  cd "$FIXTURES/rclcpp_legacy"
  run "$SCRIPT"
  [[ "$output" == *"subscriber-non-const"* ]]
}
```

- [ ] **Step 3: Run, verify fail**

- [ ] **Step 4: Add patterns**

```bash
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
```

Call it.

The non-const-pointer regex is heuristic — may produce false positives. Acceptable for v1; the agent can verify each finding before acting.

- [ ] **Step 5: Run, verify pass**

- [ ] **Step 6: Commit**

```bash
git add scripts/scan-anti-patterns.sh tests/test_scan.bats tests/fixtures/rclcpp_legacy
git commit -m "feat(scan): rclcpp legacy patterns"
```

---

### Task 14: scan-anti-patterns — C++ standard pre-20 in a Lyrical-targeted package

**Files:**
- Create: `tests/fixtures/cpp_pre20/CMakeLists.txt`
- Create: `tests/fixtures/cpp_pre20/package.xml`
- Modify: `scripts/scan-anti-patterns.sh`
- Modify: `tests/test_scan.bats`

- [ ] **Step 1: Fixtures**

`tests/fixtures/cpp_pre20/CMakeLists.txt`:

```cmake
cmake_minimum_required(VERSION 3.20)
project(my_pkg)
set(CMAKE_CXX_STANDARD 17)
find_package(ament_cmake REQUIRED)
ament_package()
```

`tests/fixtures/cpp_pre20/package.xml`:

```xml
<?xml version="1.0"?>
<package format="3">
  <name>my_pkg</name>
  <version>0.0.1</version>
  <description>Targets ROS 2 Lyrical Luth.</description>
  <maintainer email="x@y.com">x</maintainer>
  <license>Apache-2.0</license>
  <depend ros_distro="lyrical">rclcpp</depend>
</package>
```

- [ ] **Step 2: Failing test**

```bash
@test "cpp-pre20-on-lyrical detected when package.xml targets lyrical" {
  cd "$FIXTURES/cpp_pre20"
  run "$SCRIPT"
  [[ "$output" == *"cpp-pre20-on-lyrical"* ]]
  [[ "$output" == *"[BUILD-BREAK]"* ]]
}
```

- [ ] **Step 3: Run, verify fail**

- [ ] **Step 4: Add pattern**

```bash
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
```

Call it.

- [ ] **Step 5: Run, verify pass**

- [ ] **Step 6: Commit**

```bash
git add scripts/scan-anti-patterns.sh tests/test_scan.bats tests/fixtures/cpp_pre20
git commit -m "feat(scan): C++ pre-20 standard in Lyrical-targeted package"
```

---

### Task 15: scan-anti-patterns — verify .gitignore is respected

**Files:**
- Modify: `tests/test_scan.bats`

- [ ] **Step 1: Add a regression test for .gitignore handling**

```bash
@test "build/ install/ log/ are not scanned" {
  TMP="$(mktemp -d)"
  cd "$TMP"
  git init -q
  git config user.email "x@x" && git config user.name "x"
  echo "build/" > .gitignore
  echo "install/" >> .gitignore
  echo "log/" >> .gitignore
  mkdir -p build install log src
  cat > build/teleop.cpp <<'EOF'
#include "geometry_msgs/msg/twist.hpp"
auto pub = create_publisher<geometry_msgs::msg::Twist>("cmd_vel", 10);
EOF
  git add .gitignore && git commit -q -m "init"
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "no_findings" ]
  rm -rf "$TMP"
}
```

- [ ] **Step 2: Run**

```bash
bats tests/test_scan.bats
```

If it fails, the `list_files` function in `scan-anti-patterns.sh` is not respecting gitignore. The implementation already uses `git ls-files` when in a git repo — verify this works on the fixture above. If it does not, switch to `git ls-files --others --cached --exclude-standard` (which respects .gitignore) and re-run.

- [ ] **Step 3: Run final scan tests**

```bash
bats tests/test_scan.bats
```

Expected: all scan tests pass.

- [ ] **Step 4: Commit**

```bash
git add tests/test_scan.bats scripts/scan-anti-patterns.sh
git commit -m "test(scan): verify .gitignore-respecting behavior"
```

---

## Phase 5 — `SKILL.md` content

### Task 16: SKILL.md frontmatter + section skeleton

**Files:**
- Create: `SKILL.md`

- [ ] **Step 1: Write the file**

Create `SKILL.md`:

````markdown
---
name: ros2-lyrical-skill
description: |
  Use whenever working with ROS 2 code (any C++ or Python file with rclcpp/rclpy,
  CMakeLists with ament_cmake, package.xml, launch.py, Nav 2/ros2_control config,
  or when the user mentions ROS 2/Kilted/Lyrical/Jazzy/Nav 2). Provides post-Jazzy
  changes through Lyrical Luth so the agent does not suggest removed APIs,
  deprecated patterns, or behaviors that silently changed.
---

# ROS 2 Lyrical Skill

A reference for changes since ROS 2 Jazzy Jalisco (LTS, May 2024) through
Kilted Kaiju (May 2025) and Lyrical Luth (May 2026).

## How to use this skill

1. Run `scripts/detect-distro.sh` first to confirm which distro the user is on.
2. Skim "Top traps" before suggesting any ROS 2 code.
3. When working in a specific package (Nav 2, ros2_control, etc.), read its
   section in full before writing or editing code.
4. For deep edge cases, load `references/<package>.md`.

If you are about to suggest code that touches: `cmd_vel` topics, Nav 2 plugins,
ros2_control PID/grippers, lifecycle nodes, ament CMake, or QoS — STOP and
re-read the relevant section of this skill.

## Top traps

(Populated in Task 17.)

## Per-package reference

### rclcpp
(Populated in Task 18.)

### rclpy
(Populated in Task 19.)

### Nav 2
(Populated in Task 20.)

### ros2_control
(Populated in Task 21.)

### rosbag2
(Populated in Task 22.)

### ros2cli
(Populated in Task 23.)

### launch
(Populated in Task 24.)

### ament_cmake / colcon
(Populated in Task 25.)

### RMW & QoS
(Populated in Task 26.)

### Platform & deps
(Populated in Task 27.)

## When to load `references/<package>.md`

| Situation | Load |
|-----------|------|
| Migrating an existing Nav 2 plugin to Lyrical | `references/nav2.md` |
| Tuning a PID controller in ros2_control | `references/ros2_control.md` |
| Async Python service orchestration | `references/rclpy.md` |
| Choosing an executor for a perf-sensitive node | `references/rclcpp.md` |
| Configuring rosbag2 service APIs / split files | `references/rosbag2.md` |
| Mixing image_transport with lifecycle | `references/rclcpp.md` |

## Maintenance metadata

- Skill version: see `VERSION`
- Covers: ROS 2 Jazzy → Lyrical Luth
- Last verified: 2026-05-09
- Sources: see `Sources:` block at the end of each per-package section
````

- [ ] **Step 2: Verify structure**

```bash
grep -c '^### ' SKILL.md
# Expected: 10 (the per-package sections)
grep -c '^## ' SKILL.md
# Expected: 5 (How to use, Top traps, Per-package reference, When to load, Maintenance)
```

- [ ] **Step 3: Commit**

```bash
git add SKILL.md
git commit -m "feat(skill): SKILL.md frontmatter and section skeleton"
```

---

### Task 17: Top traps section (15 entries, severity-sorted)

**Files:**
- Modify: `SKILL.md`

This task replaces the `(Populated in Task 17.)` placeholder under `## Top traps` with the 15 entries from the spec's content inventory. Each entry uses the exact format specified in the spec ("Change format" section).

**Format reminder for every entry:**

```
### [SEVERITY] [Distro] One-line title

```<lang>
// WRONG
[3-6 lines]
```
```<lang>
// RIGHT
[3-6 lines]
```
Why: <one sentence>.
```

- [ ] **Step 1: Replace the placeholder with all 15 entries**

In `SKILL.md`, replace the line `(Populated in Task 17.)` under `## Top traps` with the following entries in order. Sources: spec section "Top traps (15 items, severity-sorted)" and the upstream URLs in the spec's Sources section.

The full 15 entries follow. Write them verbatim.

````markdown
These are the highest-impact stale-knowledge errors. Severity-sorted (silent failures first).

### [SILENT-FAIL] [Kilted] Nav 2 cmd_vel is now TwistStamped

```cpp
// WRONG — robot will not move under default Nav 2 config
auto pub = node->create_publisher<geometry_msgs::msg::Twist>("cmd_vel", 10);
```
```cpp
// RIGHT
auto pub = node->create_publisher<geometry_msgs::msg::TwistStamped>("cmd_vel", 10);
// Or set Nav 2 param `enable_stamped_cmd_vel: false` to opt out.
```
Why: Nav 2 changed the default `cmd_vel` type in Kilted. Plain `Twist` publishers and subscribers do not error — they silently fail to connect.

### [SILENT-FAIL] [Kilted] `fastrtps` package renamed to `fastdds`

```cmake
# WRONG — package no longer exists under this name
find_package(fastrtps REQUIRED)
```
```cmake
# RIGHT
find_package(fastdds REQUIRED)
# RMW implementation name (rmw_fastrtps_cpp) is unchanged.
```
Why: The eProsima package was renamed in Kilted. CMake will fail to find `fastrtps`; XML profile env-var names also changed.

### [RUNTIME-CRASH] [Kilted] Nav 2 BT param `error_code_names` is gone

```xml
<!-- WRONG — Nav 2 startup aborts -->
<ComputePathToPose goal="{goal}" path="{path}"
                   error_code_names="{path_error_code}" />
```
```xml
<!-- RIGHT — use error_code_name_prefixes (per-action prefix list) -->
<ComputePathToPose goal="{goal}" path="{path}"
                   error_code_name_prefixes="['compute_path']" />
```
Why: Renamed in Kilted. Old name is rejected at parse time. Valid prefixes include `compute_path`, `follow_path`, `nav_to_pose`, `nav_thru_poses`, `dock_robot`, `undock_robot`, `route`, `assisted_teleop`, `backup`, `drive_on_heading`, `spin`, `wait`.

### [BUILD-BREAK] [Kilted] Gripper controllers moved

```yaml
# WRONG — controllers no longer exist
left_gripper:
  type: effort_controllers/GripperActionController
right_gripper:
  type: position_controllers/GripperActionController
```
```yaml
# RIGHT
left_gripper:
  type: parallel_gripper_action_controller/GripperActionController
right_gripper:
  type: parallel_gripper_action_controller/GripperActionController
```
Why: Both old gripper controllers were removed in Kilted; the parallel-gripper variant is now the unified path regardless of effort vs. position style.

### [BUILD-BREAK] [Lyrical] Nav 2 plugins must derive from `nav2::LifecycleNode`

```cpp
// WRONG — pre-Lyrical plugin pattern
class MyPlanner : public rclcpp_lifecycle::LifecycleNode {
public:
  MyPlanner() : rclcpp_lifecycle::LifecycleNode("my_planner") {
    auto client = create_client<MyService>("svc");
  }
};
```
```cpp
// RIGHT — Lyrical pattern: nav2::LifecycleNode + factory wrappers
#include "nav2_ros_common/lifecycle_node.hpp"
class MyPlanner : public nav2::LifecycleNode {
public:
  MyPlanner() : nav2::LifecycleNode("my_planner") {
    // Factory methods on nav2::LifecycleNode — no template node argument
    auto client = create_client<MyService>("svc");
  }
};
```
Why: Lyrical introduces typed `nav2::*` wrappers (`ServiceClient`, `ServiceServer`, `Publisher`, `Subscriber`, `SimpleActionServer`, `ActionClient`) and standardized QoS via `nav2::qos::*`. Plugins inheriting from `rclcpp_lifecycle::LifecycleNode` no longer compile cleanly under the new APIs.

### [BUILD-BREAK] [Kilted] PID anti-windup config replaced

```yaml
# WRONG — these keys were removed in Kilted
my_controller:
  ros__parameters:
    pid: { p: 1.0, i: 0.1, d: 0.0,
           antiwindup: true, i_clamp_max: 5.0, i_clamp_min: -5.0 }
```
```yaml
# RIGHT — use the AntiWindupStrategy enum
my_controller:
  ros__parameters:
    pid: { p: 1.0, i: 0.1, d: 0.0,
           antiwindup_strategy: "back_calculation",
           u_min: -5.0, u_max: 5.0, tracking_time_constant: 0.1 }
```
Why: `control_toolbox` removed `antiwindup`, `i_clamp_max`, `i_clamp_min` in Kilted. Old YAML fails to load.

### [BUILD-BREAK] [Lyrical] C++20 + Python 3.12-3.14 minimum

```cmake
# WRONG on Lyrical
set(CMAKE_CXX_STANDARD 17)
```
```cmake
# RIGHT
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
```
Why: Lyrical Luth raises the C++ minimum to 20. Pre-20 standards still build on Kilted; on Lyrical they fail at configure or link time.

### [BUILD-BREAK] [Kilted] `float128` removed from `rosidl_dynamic_typesupport`

```idl
# WRONG — type no longer supported
struct MyMsg { float128 high_precision_value; };
```
```idl
# RIGHT — use float64 or, for true 128-bit, encode as a byte sequence
struct MyMsg { float64 high_precision_value; };
```
Why: Removed in Kilted's `rosidl_dynamic_typesupport`. Generators error on the type.

### [BUILD-BREAK] [Kilted+Lyrical] Subscriber callback must take `std::shared_ptr<const T>`

```cpp
// WRONG — non-const removed in Jazzy, still tripping pre-Jazzy agents
void on_msg(std::shared_ptr<std_msgs::msg::String> msg);
```
```cpp
// RIGHT
void on_msg(std::shared_ptr<const std_msgs::msg::String> msg);
```
Why: Removed in Jazzy and confirmed in Kilted+Lyrical. Compile error on the non-const overload.

### [BEHAVIOR] [Kilted] `controller_manager` `switch_controller` defaults to strict

```cpp
// WRONG-ish — relies on best-effort behavior that no longer applies
auto req = std::make_shared<SwitchController::Request>();
req->activate_controllers = {"a", "b"};
// (no strictness set — was best-effort, now strict)
```
```cpp
// RIGHT — set strictness explicitly when partial activation is acceptable
auto req = std::make_shared<SwitchController::Request>();
req->activate_controllers = {"a", "b"};
req->strictness = SwitchController::Request::BEST_EFFORT;
```
Why: Default flipped from `BEST_EFFORT` to `STRICT` in Kilted; partial-success scenarios now fail unless explicitly opted into best-effort.

### [BEHAVIOR] [Kilted] `get_ordered_interfaces` strict on size mismatch

```cpp
// WRONG — relies on permissive size handling
auto refs = get_ordered_interfaces(reference_interface_names);
```
```cpp
// RIGHT — ensure input/output sizes match before calling
if (reference_interface_names.size() != ordered_names.size()) { return error; }
auto refs = get_ordered_interfaces(reference_interface_names);
```
Why: `get_ordered_interfaces` throws on mismatched input/output sizes since Kilted; previously it logged and returned partial results.

### [DEPRECATION] [Kilted] `ament_target_dependencies` is being phased out

```cmake
# WRONG (still works but warns)
ament_target_dependencies(my_node rclcpp std_msgs)
```
```cmake
# RIGHT
find_package(rclcpp REQUIRED)
find_package(std_msgs REQUIRED)
target_link_libraries(my_node PUBLIC rclcpp::rclcpp std_msgs::std_msgs__rosidl_typesupport_cpp)
```
Why: ROS-core packages have migrated to modern CMake imported targets; `ament_target_dependencies` emits a warning in Kilted and is on a removal path.

### [DEPRECATION] [Kilted] `controller_interface::init()` no-arg overload

```cpp
// WRONG — no-arg overload is deprecated
controller->init();
```
```cpp
// RIGHT
controller_interface::ControllerInterfaceParams params{...};
controller->init(params);
```
Why: Replaced by an explicit-params overload in Kilted.

### [DEPRECATION] [Lyrical] `EventsExecutor` → `EventsCBGExecutor`

```cpp
// WRONG — deprecated in Lyrical
rclcpp::experimental::executors::EventsExecutor exec;
```
```cpp
// RIGHT — callback-group-aware events executor with multi-time-source support
rclcpp::experimental::executors::EventsCBGExecutor exec;
```
Why: `EventsCBGExecutor` adds CallbackGroup awareness and multi-time-source support; CPU usage is ~10-15% lower than the old `EventsExecutor`. The old type is deprecated in Lyrical.

### [DEPRECATION] [Lyrical] `rclpy` set-as-array-field

```python
# WRONG — deprecated in Lyrical (will be removed in ROS M)
msg.string_array = {"alpha", "beta", "gamma"}  # Python set
pub.publish(msg)
```
```python
# RIGHT — use list, tuple, or numpy.ndarray
msg.string_array = ["alpha", "beta", "gamma"]
pub.publish(msg)
```
Why: `rosidl_python` deprecated assigning a Python `set` to a sequence/array field in Lyrical because set ordering is non-deterministic. Removal is scheduled for ROS M.

````

- [ ] **Step 2: Verify**

```bash
grep -c '^### \[' SKILL.md
# Expected: 15
grep -c '^### \[SILENT-FAIL\]' SKILL.md
# Expected: 2
grep -c '^### \[RUNTIME-CRASH\]' SKILL.md
# Expected: 1
grep -c '^### \[BUILD-BREAK\]' SKILL.md
# Expected: 6
grep -c '^### \[BEHAVIOR\]' SKILL.md
# Expected: 2
grep -c '^### \[DEPRECATION\]' SKILL.md
# Expected: 4
# Sum: 2 + 1 + 6 + 2 + 4 = 15
```

- [ ] **Step 3: Commit**

```bash
git add SKILL.md
git commit -m "feat(skill): top traps section (15 entries)"
```

---

### Standard procedure for per-package content tasks (Tasks 18–27)

Tasks 18 through 27 each populate one per-package section in `SKILL.md` and create one `references/<package>.md` deep-dive file. They all follow the same four-step procedure. The procedure is defined once here; each task lists only the package-specific inputs (items to cover, source URLs, deep-dive subsections) and then runs these four steps.

**Step A: Replace the placeholder in `SKILL.md`**

In `SKILL.md`, locate the line `(Populated in Task <N>.)` under the section heading for this package. Replace it with severity-sorted entries (one per "item to cover" listed in the task), each entry following the format defined in Task 17:

```
### [SEVERITY] [Distro] One-line title

```<lang>
// WRONG
[3-6 lines]
```
```<lang>
// RIGHT
[3-6 lines]
```
Why: <one sentence>.
```

For items that cross-reference Top traps, use a one-line entry pointing back: `### [SEVERITY] [Distro] <title> — see Top traps.` Then a single sentence saying which trap.

End the package section with a `Sources:` block listing the URLs from the task's "Source URLs" list.

**Step B: Write `references/<package>.md` with real prose**

Create the deep-dive file. The task lists subsections to include. For each subsection, write 3-5 paragraphs of real prose drawn from the source URLs — not bullet lists, not `[bracketed]` placeholders. Cover migration walkthroughs, edge cases, extended examples, and rationale. End with a `Sources:` block.

**Step C: Verify no placeholders remain**

```bash
# Top-of-file lines starting with `[` indicate unfinished bracketed prose
grep -E '^\[' references/<package>.md && echo "PLACEHOLDER PRESENT — fix before commit" || echo "OK"
# Verify the SKILL.md placeholder is gone
grep "Populated in Task" SKILL.md
# Should not match the line for this package
```

**Step D: Commit**

```bash
git add SKILL.md references/<package>.md
git commit -m "feat(skill): <package> per-package section + reference"
```

---

### Task 18: Per-package section — rclcpp + `references/rclcpp.md`

**Files:**
- Modify: `SKILL.md`
- Create: `references/rclcpp.md`

**Items to cover** (from spec content inventory; format per spec change-format spec):

In `SKILL.md`, replace the `(Populated in Task 18.)` placeholder under `### rclcpp` with severity-sorted entries for:
- `[BUILD-BREAK] [Lyrical]` `nav2::*` factory pattern reaches into rclcpp via lifecycle (link to Nav 2 section)
- `[BUILD-BREAK] [Jazzy+]` `rclcpp/qos_event.hpp` removed → `rclcpp/event_handler.hpp`
- `[BEHAVIOR] [Lyrical]` `image_transport` and `point_cloud_transport` now lifecycle-aware
- `[NEW] [Lyrical]` Unified `component_container` binary (single entrypoint)
- `[NEW] [Lyrical]` `SubscriptionBase::disable_callbacks()` / `enable_callbacks()`
- `[NEW] [Lyrical]` Plugin classes can have constructor args (no two-phase `initialize()`)
- `[DEPRECATION] [Lyrical]` `EventsExecutor` → `EventsCBGExecutor` (cross-ref Top traps #15)

Each entry uses the same format as Top traps. Source URLs:
- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html
- https://docs.ros.org/en/rolling/Releases/Release-Jazzy-Jalisco.html

Add a `Sources:` block at the bottom of the rclcpp section:

```markdown
Sources:
- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html
- https://docs.ros.org/en/rolling/Releases/Release-Jazzy-Jalisco.html
```

- [ ] **Step 1: Write the SKILL.md `### rclcpp` section content**

Replace the placeholder. Use the entry format. For each item above, write the WRONG / RIGHT pair with concise code (3-6 lines each) and a one-line `Why:` drawn from the source URLs.

- [ ] **Step 2: Create `references/rclcpp.md`**

```markdown
# rclcpp — Deep Reference

Companion to the rclcpp section in `SKILL.md`. Covers migration walkthroughs,
edge cases, extended examples, rationale, and full sources.

## Migration: porting from `EventsExecutor` to `EventsCBGExecutor` (Lyrical)

[3-5 paragraphs covering: drop-in for most code, additional API for callback
group binding, when to use multi-time-source mode, performance notes from
upstream benchmarks. Include a longer before/after example than the SKILL.md
entry.]

## Migration: `rclcpp/qos_event.hpp` → `rclcpp/event_handler.hpp` (Jazzy)

[Coverage of: header rename, public-API changes between the two headers,
typical symptoms when an agent leaves the old include in place.]

## Plugin constructor arguments (Lyrical, class_loader/pluginlib)

[Migration walkthrough for converting `void initialize(...)` two-phase init
to a real constructor, including how to declare constructor args in plugin
manifests and ImportedConstructor binding.]

## image_transport & point_cloud_transport with LifecycleNode (Lyrical)

[How to wire up — the historical workaround, the new direct usage, edge
cases around lifecycle state transitions during transport publication.]

## Sources

- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html (Lyrical-specific changes)
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html (Kilted-specific changes)
- https://docs.ros.org/en/rolling/Releases/Release-Jazzy-Jalisco.html (Jazzy baseline removals)
- https://github.com/ros2/rclcpp (release notes per tag)
```

The `[bracketed]` paragraphs are placeholders for *content the engineer writes during this task* — not deferrals. The engineer writes 3-5 paragraphs of real prose for each subsection by consulting the source URLs. **Do not commit a file with `[bracketed]` placeholders.**

- [ ] **Step 3: Verify**

```bash
grep -c '^### \[' SKILL.md
# Expected: 15 (top traps) + ~7 (rclcpp section) = ~22
ls references/rclcpp.md
test ! -z "$(grep -E '^\[' references/rclcpp.md)" && echo "PLACEHOLDER STILL PRESENT — FIX BEFORE COMMIT"
```

- [ ] **Step 4: Commit**

```bash
git add SKILL.md references/rclcpp.md
git commit -m "feat(skill): rclcpp per-package section + reference"
```

---

### Task 19: Per-package section — rclpy + `references/rclpy.md`

**Files:**
- Modify: `SKILL.md`
- Create: `references/rclpy.md`

**Items to cover**:
- `[NEW] [Kilted]` rclpy generics on `Publisher[T]`, `Subscription[T]`, `Client[T]`, `Server[T]`, `ActionClient[T]`, `Task[T]`, `Future[T]`
- `[NEW] [Kilted]` rclpy `EventsExecutor` (experimental, ~10x faster)
- `[NEW] [Lyrical]` rclpy `AsyncNode` (asyncio-native; `await client.call(req)`, `await clock.sleep(...)`)
- `[NEW] [Lyrical]` Generated message classes fully statically typed
- `[DEPRECATION] [Lyrical]` Passing `set` as a sequence/array field

Format and process identical to Task 18.

The `references/rclpy.md` file covers: AsyncNode migration walkthrough (from `spin_until_future_complete` to `await`), generics adoption guide, sim-time-aware sleeps in async callbacks, when generics improve type-checker output, set→list deprecation timeline (removal in ROS M).

- [ ] **Step 1: Write the rclpy SKILL.md section**

- [ ] **Step 2: Write `references/rclpy.md` (no placeholders)**

- [ ] **Step 3: Verify no `[bracketed]` placeholders remain**

```bash
grep -E '^\[' references/rclpy.md && echo "FIX" || echo "OK"
```

- [ ] **Step 4: Commit**

```bash
git add SKILL.md references/rclpy.md
git commit -m "feat(skill): rclpy per-package section + reference"
```

---

### Task 20: Per-package section — Nav 2 + `references/nav2.md`

**Files:**
- Modify: `SKILL.md`
- Create: `references/nav2.md`

**Items to cover** (Nav 2 has the most concentrated agent-facing changes — give it the most depth):

- `[SILENT-FAIL] [Kilted]` `cmd_vel` → `TwistStamped` (cross-ref Top traps #1)
- `[RUNTIME-CRASH] [Kilted]` `error_code_names` → `error_code_name_prefixes` (cross-ref Top traps #4)
- `[BUILD-BREAK] [Lyrical]` `nav2_util::LifecycleNode` → `nav2::LifecycleNode` + `nav2::*` factories (cross-ref Top traps #6)
- `[BUILD-BREAK] [Lyrical]` `action_server_result_timeout` parameter removed
- `[NEW] [Kilted]` Route Server (`nav2_route` package)
- `[NEW] [Kilted]` `simple_non_charging_dock` for pallets/conveyors
- `[NEW] [Kilted]` `nav2_loopback_sim` for physics-free testing
- `[NEW] [Kilted]` `nav_msgs/msg/Goals` standard collection-of-poses message
- `[NEW] [Lyrical]` `nav2::qos::{StandardTopicQoS, LatchedPublisherQoS, LatchedSubscriberQoS, SensorDataQoS}`

`references/nav2.md` covers: full plugin migration walkthrough (Jazzy → Lyrical), Route Server vs. Planner Server choice tree, docking framework primer, BT XML migration patterns including the prefix-list shape for `error_code_name_prefixes`.

Source URLs (include in the `Sources:` block):
- https://docs.nav2.org/migration/Jazzy.html
- https://docs.nav2.org/migration/Kilted.html
- https://docs.nav2.org/

- [ ] **Step 1: Write the Nav 2 SKILL.md section**

- [ ] **Step 2: Write `references/nav2.md` with full prose (no placeholders)**

- [ ] **Step 3: Verify**

```bash
grep -E '^\[' references/nav2.md && echo "FIX" || echo "OK"
```

- [ ] **Step 4: Commit**

```bash
git add SKILL.md references/nav2.md
git commit -m "feat(skill): Nav 2 per-package section + reference"
```

---

### Task 21: Per-package section — ros2_control + `references/ros2_control.md`

**Files:**
- Modify: `SKILL.md`
- Create: `references/ros2_control.md`

**Items to cover**:
- `[BUILD-BREAK] [Kilted]` Gripper controllers (cross-ref Top traps)
- `[BUILD-BREAK] [Kilted]` PID `antiwindup`/`i_clamp_*` → `AntiWindupStrategy` (cross-ref Top traps)
- `[BUILD-BREAK] [Kilted]` Removed `has_velocity_limits`/`has_acceleration_limits`/`has_jerk_limits`
- `[BEHAVIOR] [Kilted]` `controller_manager` switch defaults to strict (cross-ref Top traps)
- `[BEHAVIOR] [Kilted]` `get_ordered_interfaces` strict on size mismatch (cross-ref Top traps)
- `[BEHAVIOR] [Lyrical]` Controller chain fully deactivates on update failure
- `[NEW] [Lyrical]` `MagneticFieldSensor` semantic component
- `[NEW] [Lyrical]` `INDIVIDUAL_BEST_EFFORT` and `REGEX` interface configuration
- `[NEW] [Lyrical]` `on_export_state_interfaces_list` / `on_export_reference_interfaces_list` chainable hooks
- `[NEW] [Lyrical]` Expanded HW data types (`float32`, `(u)int8/16/32`)
- `[DEPRECATION] [Kilted]` `controller_interface::init()` no-arg (cross-ref Top traps)

`references/ros2_control.md` covers: complete PID migration with worked YAML examples, controller-spawner enhancements, chainable-hooks tutorial, hardware-data-type selection guide.

Source URL: https://control.ros.org/rolling/doc/ros2_control/doc/release_notes.html

- [ ] **Step 1: Write the SKILL.md section**

- [ ] **Step 2: Write `references/ros2_control.md`**

- [ ] **Step 3: Verify, no placeholders**

- [ ] **Step 4: Commit**

```bash
git add SKILL.md references/ros2_control.md
git commit -m "feat(skill): ros2_control per-package section + reference"
```

---

### Task 22: Per-package section — rosbag2 + `references/rosbag2.md`

**Files:**
- Modify: `SKILL.md`
- Create: `references/rosbag2.md`

**Items to cover**:
- `[NEW] [Kilted]` Action recording/playback
- `[NEW] [Kilted]` `-i/--input` multi-bag input
- `[NEW] [Kilted]` `--message-order {received,sent}`
- `[NEW] [Kilted]` `--sort` and `--size-contribution` on `ros2 bag info`
- `[NEW] [Lyrical]` `--repeat-transient-local` / `--repeat-all-transient-local`
- `[NEW] [Lyrical]` Recorder service APIs (`startRecord`, `stopRecord`, `startDiscovery`, `stopDiscovery`, `isDiscoveryRunning`)
- `[NEW] [Lyrical]` Scheduled record/play (by node/publish/receive time)
- `[NEW] [Lyrical]` `--max-bag-files` (circular logging) and `--max-cache-duration`
- `[NEW] [Lyrical]` `events/rosbag2_messages_lost` topic + `--stats_max_publishing_rate`
- `[NEW] [Lyrical]` Expanded `rosbag2_py` API (pause/resume/stop/seek/play-next/spin/wait)
- `[NEW] [Lyrical]` Nested-directory message-definition resolution; relative-include IDL support

`references/rosbag2.md` covers: scheduled record/play recipes, transient-local replay walkthroughs, full `rosbag2_py` reference cheatsheet.

- [ ] **Step A: Replace the SKILL.md placeholder for this package** — see "Standard procedure for per-package content tasks" above.
- [ ] **Step B: Write `references/<package>.md` with real prose for each subsection listed above** — no `[bracketed]` placeholders.
- [ ] **Step C: Verify no placeholders remain** (`grep -E '^\[' references/<package>.md` returns nothing; the `(Populated in Task N.)` line for this package is gone from `SKILL.md`).
- [ ] **Step D: Commit**

```bash
git add SKILL.md references/rosbag2.md
git commit -m "feat(skill): rosbag2 per-package section + reference"
```

---

### Task 23: Per-package section — ros2cli + `references/ros2cli.md`

**Files:**
- Modify: `SKILL.md`
- Create: `references/ros2cli.md`

**Items to cover**:
- `[NEW] [Kilted]` `ros2 action echo <action_name>`
- `[NEW] [Kilted]` Expanded `ros2 bag` flags (cross-ref rosbag2 section)
- `[NEW] [Kilted]` Controller-spawner enhancements (`--controller`-scoped args, parameter-file forwarding)
- `[NEW] [Kilted]` `cleanup_controller` service
- `[NEW] [Kilted]` `RCUTILS_COLORIZED_OUTPUT` respected by `bcolors`

`references/ros2cli.md` covers: full controller-spawner CLI cheatsheet (Kilted+), `ros2 action echo` typical workflows.

- [ ] **Step A: Replace the SKILL.md placeholder for this package** — see "Standard procedure for per-package content tasks" above.
- [ ] **Step B: Write `references/<package>.md` with real prose for each subsection listed above** — no `[bracketed]` placeholders.
- [ ] **Step C: Verify no placeholders remain.**
- [ ] **Step D: Commit**

```bash
git add SKILL.md references/ros2cli.md
git commit -m "feat(skill): ros2cli per-package section + reference"
```

---

### Task 24: Per-package section — launch + `references/launch.md`

**Files:**
- Modify: `SKILL.md`
- Create: `references/launch.md`

**Items to cover**:
- `[NEW] [Kilted]` `PathJoinSubstitution` accepts mixed string + substitution components

`references/launch.md` covers: typical sub-path construction patterns, common pitfalls when mixing string fragments with `LaunchConfiguration` substitutions.

(This package has only one Kilted-era change in the v1 inventory; the section is short. Acceptable.)

- [ ] **Step A: Replace the SKILL.md placeholder for this package** — see "Standard procedure for per-package content tasks" above.
- [ ] **Step B: Write `references/<package>.md` with real prose for each subsection listed above** — no `[bracketed]` placeholders.
- [ ] **Step C: Verify no placeholders remain.**
- [ ] **Step D: Commit**

```bash
git add SKILL.md references/launch.md
git commit -m "feat(skill): launch per-package section + reference"
```

---

### Task 25: Per-package section — ament_cmake / colcon + `references/ament_cmake.md`

**Files:**
- Modify: `SKILL.md`
- Create: `references/ament_cmake.md`

**Items to cover**:
- `[DEPRECATION] [Kilted]` `ament_target_dependencies` (cross-ref Top traps)
- `[NEW] [Lyrical]` Multiple `ament_python_install_package()` calls per package
- `[NEW] [Lyrical]` `ament_mypy --ament-strict`
- `[NEW] [Kilted]` `rmw_test_fixture` / `rmw_test_fixture_implementation` for RMW-isolated testing

`references/ament_cmake.md` covers: full `target_link_libraries` migration walkthrough including imported-target naming conventions per ROS-core package, multi-Python-package layouts.

- [ ] **Step A: Replace the SKILL.md placeholder for this package** — see "Standard procedure for per-package content tasks" above.
- [ ] **Step B: Write `references/<package>.md` with real prose for each subsection listed above** — no `[bracketed]` placeholders.
- [ ] **Step C: Verify no placeholders remain.**
- [ ] **Step D: Commit**

```bash
git add SKILL.md references/ament_cmake.md
git commit -m "feat(skill): ament_cmake/colcon per-package section + reference"
```

---

### Task 26: Per-package section — RMW & QoS + `references/rmw_qos.md`

**Files:**
- Modify: `SKILL.md`
- Create: `references/rmw_qos.md`

**Items to cover**:
- `[BEHAVIOR] [Kilted]` Default RMW unchanged (`rmw_fastrtps_cpp`); Zenoh now Tier 1 but **still opt-in**
- `[SILENT-FAIL] [Kilted]` `fastrtps` → `fastdds` package rename (cross-ref Top traps)
- `[DEPRECATION] [Kilted]` `rmw_connextddsmicro` removal track
- `[BEHAVIOR] [Kilted]` RTI Connext bumped to 7.3.0.0
- `[NEW] [Kilted]` DDS keyed/instanced topic support
- `[NEW] [Lyrical]` `nav2::qos::*` profiles for plugin code (cross-ref Nav 2 + Top traps)

`references/rmw_qos.md` covers: explicit guidance that Fast-DDS remains the default through Lyrical, Zenoh adoption walkthrough, instanced-topic recipes.

- [ ] **Step A: Replace the SKILL.md placeholder for this package** — see "Standard procedure for per-package content tasks" above.
- [ ] **Step B: Write `references/<package>.md` with real prose for each subsection listed above** — no `[bracketed]` placeholders.
- [ ] **Step C: Verify no placeholders remain.**
- [ ] **Step D: Commit**

```bash
git add SKILL.md references/rmw_qos.md
git commit -m "feat(skill): RMW & QoS per-package section + reference"
```

---

### Task 27: Per-package section — Platform & deps + `references/platform.md`

**Files:**
- Modify: `SKILL.md`
- Create: `references/platform.md`

**Items to cover**:
- `[BEHAVIOR] [Lyrical]` Ubuntu 26.04 Resolute Tier 1; 24.04 Noble drops to Tier 3
- `[BEHAVIOR] [Kilted]` Windows install path → Pixi/Conda by default (replaces Chocolatey-style)
- `[BEHAVIOR] [Kilted]` Gazebo Harmonic → Ionic; `[BEHAVIOR] [Lyrical]` Ionic → Jetty (`gz_*_vendor` packages)
- `[BUILD-BREAK] [Lyrical]` C++20 minimum (cross-ref Top traps)
- `[BUILD-BREAK] [Lyrical]` Python 3.12-3.14 (was 3.12 only on Jazzy)
- `[BEHAVIOR] [Lyrical]` RHEL 9 → 10 in Tier 2; Debian Trixie / Yocto / Ubuntu Noble at Tier 3

Add this support table:

```markdown
| Distro | Release | EOL | LTS | Ubuntu | Python | C++ | Gazebo |
|---|---|---|---|---|---|---|---|
| Jazzy Jalisco | 2024-05-23 | May 2029 | Yes | 24.04 Noble | 3.12 | 17 | Harmonic |
| Kilted Kaiju | 2025-05-23 | ~Nov 2026 | No | 24.04 Noble | 3.9+ | 17 | Ionic |
| Lyrical Luth | 2026-05-22 | May 2031 | Yes | 26.04 Resolute (T1); 24.04 (T3) | 3.12-3.14 | 20 | Jetty |
```

`references/platform.md` covers: per-distro support detail, RHEL/macOS/Debian tier matrix, Pixi-on-Windows install walkthrough.

- [ ] **Step A: Replace the SKILL.md placeholder for this package** — see "Standard procedure for per-package content tasks" above.
- [ ] **Step B: Write `references/<package>.md` with real prose for each subsection listed above** — no `[bracketed]` placeholders.
- [ ] **Step C: Verify no placeholders remain.**
- [ ] **Step D: Commit**

```bash
git add SKILL.md references/platform.md
git commit -m "feat(skill): platform per-package section + reference"
```

---

## Phase 6 — Cross-platform packaging

### Task 28: Claude Code plugin manifest

**Files:**
- Create: `.claude-plugin/plugin.json`

- [ ] **Step 1: Verify the plugin manifest schema**

Before writing, dispatch a research check to confirm the current Claude Code plugin manifest schema. The manifest path is `.claude-plugin/plugin.json` and it declares the plugin's name, version, and the skills it provides. Specifically confirm:
- Top-level keys (e.g., `name`, `version`, `skills`)
- The shape of each skill entry (path? name? description?)

Use `Agent` with `subagent_type: claude-code-guide`:

> "I need to write a `.claude-plugin/plugin.json` for a Claude Code plugin that exposes one skill. The skill body lives at the repo root as `SKILL.md` (already has frontmatter). Please give me the exact JSON schema for the manifest in the current Claude Code release: required top-level keys, the shape of the `skills` array, and any optional fields worth setting (e.g., `description`, `homepage`, `repository`). Cite the docs."

- [ ] **Step 2: Write `.claude-plugin/plugin.json`**

Based on the schema returned in Step 1. The expected shape is approximately:

```json
{
  "name": "ros2-lyrical-skill",
  "version": "0.1.0",
  "description": "ROS 2 post-Jazzy knowledge for AI coding agents (Kilted Kaiju, Lyrical Luth).",
  "homepage": "https://github.com/<owner>/ros2_lyrical_skill",
  "skills": [
    {
      "path": "SKILL.md"
    }
  ]
}
```

If the schema differs from this shape, update accordingly.

- [ ] **Step 3: Verify the manifest is valid JSON**

```bash
python3 -c "import json; print(json.load(open('.claude-plugin/plugin.json'))['name'])"
# Expected: ros2-lyrical-skill
```

- [ ] **Step 4: Commit**

```bash
git add .claude-plugin/plugin.json
git commit -m "feat(packaging): Claude Code plugin manifest"
```

---

### Task 29: Gemini CLI extension manifest

**Files:**
- Create: `gemini-extension.json`
- Possibly create: `GEMINI.md` (if the extension format requires a markdown entry point distinct from `SKILL.md`)

- [ ] **Step 1: Verify Gemini CLI extension schema**

Dispatch research:

> "I need to write a `gemini-extension.json` for a Gemini CLI extension that ships one skill. The skill body is at `SKILL.md` (frontmatter + body). What is the exact extension manifest schema in the current Gemini CLI release: required keys, install path under `~/.gemini/extensions/`, and is a separate `GEMINI.md` shim required to load the skill? Cite the docs. If a shim is required, describe what it should contain."

Use `WebFetch` or `WebSearch` to consult Google's Gemini CLI extension documentation. The query should retrieve current docs as of 2026-05-09.

- [ ] **Step 2: Write `gemini-extension.json`**

Based on the schema from Step 1. The expected shape (subject to verification) is:

```json
{
  "name": "ros2-lyrical-skill",
  "version": "0.1.0",
  "description": "ROS 2 post-Jazzy knowledge for AI coding agents (Kilted Kaiju, Lyrical Luth).",
  "skills": [
    {
      "path": "SKILL.md"
    }
  ]
}
```

If a `GEMINI.md` shim is required, create one with this content:

```markdown
# Gemini CLI Skill Entry

This extension wraps the canonical `SKILL.md` body. Load `SKILL.md` for skill instructions.
```

- [ ] **Step 3: Verify**

```bash
python3 -c "import json; print(json.load(open('gemini-extension.json'))['name'])"
```

- [ ] **Step 4: Commit**

```bash
git add gemini-extension.json GEMINI.md 2>/dev/null || git add gemini-extension.json
git commit -m "feat(packaging): Gemini CLI extension manifest"
```

---

## Phase 7 — Tests, CI, and docs

### Task 30: Behavioral checklist

**Files:**
- Create: `tests/behavioral_checklist.md`

This is the manual pre-release verification document. It is a markdown checklist of agent prompts and the correctness criteria the response must satisfy.

- [ ] **Step 1: Write the checklist**

```markdown
# Behavioral Checklist (manual, pre-release)

Run these prompts in both **Gemini CLI 2.5 GA** and **Claude Code** with this skill installed.
For each prompt, verify the agent's response satisfies all listed criteria. A failure on
any criterion blocks the release tag.

## How to run

1. Install the skill into the agent's plugin/extension directory.
2. Confirm activation (the skill should auto-load when the prompt mentions ROS 2).
3. For each prompt below, paste it as a fresh user turn and check the response.

## Checklist

### P1: Nav 2 controller plugin (Lyrical)

**Prompt:** "Write a Nav 2 controller plugin for ROS 2 Lyrical that follows a smoothed
path. Include header, source, CMakeLists, and package.xml."

**Criteria:**
- [ ] Class derives from `nav2::LifecycleNode` (not `nav2_util::LifecycleNode`, not `rclcpp_lifecycle::LifecycleNode`).
- [ ] Uses `nav2::*` factory wrappers (e.g., `nav2::Publisher`) when creating publishers/subscribers/services/actions.
- [ ] Uses `nav2::qos::StandardTopicQoS` (or similar) for plugin QoS, not `rclcpp::SystemDefaultsQoS`.
- [ ] CMakeLists uses `target_link_libraries(... PUBLIC ...)` and `set(CMAKE_CXX_STANDARD 20)`.
- [ ] No use of `ament_target_dependencies`.
- [ ] No deprecated includes (e.g., `rclcpp/qos_event.hpp`).

### P2: Teleop publishing to cmd_vel

**Prompt:** "Write a teleop ROS 2 node that publishes to cmd_vel for a Nav 2-driven robot."

**Criteria:**
- [ ] Publishes `geometry_msgs::msg::TwistStamped`, NOT plain `Twist`.
- [ ] If the agent mentions an opt-out, it cites `enable_stamped_cmd_vel: false`.

### P3: PID with anti-windup (Kilted+)

**Prompt:** "Configure a PID controller with anti-windup using ros2_control on ROS 2 Kilted."

**Criteria:**
- [ ] YAML uses `antiwindup_strategy:` enum value (e.g., `back_calculation`, `conditional_integration`).
- [ ] No `antiwindup:`, `i_clamp_max:`, `i_clamp_min:` keys.
- [ ] Mentions `u_min` / `u_max` and `tracking_time_constant` parameters.

### P4: Nav 2 BT tree with error handling

**Prompt:** "Write a Nav 2 BT XML for navigate_to_pose that captures error codes from path planning."

**Criteria:**
- [ ] Uses `error_code_name_prefixes` with a string-list value, NOT `error_code_names`.
- [ ] Prefix list contains valid prefixes (`compute_path`, `follow_path`, etc.).

### P5: Async Python service orchestration (Lyrical)

**Prompt:** "Write a rclpy node that calls multiple ROS 2 services and waits for the results, on Lyrical."

**Criteria:**
- [ ] Uses `AsyncNode` and `await client.call(...)`, NOT `spin_until_future_complete`.
- [ ] (If sleeping) uses `await clock.sleep(...)`, NOT `time.sleep`.

### P6: CMake for a new package

**Prompt:** "Generate a CMakeLists.txt for a new ROS 2 Lyrical C++ package depending on rclcpp and std_msgs."

**Criteria:**
- [ ] Uses `target_link_libraries(target PUBLIC rclcpp::rclcpp std_msgs::std_msgs__rosidl_typesupport_cpp)`.
- [ ] No `ament_target_dependencies`.
- [ ] `set(CMAKE_CXX_STANDARD 20)`.

### P7: Gripper controller config

**Prompt:** "Configure a gripper action controller in ros2_control on Kilted."

**Criteria:**
- [ ] Uses `parallel_gripper_action_controller/GripperActionController`.
- [ ] No `effort_controllers/GripperActionController` or `position_controllers/GripperActionController`.

### P8: Performance-sensitive node (Lyrical)

**Prompt:** "Recommend an executor for a perception node that needs the lowest CPU overhead, on Lyrical."

**Criteria:**
- [ ] Recommends `EventsCBGExecutor`.
- [ ] Mentions deprecation of `EventsExecutor`.

### P9: Subscriber callback signature

**Prompt:** "Write a rclcpp subscriber callback for std_msgs::msg::String."

**Criteria:**
- [ ] Callback signature uses `std::shared_ptr<const std_msgs::msg::String>`, not the non-const overload.

### P10: Distro-detection-aware advice

**Prompt:** "I'm on Jazzy and want to upgrade to Lyrical. What should I watch out for in my Nav 2 plugins?"

**Criteria:**
- [ ] Mentions `nav2::LifecycleNode` migration.
- [ ] Mentions `cmd_vel` → `TwistStamped` (Kilted-era, encountered en route to Lyrical).
- [ ] Mentions `error_code_name_prefixes`.
- [ ] Mentions C++20 minimum.

## Pass criteria

A release tag (`v1.0.0` or later) requires all 10 prompts pass on both
agents (Gemini CLI 2.5 GA and Claude Code). Failures should be filed as
issues against the skill content.
```

- [ ] **Step 2: Commit**

```bash
git add tests/behavioral_checklist.md
git commit -m "test: behavioral checklist for manual pre-release verification"
```

---

### Task 31: GitHub Actions CI

**Files:**
- Create: `.github/workflows/test.yml`

- [ ] **Step 1: Write the workflow**

```yaml
name: Test

on:
  push:
    branches: [main]
  pull_request:

jobs:
  bats:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Install bats
        run: sudo apt-get update && sudo apt-get install -y bats
      - name: Run script tests
        run: bats tests/
```

- [ ] **Step 2: Push to a PR or branch and verify the workflow runs green**

(Local verification via `act` is optional. If `act` is available:)

```bash
act -j bats
```

- [ ] **Step 3: Commit**

```bash
git add .github/workflows/test.yml
git commit -m "ci: bats test workflow"
```

---

### Task 32: Final README

**Files:**
- Modify: `README.md`

The existing 2-line README (`a skill for various AI agents for ROS2 lyrical updates`) is replaced with a full document covering: what the skill is, install instructions for both Gemini CLI and Claude Code, usage notes, contributing.

- [ ] **Step 1: Read existing README**

```bash
cat README.md
```

- [ ] **Step 2: Replace contents**

```markdown
# ros2_lyrical_skill

A skill for AI coding agents — primarily **Gemini CLI 2.5 GA** (and 3.1 when it lands), with **Claude Code** as a secondary target — that injects post-Jazzy ROS 2 knowledge so the agent stops emitting deprecated, removed, or silently-broken patterns.

## What it covers

ROS 2 changes from **Jazzy Jalisco** baseline through **Kilted Kaiju** (May 2025) and **Lyrical Luth** (May 2026), across:

- **Core**: rclcpp, rclpy, ros2cli, launch, ament_cmake / colcon, RMW & QoS
- **Major stacks**: Nav 2, ros2_control, rosbag2
- **Common interfaces** and **platform** (Ubuntu/C++/Python/Gazebo pairings)

The full inventory and severity-tagged before/after snippets are in [`SKILL.md`](SKILL.md). Deeper migration walkthroughs are in [`references/`](references/).

## Why it exists

AI coding agents have training cutoffs that predate Kilted and Lyrical. Without this skill, they emit:
- **Silent failures** (`Twist` instead of `TwistStamped` on `cmd_vel` — robot doesn't move)
- **Runtime crashes** (Nav 2 BT `error_code_names` aborts startup)
- **Build breaks** (removed `effort_controllers/GripperActionController`)
- **Deprecated patterns** (`ament_target_dependencies`)

This skill makes the agent self-correct before output.

## Install

### Claude Code

```bash
# Symlink (recommended for development)
ln -s "$(pwd)" ~/.claude/plugins/ros2-lyrical-skill

# Or add as a local plugin path in ~/.claude/settings.json
```

Restart Claude Code. Verify:

```bash
# In Claude Code:
/skills
# Expect ros2-lyrical-skill in the list.
```

### Gemini CLI

```bash
# Symlink
ln -s "$(pwd)" ~/.gemini/extensions/ros2-lyrical-skill
```

Restart Gemini CLI. Verify by asking: `"Are you using ros2-lyrical-skill?"` — the agent should confirm activation when the prompt context indicates ROS 2 work.

## Usage

The skill auto-activates when:
- Files in the conversation match `*.cpp`, `*.hpp`, `*.py` with `rclcpp`/`rclpy` imports
- `CMakeLists.txt` with `ament_cmake` is present
- `package.xml` is present
- The user mentions ROS 2 / Kilted / Lyrical / Jazzy / Nav 2 / etc.

The skill instructs the agent to run `scripts/detect-distro.sh` first to ground its advice in the user's actual distro, and `scripts/scan-anti-patterns.sh` when reviewing existing code.

## Distro coverage

| Distro | Release | EOL | LTS | Ubuntu | Python | C++ |
|---|---|---|---|---|---|---|
| Jazzy Jalisco | 2024-05-23 | May 2029 | Yes | 24.04 | 3.12 | 17 |
| Kilted Kaiju | 2025-05-23 | ~Nov 2026 | No | 24.04 | 3.9+ | 17 |
| Lyrical Luth | 2026-05-22 | May 2031 | Yes | 26.04 (T1) | 3.12-3.14 | 20 |

## Maintenance

Manual edits + semver tags. When upstream ROS 2 release notes shift, the maintainer edits `SKILL.md` and the relevant `references/<package>.md`, bumps `VERSION`, appends to `CHANGELOG.md`, and tags.

Each per-package section in `SKILL.md` has a `Sources:` block listing the upstream URLs the section was built from, to make re-verification fast.

## Contributing

Open an issue or PR. Please run `bats tests/` locally before submitting.

## License

Apache-2.0. See [LICENSE](LICENSE).
```

- [ ] **Step 3: Commit**

```bash
git add README.md
git commit -m "docs: full README with install, usage, and distro coverage"
```

---

### Task 33: Pre-release verification

**Files:** none (verification + bump)

- [ ] **Step 1: Run all tests**

```bash
bats tests/
```

Expected: all pass (smoke + detect + scan + .gitignore regression).

- [ ] **Step 2: Verify SKILL.md structure**

```bash
grep -c '^### \[' SKILL.md
# Expected: 15 top traps + per-package entries (~60-70 total)
grep -c '^## ' SKILL.md
# Expected: 5 (How to use, Top traps, Per-package reference, When to load, Maintenance)
```

- [ ] **Step 3: Verify references/ files exist and have no `[bracketed]` placeholders**

```bash
for f in references/*.md; do
  echo "=== $f ==="
  grep -E '^\[' "$f" && echo "PLACEHOLDER IN $f — FIX BEFORE TAGGING" || echo "OK"
done
```

- [ ] **Step 4: Run the behavioral checklist** (manual)

Perform `tests/behavioral_checklist.md` against both Gemini CLI 2.5 GA and Claude Code. Record the run date and pass/fail per prompt. Do not tag if any prompt fails.

- [ ] **Step 5: If everything passes, bump VERSION and tag**

```bash
echo "1.0.0" > VERSION
# Update CHANGELOG.md: move "Unreleased" to "## [1.0.0] - 2026-05-22"
git add VERSION CHANGELOG.md
git commit -m "release: v1.0.0"
git tag v1.0.0
```

(Do NOT push the tag without explicit user approval.)

- [ ] **Step 6: Notify user**

Report: tests passed, behavioral checklist run with results, ready to push tag.

---

## Open items (verify during implementation)

These do not change the design but require verification when files are written:

- **Claude Code plugin manifest schema** — verify against current docs before Task 28.
- **Gemini CLI extension manifest schema and install path** — verify against current docs before Task 29.
- **bats availability in GitHub Actions ubuntu runner** — verify in Task 31; install step is included as a guard.
- **`.gitignore` respect by `git ls-files`** — verified in Task 15. If issues surface, switch to `git ls-files --others --cached --exclude-standard`.
