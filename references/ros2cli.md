# ros2cli — Deep Reference

Companion to the ros2cli section in `SKILL.md`. Covers the controller-spawner CLI cheatsheet and `ros2 action echo` workflows.

## Controller-spawner cheatsheet (Kilted+)

The Kilted-era spawner accepts richer arguments and supports multiple controllers per invocation. Key flags:

```bash
# Single controller, with parameter file:
ros2 run controller_manager spawner my_ctrl --param-file ctrl.yaml

# Multiple controllers in one invocation, each with its own param file:
ros2 run controller_manager spawner \
  --controller ctrl_a --param-file a.yaml \
  --controller ctrl_b --param-file b.yaml \
  --controller ctrl_c --param-file c.yaml

# Spawn unconfigured (lifecycle-managed externally):
ros2 run controller_manager spawner my_ctrl --inactive

# Activate immediately:
ros2 run controller_manager spawner my_ctrl --activate
```

Cleanup and unload services:

```bash
# Cleanup-then-unload pattern for resource-holding controllers:
ros2 service call /controller_manager/cleanup_controller \
  controller_manager_msgs/CleanupController '{name: my_ctrl}'
ros2 service call /controller_manager/unload_controller \
  controller_manager_msgs/UnloadController '{name: my_ctrl}'
```

The cleanup step releases controller-owned resources (CAN buses, motor driver handles, etc.) deterministically before the shared library is dlclose()'d.

## `ros2 action echo` typical workflows

`ros2 action echo` introspects an active action server, printing every goal accept, every feedback message, every result. Three common workflows:

```bash
# Watch all activity on a Nav 2 navigation goal:
ros2 action echo /navigate_to_pose

# Filter to feedback only:
ros2 action echo /navigate_to_pose --type feedback

# Output as JSON for piping into jq:
ros2 action echo /navigate_to_pose --json | jq '.feedback.distance_remaining'
```

This replaces the pre-Kilted pattern of writing a custom action client that subscribes to the underlying topics and logs them. For interactive debugging, `action echo` is faster; for production logging, an explicit action client with persistent storage remains appropriate.

## Sources

- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html — primary release notes for new CLI commands.
- https://github.com/ros2/ros2cli — per-tag release notes.
