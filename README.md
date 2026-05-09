# ros2_lyrical_skill

A skill for AI coding agents — primarily **Gemini CLI 2.5 GA** (and 3.1 when it lands), with **Claude Code** as a secondary target — that injects post-Jazzy ROS 2 knowledge so the agent stops emitting deprecated, removed, or silently-broken patterns.

## What it covers

ROS 2 changes from **Jazzy Jalisco** baseline through **Kilted Kaiju** (May 2025) and **Lyrical Luth** (May 2026), across:

- **Core**: rclcpp, rclpy, ros2cli, launch, ament_cmake / colcon, RMW & QoS
- **Major stacks**: Nav 2, ros2_control, rosbag2
- **Common interfaces** and **platform** (Ubuntu / C++ / Python / Gazebo pairings)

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
# Symlink the repo into Claude Code's plugin directory
mkdir -p ~/.claude/plugins
ln -s "$(pwd)" ~/.claude/plugins/ros2-lyrical-skill
```

Restart Claude Code. The skill is auto-discovered from `skills/ros2-lyrical-skill/SKILL.md` (which symlinks to the canonical `SKILL.md` at the repo root). Verify activation by asking a ROS 2 question — the agent should reference Lyrical / Kilted / Jazzy patterns from the skill body.

### Gemini CLI

```bash
# Symlink the repo into Gemini CLI's extensions directory
mkdir -p ~/.gemini/extensions
ln -s "$(pwd)" ~/.gemini/extensions/ros2-lyrical-skill
```

Restart Gemini CLI. The extension manifest (`gemini-extension.json`) declares `GEMINI.md` as the context file, which imports `SKILL.md` content. Verify by asking: *"Are you using ros2-lyrical-skill?"* — the agent should confirm activation in any ROS 2 context.

## Usage

The skill auto-activates when:

- Files in the conversation match `*.cpp`, `*.hpp`, `*.py` with `rclcpp` / `rclpy` imports
- `CMakeLists.txt` with `ament_cmake` is present
- `package.xml` is present
- The user mentions ROS 2 / Kilted / Lyrical / Jazzy / Nav 2 / etc.

The skill instructs the agent to run `scripts/detect-distro.sh` first to ground its advice in the user's actual distro, and `scripts/scan-anti-patterns.sh` when reviewing existing code. Both scripts are POSIX bash with no dependencies.

## Distro coverage

| Distro | Release | EOL | LTS | Ubuntu | Python | C++ |
|---|---|---|---|---|---|---|
| Jazzy Jalisco | 2024-05-23 | May 2029 | Yes | 24.04 | 3.12 | 17 |
| Kilted Kaiju | 2025-05-23 | ~Nov 2026 | No | 24.04 | 3.9+ | 17 |
| Lyrical Luth | 2026-05-22 | May 2031 | Yes | 26.04 (T1) | 3.12-3.14 | 20 |

## Maintenance

Manual edits + semver tags. When upstream ROS 2 release notes shift, the maintainer edits `SKILL.md` and the relevant `references/<package>.md`, bumps `VERSION`, appends to `CHANGELOG.md`, and tags.

Each per-package section in `SKILL.md` ends with a `Sources:` block listing the upstream URLs the section was built from, to make re-verification fast.

## Contributing

Open an issue or PR. Please run `bats tests/` locally before submitting (requires bats-core; install via `apt-get install bats` on Ubuntu or follow the [bats-core no-sudo install](https://github.com/bats-core/bats-core#installation) for restricted environments).

## License

Apache-2.0. See [LICENSE](LICENSE).
