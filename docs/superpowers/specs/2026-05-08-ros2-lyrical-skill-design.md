# ROS 2 Lyrical Skill — Design

**Date**: 2026-05-08
**Status**: Spec, pending implementation plan
**Owner**: king.seth@gmail.com

## Problem

AI coding agents — primarily Gemini CLI 2.5 GA (and 3.1 when it lands), with Claude Code as a secondary target — have training cutoffs that predate ROS 2 **Kilted Kaiju** (released 2025-05-23) and **Lyrical Luth** (releasing 2026-05-22). When asked to help with ROS 2 code, these agents emit advice that is silently wrong, removed, deprecated, or superseded by newer best practices.

Concrete failure modes observed in upstream notes and migration guides:

- **Silent failure**: agent writes `geometry_msgs/Twist` on `cmd_vel`; under default Nav 2 (Kilted+) the topic type is `TwistStamped` — the robot does not move, no error fires.
- **Runtime crash**: agent writes Nav 2 BT XML with `error_code_names`; that param was renamed to `error_code_name_prefixes`, startup aborts.
- **Build break**: agent suggests `effort_controllers/GripperActionController`; that controller was removed in Kilted in favor of `parallel_gripper_action_controller/GripperActionController`.
- **Deprecation warnings**: agent writes `ament_target_dependencies(...)` in CMake; the modern idiom is `target_link_libraries(target PUBLIC rclcpp::rclcpp ...)`.
- **Wrong base class**: agent writes Nav 2 plugins inheriting from `rclcpp_lifecycle::LifecycleNode`; in Lyrical, plugins must derive from `nav2::LifecycleNode` and use `nav2::*` factory wrappers.

The skill's job is to inject post-Jazzy ROS 2 knowledge so the agent corrects its own output before emitting it.

## Goals

1. Cover ROS 2 changes from **Jazzy Jalisco** baseline through **Kilted Kaiju** and **Lyrical Luth** in a single skill.
2. Activate automatically on any ROS 2 work — the agent should not need to be reminded the skill exists.
3. Surface **silent failures first**, **build breaks second**, **deprecations last**. Severity is the primary sort dimension within the top-traps section.
4. Ship as a single repo that produces both a **Gemini CLI extension** and a **Claude Code plugin** from the same canonical `SKILL.md`.
5. Include lightweight detection scripts so the agent grounds its advice in the user's actual distro and codebase, not abstract guidance.
6. Stay maintainable by a single human owner — manual edits, semver tags, no generation pipeline in v1.

## Non-goals

- Not a ROS 2 tutorial. The skill assumes the agent already knows pre-Jazzy ROS 2 fundamentals and only patches its post-Jazzy knowledge.
- Not a code linter or fixer. `scan-anti-patterns.sh` reports findings; it does not modify user code.
- Not a runtime ROS 2 node. The skill is consumed at agent-prompt time, not on a robot.
- Not auto-updating. No network calls, no scheduled scrapes of release notes in v1.
- Not a replacement for upstream migration guides — links out to them, does not duplicate them in full.
- No MoveIt 2-specific coverage in v1 (links out to MoveIt's per-package changelog).

## Target users and agents

- **Primary agent**: Gemini CLI 2.5 GA, eventually 3.1.
- **Secondary agent**: Claude Code (any current version).
- **Primary user**: ROS 2 developers using one of the above agents to write or review ROS 2 code, especially those upgrading from Jazzy to Kilted or Lyrical.
- **Secondary user**: skill maintainers (initially the repo owner) updating content as new releases ship.

## Coverage scope

Core + major stacks. v1 ships changes for:

- **Core**: rclcpp, rclpy, ros2cli, launch, ament_cmake / colcon, RMW & QoS layer.
- **Major stacks**: Nav 2, ros2_control, rosbag2.
- **Common interfaces**: `nav_msgs/Goals`, `sensor_msgs` pixel-format additions.
- **Platform**: Ubuntu / C++ / Python / Gazebo pairings per distro, RMW vendor matrix.

Deferred to later versions: MoveIt 2 specifics, perception_pcl, SLAM Toolbox, image_pipeline beyond `image_transport` lifecycle support.

## Distro structure

**Unified "since Jazzy"**. Single `SKILL.md` body. Each change is tagged with the distro it landed in: `[Kilted]`, `[Lyrical]`, or `[Kilted+Lyrical]` for items that span both. Agents on Jazzy read the skill as a forward diff; agents on Kilted skip Lyrical-only items naturally; agents on Lyrical get the full set. No per-distro skill variants, no auto-detection branching inside the skill body — distro detection happens via `scripts/detect-distro.sh` and informs the agent which tags are relevant.

## Change format

Every change entry uses this exact shape so the agent learns to scan it:

````
### [SEVERITY] [Distro] One-line title naming the API or idiom

```<lang>
// WRONG
[3-6 lines of pre-change code]
```
```<lang>
// RIGHT
[3-6 lines of post-change code]
```
Why: <one sentence — the reason or the failure mode>.
````

**Severity ladder** (highest priority first):

1. `[SILENT-FAIL]` — code runs but does not do what was asked.
2. `[RUNTIME-CRASH]` — code aborts at startup or first invocation.
3. `[BUILD-BREAK]` — code does not compile or import.
4. `[BEHAVIOR]` — code works, produces different results than the prior release.
5. `[DEPRECATION]` — code works, emits warning, will be removed.

## Architecture

### Repo layout

```
ros2_lyrical_skill/
├── README.md                    # what the skill is, install paths for both platforms
├── LICENSE
├── VERSION                      # semver, single source of truth for both manifests
├── CHANGELOG.md                 # human-curated, one section per tag
├── SKILL.md                     # canonical skill body
├── references/
│   ├── rclcpp.md
│   ├── rclpy.md
│   ├── nav2.md
│   ├── ros2_control.md
│   ├── rosbag2.md
│   ├── ros2cli.md
│   ├── launch.md
│   ├── ament_cmake.md
│   ├── rmw_qos.md
│   └── platform.md
├── scripts/
│   ├── detect-distro.sh
│   └── scan-anti-patterns.sh
├── .claude-plugin/
│   └── plugin.json              # Claude Code plugin manifest
├── gemini-extension.json        # Gemini CLI extension manifest
└── tests/
    ├── fixtures/                # tiny ROS 2 packages with intentional anti-patterns
    ├── test_scan.bats           # bats-core tests for scan-anti-patterns.sh
    ├── test_detect.bats         # bats-core tests for detect-distro.sh
    └── behavioral_checklist.md  # manual pre-release agent-prompt checklist
```

### Single-source principle

`SKILL.md` is the canonical body. Both platform manifests point at it; neither duplicates content. If Gemini CLI's extension format requires a `GEMINI.md` entrypoint, that file is a thin pointer that loads `SKILL.md` (the exact mechanism is verified during implementation against the current Gemini extension docs; layout and scope do not change).

### `SKILL.md` body structure

1. **Frontmatter** (`name`, `description`). The description matches a wide trigger surface: any C++/Python file with rclcpp/rclpy, CMakeLists with ament_cmake, package.xml, launch.py, Nav 2 / ros2_control config, or any user mention of ROS 2 / Kilted / Lyrical / Jazzy / Nav 2.
2. **Title + scope statement** (one paragraph): "Changes since ROS 2 Jazzy through Kilted and Lyrical."
3. **How to use this skill** (workflow, ~10 lines): instructs the agent to (a) run `scripts/detect-distro.sh` first, (b) skim "Top traps" before suggesting any ROS 2 code, (c) read the relevant per-package section before editing code in that package, (d) load `references/<package>.md` for deep edge cases.
4. **Top traps** (15 entries, severity-sorted): the highest-impact stale-knowledge items. Worked example for entry 1 below; v1 entries listed in "Content inventory."
5. **Per-package reference**: rclcpp, rclpy, Nav 2, ros2_control, rosbag2, ros2cli, launch, ament_cmake / colcon, RMW & QoS, Platform & deps. Each section severity-sorts its changes.
6. **When to load `references/<package>.md`** table: situation-to-file map.
7. **Maintenance metadata**: skill version (read from VERSION), covered-distros range, last-verified date, links to upstream sources.

#### What `references/<package>.md` files contain

Each per-package reference file holds material that does not justify the main `SKILL.md`'s always-loaded cost but is valuable when the agent is working in that package. Specifically:

- **Migration walkthroughs** for multi-step changes (e.g., porting an existing Nav 2 controller plugin to `nav2::LifecycleNode` + `nav2::*` factories + `nav2::qos::*`).
- **Edge cases and gotchas** that did not fit the one-line "Why" of a top-level entry (e.g., when `enable_stamped_cmd_vel: false` is the right choice, mixed-distro coexistence quirks).
- **Extended before/after examples** for changes whose 6-line `SKILL.md` snippet is necessarily abbreviated.
- **Rationale and upstream context** — why the maintainers made a change, links to relevant ROS Discourse threads, REPs, and PRs.
- **Sources** for that package's changes, more detailed than the `Sources:` block in the corresponding `SKILL.md` section.

The agent loads a reference file only when the "When to load `references/<package>.md`" table indicates the current task warrants it.

#### Worked example for "Top traps" entry 1

```markdown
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
```

### Detection scripts

Both scripts are POSIX bash, no dependencies beyond grep/sed/find/git. They produce stdout the agent reads directly. Both exit `0` always; the agent reads stdout to interpret the result.

#### `scripts/detect-distro.sh`

**Goal**: identify which ROS 2 distro is in play, with a confidence level.

**Resolution priority** (first hit wins):

1. `$ROS_DISTRO` env var — `confidence=high`, `source=env`.
2. `package.xml` files in CWD/subdirs with `<depend ros_distro="...">` or buildtool/build_export rosdistro hints — `confidence=high`, `source=package_xml`.
3. `/opt/ros/<distro>/setup.bash` directories — `confidence=medium`, `source=opt_ros`. If multiple are installed, primary is the most recent (alpha-greatest), and the rest are listed in `also_installed=`.
4. `colcon.meta` or workspace markers pinning a distro — `confidence=medium`, `source=colcon`.
5. Repo name or `package.xml` `<description>` mentioning a distro by name — `confidence=low`, `source=heuristic`.

**Output format** (single line):

```
distro=<jazzy|kilted|lyrical|rolling|unknown> source=<env|package_xml|opt_ros|colcon|heuristic> confidence=<high|medium|low> [also_installed=<comma_list>]
```

If nothing resolves, prints `distro=unknown source=none confidence=low`.

#### `scripts/scan-anti-patterns.sh`

**Goal**: grep the user's repo for known stale idioms; report findings with location and the relevant skill section.

**v1 pattern set**:

| Pattern ID | Match | Files | Severity |
|---|---|---|---|
| `twist-on-cmd-vel` | `geometry_msgs/[mM]sg/Twist` near `cmd_vel` | `*.cpp *.hpp *.py *.launch.py` | SILENT-FAIL |
| `error-code-names-bt` | `error_code_names:` in BT/YAML | `*.xml *.yaml` | RUNTIME-CRASH |
| `gripper-effort` | `effort_controllers/GripperActionController` | `*.yaml *.xml` | BUILD-BREAK |
| `gripper-position` | `position_controllers/GripperActionController` | `*.yaml *.xml` | BUILD-BREAK |
| `nav2-util-lifecycle` | `nav2_util::LifecycleNode` | `*.cpp *.hpp` | BUILD-BREAK |
| `nav2-rclcpp-lifecycle` | `rclcpp_lifecycle::LifecycleNode` inside `nav2_*` packages | `*.cpp *.hpp` | BUILD-BREAK |
| `pid-antiwindup-old` | `antiwindup:` / `i_clamp_max:` / `i_clamp_min:` | `*.yaml` | BUILD-BREAK |
| `ament-target-deps` | `ament_target_dependencies\s*\(` | `CMakeLists.txt` | DEPRECATION |
| `find-package-fastrtps` | `find_package\(\s*fastrtps` | `CMakeLists.txt` | SILENT-FAIL |
| `events-executor-old` | `EventsExecutor` (excluding `EventsCBGExecutor`) | `*.cpp *.hpp` | DEPRECATION |
| `rclcpp-qos-event-header` | `rclcpp/qos_event.hpp` | `*.cpp *.hpp` | BUILD-BREAK |
| `subscriber-non-const` | `void cb\(std::shared_ptr<.*>` (non-const) | `*.cpp *.hpp` | BUILD-BREAK |
| `cpp-pre20-on-lyrical` | `CMAKE_CXX_STANDARD\s+(14\|17)` in a Lyrical-targeted package | `CMakeLists.txt` | BUILD-BREAK |

**Output format** (one finding per line):

```
<file>:<line> [SEVERITY] <pattern_id> — <one-line description> (see: <skill_section>)
```

If no findings, prints `no_findings`.

**Scoping**: scans CWD recursively, respects `.gitignore` via `git ls-files` when in a git repo, falls back to `find` with excludes for `build/`, `install/`, `log/` otherwise.

### How the agent invokes the scripts

The skill body's "How to use this skill" section instructs the agent to run `scripts/detect-distro.sh` once at the start of any ROS 2 task and `scripts/scan-anti-patterns.sh` when reviewing existing code or before suggesting changes. Scripts are not auto-run by the host platform; the skill body is what causes the agent to invoke them.

## Cross-platform packaging

The same `SKILL.md` body is consumed by both targets.

### Gemini CLI extension (`gemini-extension.json`)

Manifest at repo root. Declares the extension's name, version (read from VERSION), and the skill entry point (`SKILL.md`). Exact field names and any required `GEMINI.md` shim are confirmed against current Gemini extension docs at implementation time. The user installs by symlinking or copying the repo into `~/.gemini/extensions/<name>/` (path also confirmed at implementation time).

### Claude Code plugin (`.claude-plugin/plugin.json`)

Manifest under `.claude-plugin/`. Declares one skill named `ros2-lyrical-skill` whose path is `SKILL.md`. The user installs by symlinking the repo into `~/.claude/plugins/` or by adding it as a local plugin path in their settings.

### Install paths in README

The `README.md` documents both install paths plus a one-line verification command per platform.

## Content inventory (v1)

### Top traps (15 items, severity-sorted)

1. `[SILENT-FAIL] [Kilted]` Nav 2 `cmd_vel` → `TwistStamped`
2. `[RUNTIME-CRASH] [Kilted]` Nav 2 BT `error_code_names` → `error_code_name_prefixes`
3. `[BUILD-BREAK] [Kilted]` Gripper controllers → `parallel_gripper_action_controller/GripperActionController`
4. `[BUILD-BREAK] [Lyrical]` Nav 2 plugins → `nav2::LifecycleNode` + `nav2::*` factories + `nav2::qos::*`
5. `[BUILD-BREAK] [Kilted]` PID `antiwindup` / `i_clamp_*` → `AntiWindupStrategy` enum
6. `[DEPRECATION] [Kilted]` `ament_target_dependencies` → `target_link_libraries(... PUBLIC rclcpp::rclcpp)`
7. `[BEHAVIOR] [Kilted]` `controller_manager` switch defaults to strict
8. `[DEPRECATION] [Lyrical]` `EventsExecutor` → `EventsCBGExecutor`
9. `[DEPRECATION] [Lyrical]` `rclpy` set-as-array-field
10. `[BUILD-BREAK] [Lyrical]` C++20 + Python 3.12-3.14 minimum
11. `[SILENT-FAIL] [Kilted]` `fastrtps` → `fastdds` package rename (find_package)
12. `[DEPRECATION] [Kilted]` `controller_interface::init()` no-arg
13. `[BEHAVIOR] [Kilted]` `get_ordered_interfaces` strict on size mismatch
14. `[BUILD-BREAK] [Kilted]` `float128` removed from `rosidl_dynamic_typesupport`
15. `[BUILD-BREAK] [Kilted+Lyrical]` rclcpp callback signature must be `std::shared_ptr<const T>`

### Per-package coverage (v1)

- **rclcpp**: `EventsCBGExecutor`, unified `component_container`, `disable_callbacks`/`enable_callbacks`, plugin constructor args (no more two-phase `initialize`), `qos_event.hpp` removal, callback const signature, `image_transport`/`point_cloud_transport` lifecycle support.
- **rclpy**: `AsyncNode` (experimental, asyncio-native), generics on `Publisher`/`Subscription`/`Client`/`Server`/`ActionClient`/`Task`/`Future`, full static typing of generated message classes, `EventsExecutor` (experimental), `set` → `list`/`tuple`/`numpy.ndarray` deprecation.
- **Nav 2**: `TwistStamped` default on `cmd_vel`, `nav2::LifecycleNode` and `nav2::{ServiceClient, ServiceServer, Publisher, Subscriber, SimpleActionServer, ActionClient}` factory wrappers, `nav2::qos::{StandardTopicQoS, LatchedPublisherQoS, LatchedSubscriberQoS, SensorDataQoS}`, `error_code_name_prefixes`, removed `action_server_result_timeout`, Route Server, `simple_non_charging_dock`, `nav2_loopback_sim`, `nav_msgs/Goals`.
- **ros2_control**: gripper controller migration, `AntiWindupStrategy`, removed `has_velocity_limits`/`has_acceleration_limits`/`has_jerk_limits`, `MagneticFieldSensor` semantic component, `INDIVIDUAL_BEST_EFFORT` and `REGEX` interface configuration, `on_export_state_interfaces_list`/`on_export_reference_interfaces_list` chainable hooks, expanded HW data types, `controller_interface::init()` deprecation, strict-default `switch_controller`, fully deactivating chain on update failure.
- **rosbag2**: action recording/playback, `-i/--input` multi-bag input, `--message-order {received,sent}`, `--repeat-transient-local`/`--repeat-all-transient-local`, recorder service APIs, scheduled record/play, `--max-bag-files` (circular), `--max-cache-duration`, `events/rosbag2_messages_lost` topic, expanded `rosbag2_py` (pause/resume/stop/seek/play-next/spin/wait), nested-directory message-definition resolution, relative-include IDL support.
- **ros2cli**: `ros2 action echo`, expanded `ros2 bag` flags (`--sort`, `--size-contribution`, `--log-level`, progress bar), controller-spawner enhancements (`--controller`-scoped args, parameter-file forwarding).
- **launch**: `PathJoinSubstitution` mixed string + substitution components.
- **ament_cmake / colcon**: `target_link_libraries(target PUBLIC rclcpp::rclcpp ...)` migration, multiple `ament_python_install_package()` per package, `ament_mypy --ament-strict`, `rmw_test_fixture` / `rmw_test_fixture_implementation`.
- **RMW & QoS**: `rmw_zenoh_cpp` Tier 1 (still opt-in; Fast-DDS remains default), `rmw_connextddsmicro` removal track, `fastrtps` → `fastdds` package rename, RTI Connext bumped to 7.3.0.0, default Nav 2 plugin QoS via `nav2::qos::*`.
- **Platform**: Jazzy 24.04 / Kilted 24.04 / Lyrical 26.04 (Tier 1) with 24.04 dropping to Tier 3 in Lyrical; Gazebo Harmonic → Ionic → Jetty pairings; C++17 → C++20 in Lyrical; Python 3.12 → 3.12-3.14; Pixi/Conda for Windows in Kilted+; RHEL 9 → 10.

### Out of scope for v1

- MoveIt 2-specific changes — link out to MoveIt's per-package changelog.
- `launch_ros` 2022 PEP8 rename (`RosTimer` → `ROSTimer`, etc.) — pre-Kilted, not in scope.
- Anything from the joke "REP-2026-04 Lyrical Enforcement" Discourse thread.

## Maintenance and versioning

- **VERSION** file holds semver. v1.0.0 ships at Lyrical Luth GA (2026-05-22). Pre-GA the repo ships 0.x.
- **CHANGELOG.md** is human-curated; one section per tag.
- **Update workflow**: when ROS Discourse or release notes shift, the owner edits `SKILL.md` and the relevant `references/<package>.md`, bumps VERSION, appends to CHANGELOG, tags. Both Gemini extension and Claude plugin manifests read VERSION.
- **Source citations**: each per-package section in `SKILL.md` ends with a `Sources:` block listing the upstream URLs the section was built from, so the next maintainer can re-verify when the M release ships.
- **Distribution**: tags drive releases. Optional later: a GitHub Actions workflow that publishes to plugin/extension registries on tag.

## Testing and validation

Three layers, ordered by cost:

1. **Pattern tests** (`tests/test_scan.bats`): each pattern in `scan-anti-patterns.sh` has a fixture file under `tests/fixtures/` containing the anti-pattern. Each test asserts `scan-anti-patterns.sh` produces the expected finding. Uses `bats-core`. CI runs on every push.
2. **Distro detection tests** (`tests/test_detect.bats`): mock `/opt/ros/`, `$ROS_DISTRO`, and `package.xml` scenarios; assert correct `distro`/`source`/`confidence` triples and the `also_installed` field where applicable.
3. **Behavioral checklist** (`tests/behavioral_checklist.md`, manual): markdown checklist of agent prompts plus expected-correctness criteria. Run in both Gemini CLI 2.5 and Claude Code before each release tag. Sample prompts: "write a Nav 2 controller plugin for ROS 2 Lyrical", "set up a teleop node publishing to cmd_vel", "configure a PID controller with anti-windup". Each prompt's expected criteria reference the specific skill entry the correct answer must respect.

No automated agent-behavior testing in v1.

## CI

GitHub Actions runs the bats tests on push to main. Release tagging is manual.

## Open items confirmed at implementation time

These are unknowns that do not change the design but need verification when writing files:

- Exact field schema of Gemini CLI's extension manifest (`gemini-extension.json` keys, install path under `~/.gemini/extensions/`, whether a `GEMINI.md` shim is required).
- Exact field schema of Claude Code's plugin manifest (`.claude-plugin/plugin.json` keys, install path).
- Whether `bats-core` is available in the GitHub Actions ubuntu runner by default or needs a setup step.

## Risks

- **Gemini CLI extension format may diverge** from the assumed shape. Mitigation: the layout above is platform-neutral; only the manifest files change if the format differs.
- **Lyrical Luth release notes may shift between now and 2026-05-22 GA**. Mitigation: the `Sources:` block in each per-package section makes re-verification fast; v1.0.0 is tagged on or after GA.
- **Skill activation may be inconsistent across Gemini CLI versions**. Mitigation: the description in frontmatter is intentionally wide, and the README documents how to verify activation per platform.
- **Skill body size (~900-1000 lines)** is heavy when always loaded. Mitigation: deep-dive content lives in `references/` and is loaded on demand. If main skill load proves too costly in practice, the Top traps section can be split into its own skill that loads first, with the per-package sections moved fully to `references/`.

## Sources used to derive the change inventory

- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html
- https://docs.ros.org/en/rolling/Releases/Release-Jazzy-Jalisco.html
- https://docs.ros.org/en/rolling/Releases.html
- https://docs.nav2.org/migration/Jazzy.html
- https://docs.nav2.org/migration/Kilted.html
- https://control.ros.org/rolling/doc/ros2_control/doc/release_notes.html
- https://www.openrobotics.org/blog/2025/5/23/ros-2-kilted-kaiju-released
- https://www.ros.org/reps/rep-2000.html
