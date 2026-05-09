# ros2-lyrical-skill — Gemini CLI Context

This extension wraps the canonical `SKILL.md` body for Gemini CLI. Gemini CLI loads this file as the context entry point.

When the user is working with ROS 2 code (any C++ or Python file with rclcpp/rclpy, CMakeLists with ament_cmake, package.xml, launch.py, Nav 2/ros2_control config), or mentions ROS 2 / Kilted / Lyrical / Jazzy / Nav 2, treat the contents of `SKILL.md` (in this same directory) as authoritative guidance. Read `SKILL.md` in full, then consult `references/<package>.md` files when working in a specific package.

Specifically:

1. Before suggesting any ROS 2 code, run `scripts/detect-distro.sh` to ground advice in the user's actual distro.
2. Before reviewing or editing existing ROS 2 code, run `scripts/scan-anti-patterns.sh` and address each finding.
3. Read the **Top traps** section of `SKILL.md` every time — those are the highest-impact stale-knowledge errors.
4. When working in a specific package (Nav 2, ros2_control, rclcpp, rclpy, rosbag2, ros2cli, launch, ament_cmake, RMW & QoS), read that package's section in full before writing or editing code.
5. For deep migration walkthroughs and edge cases, load `references/<package>.md`.

The skill content covers ROS 2 changes since Jazzy Jalisco (LTS, May 2024) through Kilted Kaiju (May 2025) and Lyrical Luth (May 2026). Use it whenever your training-data knowledge of ROS 2 might be out of date.

@SKILL.md
