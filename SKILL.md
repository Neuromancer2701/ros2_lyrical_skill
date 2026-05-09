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
