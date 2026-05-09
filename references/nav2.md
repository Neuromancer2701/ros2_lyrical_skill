# Nav 2 — Deep Reference

Companion to the Nav 2 section in `SKILL.md`. Covers full plugin migration walkthroughs, the Route Server vs Planner Server choice, docking framework primer, and BT XML migration patterns.

## Migration: porting a plugin from Jazzy to Lyrical

The Lyrical migration is the largest single change to Nav 2 plugin authorship since the original Foxy-era APIs. It touches the plugin's base class, every factory call, every QoS assignment, and any direct use of `rclcpp::Client` / `rclcpp::Publisher` templates. Code that compiles cleanly on Jazzy and Kilted will not compile on Lyrical without these changes.

The migration is most easily done in a single PR per plugin:

1. **Change the base class.** Replace `nav2_util::LifecycleNode` (Kilted) or `rclcpp_lifecycle::LifecycleNode` (older) with `nav2::LifecycleNode`. Add `#include "nav2_ros_common/lifecycle_node.hpp"`.

2. **Replace template factory calls.** Anywhere the code does `rclcpp::create_client<T>(node, "svc")` or constructs an `rclcpp::Publisher<T>` directly, switch to `create_client<T>("svc")` (member function on the new base class). Same for publishers, subscribers, services, action servers, action clients. The factory functions return `nav2::*` typed objects (`nav2::ServiceClient<T>`, `nav2::Publisher`, etc.).

3. **Replace QoS profiles.** Anywhere the code uses `rclcpp::SystemDefaultsQoS()` or hand-tuned QoS for plugin-internal topics, replace with the appropriate `nav2::qos::*` profile. Use `StandardTopicQoS` for ordinary plugin pubs/subs, `LatchedPublisherQoS` / `LatchedSubscriberQoS` for map-like topics with transient-local semantics, and `SensorDataQoS` for high-rate sensor streams.

4. **Drop `action_server_result_timeout`.** If the plugin's YAML specified `action_server_result_timeout`, remove it. Result handling now uses the goal handle's built-in expiration; if the plugin needs custom expiration, override `on_goal_succeeded()` / `on_goal_aborted()`.

5. **Build, run tests, run the loopback sim.** A complete Nav 2 plugin migration typically lands in 50-150 LoC across two or three files.

If the plugin used multiple `Node` instances internally (e.g., a pure-rclcpp helper node alongside the lifecycle node), the helper node can stay as plain `rclcpp::Node`; only the lifecycle node side needs the migration.

## Route Server vs. Planner Server: choosing

The Planner Server (`nav2_planner`) does grid-based search on a costmap. It is the right tool for navigation within a single costmap whose grid resolution makes the search tractable — typically rooms, single floors, or open spaces under a few tens of meters per side.

The Route Server (`nav2_route`, Kilted+) operates on an explicit graph of waypoints with edge costs. It is the right tool when:

- The environment is too large for grid search (warehouses, multi-building facilities, road networks).
- The semantics are inherently discrete (charging stations, conveyor pickup points, AGV stops).
- The graph topology is known a priori and rarely changes.

The two servers can compose: a Route Server plans across the graph, and the Planner Server handles the local segment between graph nodes. The BT pattern is `RouteServer → ComputePathToPose → FollowPath`, with the route's next-node pose driving the local planner's goal.

Pre-Kilted, users solved long-distance navigation by stretching the Planner Server with very large costmaps. This usually worked but was slow and memory-hungry. Migrate such code to the Route Server when planning paths longer than a few tens of meters across a known topology.

## Docking framework primer

Nav 2's docking framework (Kilted+) handles the geometry of approaching, aligning, and detaching from a dock. Two plugin shapes:

- `SimpleChargingDock` — for charging stations. Provides charge state callbacks.
- `SimpleNonChargingDock` (Kilted+) — for pallets, conveyors, drop-off points; same approach/alignment, no charging assumption.

A typical workflow uses the `dock_robot` and `undock_robot` BT actions, both of which accept the dock instance ID and any per-dock parameters. The framework's pose-tracking and alignment code handle the close-approach phase; the user's plugin only specifies the dock's footprint and the detection method (e.g., AprilTag, fiducial, or a published `/dock_pose` topic).

Pre-Kilted, users wrote dock approaches as bespoke action servers. Most of that code can be deleted — the framework covers approach, fine alignment, and abort-handling. The remaining custom logic is typically just the detection model.

## BT XML migration patterns

### `error_code_names` → `error_code_name_prefixes`

The renamed parameter is structurally different. Where the old name accepted a single string interpreted as an error code blackboard variable, the new name accepts a YAML list of prefixes. Each prefix corresponds to one of Nav 2's action error-code namespaces:

```
compute_path | follow_path | nav_to_pose | nav_thru_poses
dock_robot   | undock_robot| route       | assisted_teleop
backup       | drive_on_heading | spin   | wait
```

For a typical "navigate to pose with all error codes captured" tree, the prefix list is `['compute_path', 'follow_path', 'nav_to_pose']`. Add other prefixes as the BT incorporates more action types.

The error blackboard variable names follow the pattern `<prefix>_error_code` and `<prefix>_error_msg` — so `compute_path_error_code`, `compute_path_error_msg`, `follow_path_error_code`, etc.

### `cmd_vel` topic type change

If the BT depends on a custom `cmd_vel` publication or subscription (rare — most Nav 2 trees go through the controller server), update the publishing node to use `geometry_msgs::msg::TwistStamped`. If migration is impractical, set `enable_stamped_cmd_vel: false` on the relevant Nav 2 components to opt out.

## Sources

- https://docs.nav2.org/migration/Jazzy.html — Jazzy → Kilted migration (TwistStamped, error_code_name_prefixes, Route Server, docking, loopback sim).
- https://docs.nav2.org/migration/Kilted.html — Kilted → Lyrical migration (`nav2::LifecycleNode`, factory wrappers, QoS profiles, `action_server_result_timeout` removal).
- https://docs.nav2.org/ — main Nav 2 documentation.
- https://github.com/ros-navigation/navigation2 — release notes per tag.
