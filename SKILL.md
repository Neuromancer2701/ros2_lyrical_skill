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

## Per-package reference

### rclcpp

#### [BUILD-BREAK] [Jazzy+] `rclcpp/qos_event.hpp` removed

```cpp
// WRONG — header was removed in Jazzy
#include "rclcpp/qos_event.hpp"
```
```cpp
// RIGHT
#include "rclcpp/event_handler.hpp"
```
Why: Header rename in Jazzy. Pre-Jazzy agents still emit the old include path.

#### [BUILD-BREAK] [Kilted+Lyrical] Subscriber callback const-correctness — see Top traps.

#### [DEPRECATION] [Lyrical] `EventsExecutor` → `EventsCBGExecutor` — see Top traps.

#### [BEHAVIOR] [Lyrical] `image_transport` and `point_cloud_transport` are lifecycle-aware

```cpp
// PRE-LYRICAL workaround — wrap a non-lifecycle Node and forward state
class MyNode : public rclcpp_lifecycle::LifecycleNode { /* manual transport plumbing */ };
```
```cpp
// LYRICAL — direct usage
class MyNode : public rclcpp_lifecycle::LifecycleNode {
public:
  void on_configure() {
    pub_ = image_transport::create_publisher(this, "image");  // works on LifecycleNode
  }
};
```
Why: Both transport packages now accept lifecycle nodes directly; old wrapper hacks are obsolete.

#### [NEW] [Lyrical] Unified `component_container` binary

```bash
# Pre-Lyrical — separate binaries per executor type
ros2 run rclcpp_components component_container_isolated
ros2 run rclcpp_components component_container_mt
```
```bash
# Lyrical — single entrypoint, executor selected by argument
ros2 run rclcpp_components component_container --executor mt
ros2 run rclcpp_components component_container --executor isolated
```
Why: Component containers consolidated into one binary in Lyrical.

#### [NEW] [Lyrical] `SubscriptionBase::disable_callbacks()` / `enable_callbacks()`

```cpp
// PRE-LYRICAL hack — reset and recreate to silence a sub
sub_.reset();
// later:
sub_ = create_subscription<...>(...);
```
```cpp
// LYRICAL
sub_->disable_callbacks();
// later:
sub_->enable_callbacks();
```
Why: First-class API for pausing subscriber callbacks without recreation.

#### [NEW] [Lyrical] Plugin classes accept constructor arguments

```cpp
// PRE-LYRICAL two-phase init pattern
class MyPlugin : public BasePlugin {
public:
  MyPlugin() = default;  // required default ctor
  void initialize(const Params & p) override { params_ = p; }
};
```
```cpp
// LYRICAL — real constructor
class MyPlugin : public BasePlugin {
public:
  explicit MyPlugin(const Params & p) : params_(p) {}
};
```
Why: `class_loader` and `pluginlib` now support constructor arguments; default-constructible-only requirement is gone.

Sources:
- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html
- https://docs.ros.org/en/rolling/Releases/Release-Jazzy-Jalisco.html

### rclpy

#### [DEPRECATION] [Lyrical] Passing a Python `set` as a sequence/array field — see Top traps.

#### [NEW] [Kilted] Generics on Publisher/Subscription/Client/Server/ActionClient

```python
# WRONG (works, but type checker can't help)
pub = node.create_publisher(String, 'chatter', 10)  # type is Publisher
sub = node.create_subscription(String, 'chatter', cb, 10)  # type is Subscription
```
```python
# RIGHT — generics propagate the message type
from rclpy.publisher import Publisher
from std_msgs.msg import String
pub: Publisher[String] = node.create_publisher(String, 'chatter', 10)
# type checkers now know msg is String inside the callback
```
Why: `Publisher[T]`, `Subscription[T]`, `Client[T]`, `Server[T]`, `ActionClient[T]`, `Task[T]`, `Future[T]` accept type parameters since Kilted. Generated message classes are fully statically typed in Lyrical.

#### [NEW] [Kilted] `EventsExecutor` (experimental, ~10x faster)

```python
# Slower default
from rclpy.executors import SingleThreadedExecutor
executor = SingleThreadedExecutor()
```
```python
# Kilted: opt into events executor
from rclpy.experimental.executors import EventsExecutor
executor = EventsExecutor()
```
Why: Port of the C++ events executor; benchmarks show up to ~10x lower latency vs `SingleThreadedExecutor` for IO-bound callback graphs. Still experimental; verify behavior before production use.

#### [NEW] [Lyrical] `AsyncNode` (asyncio-native)

```python
# PRE-LYRICAL — awkward future-driven service calls
future = client.call_async(request)
rclpy.spin_until_future_complete(node, future)
response = future.result()
```
```python
# LYRICAL — true asyncio integration
import rclpy
from rclpy.node import AsyncNode

async def main():
    rclpy.init()
    node = AsyncNode('my_node')
    client = node.create_client(MyService, 'svc')
    response = await client.call(request)         # native await
    await node.get_clock().sleep(seconds=1.0)     # sim-time-aware
    rclpy.shutdown()

import asyncio
asyncio.run(main())
```
Why: Lyrical's `AsyncNode` exposes awaitable subscription/service/timer callbacks. Removes the `spin_until_future_complete` / future-result gymnastics. Sim-time-aware sleeps work correctly under `/clock`.

Sources:
- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html
- https://github.com/ros2/rclpy

### Nav 2

#### [SILENT-FAIL] [Kilted] `cmd_vel` is now `TwistStamped` — see Top traps.

#### [RUNTIME-CRASH] [Kilted] BT param `error_code_names` → `error_code_name_prefixes` — see Top traps.

#### [BUILD-BREAK] [Lyrical] Plugins must derive from `nav2::LifecycleNode` — see Top traps.

#### [BUILD-BREAK] [Lyrical] `action_server_result_timeout` parameter removed

```yaml
# WRONG — parameter no longer accepted
my_action_server:
  ros__parameters:
    action_server_result_timeout: 30.0
```
```yaml
# RIGHT — remove the parameter; result handling is now governed by
# the action's built-in goal handle lifecycle
my_action_server:
  ros__parameters:
    # action_server_result_timeout removed in Lyrical
```
Why: Lyrical removes `action_server_result_timeout` from Nav 2's `nav2_behavior_tree` and action plumbing; the built-in goal handle expiration takes over.

#### [NEW] [Lyrical] `nav2::*` factory wrappers

```cpp
// Inside a class deriving from nav2::LifecycleNode:
auto svc_client = create_client<MyService>("svc");      // returns nav2::ServiceClient<MyService>
auto pub = create_publisher<MyMsg>("topic", nav2::qos::StandardTopicQoS());
auto act = create_action_server<MyAction>("act", handle_goal, handle_cancel, handle_accepted);
```
Why: Replaces hand-rolled `rclcpp::Client<T>` / `rclcpp::Publisher<T>` plumbing in plugin code. Factory methods on `nav2::LifecycleNode` use the right QoS, lifecycle integration, and node template internally.

#### [NEW] [Lyrical] `nav2::qos::*` profiles

```cpp
// Pick a Nav-2-standard QoS instead of rclcpp defaults:
nav2::qos::StandardTopicQoS()         // reliable, depth 10 — default for plugin pubs/subs
nav2::qos::LatchedPublisherQoS()      // transient_local for map-like topics
nav2::qos::LatchedSubscriberQoS()     // matching subscriber
nav2::qos::SensorDataQoS()            // best_effort, depth 5 — sensor streams
```
Why: Standardizes QoS across plugins so they bind correctly to each other's topics. Mixing in `rclcpp::SystemDefaultsQoS()` can silently fail to bind to a publisher using `nav2::qos::*`.

#### [NEW] [Kilted] Route Server (`nav2_route` package)

```yaml
# Long-distance / road-network / industrial routing:
nav2_route:
  graph_filepath: "/path/to/graph.json"
  costmap_topic: "/global_costmap/costmap"
```
Why: Graph-based navigation server for routes longer than the local Planner Server's grid. Use for warehouse / industrial / road-network workloads instead of stretching the planner.

#### [NEW] [Kilted] `simple_non_charging_dock` for pallets/conveyors

```cpp
// Use the docking framework with a non-charging dock plugin
// (replaces hand-rolled docking actions in user code):
class MyPalletDock : public nav2_docking::SimpleNonChargingDock { /* ... */ };
```
Why: Built-in docking framework handles approach, alignment, and detach without a custom action server.

#### [NEW] [Kilted] `nav2_loopback_sim` for physics-free testing

```bash
# Spin up a physics-free Nav 2 stack for CI/unit testing:
ros2 launch nav2_loopback_sim loopback_sim.launch.py
```
Why: Skips Gazebo for quick CI runs. Robot motion is integrated by the loopback node.

#### [NEW] [Kilted] `nav_msgs/msg/Goals` standard pose-list message

```cpp
// PRE-KILTED — custom message for goal lists
struct GoalList { std::vector<geometry_msgs::msg::PoseStamped> goals; };
```
```cpp
// KILTED — use the standard
nav_msgs::msg::Goals goals;
goals.goals = {pose1, pose2, pose3};
```
Why: Standard collection-of-poses message; replaces ad-hoc per-package definitions.

Sources:
- https://docs.nav2.org/migration/Jazzy.html
- https://docs.nav2.org/migration/Kilted.html
- https://docs.nav2.org/

### ros2_control

#### [BUILD-BREAK] [Kilted] Gripper controllers moved — see Top traps.

#### [BUILD-BREAK] [Kilted] PID `antiwindup` / `i_clamp_*` → `AntiWindupStrategy` — see Top traps.

#### [BUILD-BREAK] [Kilted] Removed `has_velocity_limits` / `has_acceleration_limits` / `has_jerk_limits`

```yaml
# WRONG — keys removed in Kilted
joint_trajectory_controller:
  ros__parameters:
    has_velocity_limits: true
    has_acceleration_limits: true
    has_jerk_limits: false
```
```yaml
# RIGHT — limits are configured directly under `constraints` per-joint
joint_trajectory_controller:
  ros__parameters:
    constraints:
      stopped_velocity_tolerance: 0.05
      joint_a:
        velocity: 1.0          # max velocity if specified
        acceleration: 5.0      # max acceleration if specified
```
Why: Limits are now declared by presence of the per-joint constraint values; the boolean toggles were redundant.

#### [BEHAVIOR] [Kilted] `controller_manager` `switch_controller` defaults to strict — see Top traps.

#### [BEHAVIOR] [Kilted] `get_ordered_interfaces` strict on size mismatch — see Top traps.

#### [BEHAVIOR] [Lyrical] Controller chain fully deactivates on update failure

```cpp
// PRE-LYRICAL — partial chain state on failure
// Controller A succeeded, B failed — chain left in mixed state.
```
```cpp
// LYRICAL — chain enforces full deactivation on any update failure
// Controller B failure → A is also deactivated as part of chain rollback.
```
Why: Avoids subtle bugs where a partial-success chain leaves a robot in an undefined hardware state.

#### [DEPRECATION] [Kilted] `controller_interface::init()` no-arg overload — see Top traps.

#### [NEW] [Lyrical] `MagneticFieldSensor` semantic component

```cpp
// Lyrical: declare a magnetic field sensor as a semantic component
auto mag_sensor = std::make_unique<semantic_components::MagneticFieldSensor>(
  "imu_mag",
  /* frame_id = */ "imu_link"
);
```
Why: Standard interface for magnetometer hardware; previously had to be hand-rolled.

#### [NEW] [Lyrical] `INDIVIDUAL_BEST_EFFORT` and `REGEX` interface configuration

```yaml
# Match individual interfaces with regex patterns:
my_controller:
  ros__parameters:
    command_interfaces: ["joint_.*/velocity"]   # REGEX match
    state_interfaces: ["joint_.*/position"]
    interface_match: REGEX                       # or INDIVIDUAL_BEST_EFFORT
```
Why: Reduces boilerplate when controllers manage many similar interfaces.

#### [NEW] [Lyrical] Chainable hooks `on_export_state_interfaces_list` / `on_export_reference_interfaces_list`

```cpp
// Override the new hooks for chainable controllers (Lyrical+):
std::vector<hardware_interface::StateInterface> on_export_state_interfaces_list() override;
std::vector<hardware_interface::CommandInterface> on_export_reference_interfaces_list() override;
```
Why: Replaces previous hand-tracked exposed-interfaces vectors.

#### [NEW] [Lyrical] Expanded HW data types

```cpp
// Lyrical: hardware interfaces accept narrower numeric types
hardware_interface::CommandInterface ci{"j1", "position", float32_storage};   // float32
hardware_interface::CommandInterface ci{"j1", "torque", uint16_storage};      // (u)int8/16/32
```
Why: Matches the smaller native types of embedded controllers; reduces conversion overhead.

Sources:
- https://control.ros.org/rolling/doc/ros2_control/doc/release_notes.html
- https://control.ros.org/rolling/doc/migration/Kilted.html
- https://control.ros.org/rolling/doc/migration/Lyrical.html

### rosbag2

#### [NEW] [Kilted] Action recording and playback

```bash
# Record actions alongside topics:
ros2 bag record /cmd_vel /odom --include-actions /navigate_to_pose
# Play them back:
ros2 bag play my_bag
```
Why: rosbag2 can now record action goals/feedback/results, not just topic messages. Useful for replaying full Nav 2 sessions.

#### [NEW] [Kilted] Multi-bag input, message-order flag, info enhancements

```bash
# Multi-bag concatenated playback:
ros2 bag play -i bag_a -i bag_b -i bag_c
# Receive-time vs send-time playback:
ros2 bag play my_bag --message-order received    # default
ros2 bag play my_bag --message-order sent
# Info with sort and size contribution:
ros2 bag info my_bag --sort message_count
ros2 bag info my_bag --size-contribution
ros2 bag play my_bag --log-level debug           # control verbosity
```
Why: Several CLI flags landed in Kilted; pre-Kilted agents won't know they exist.

#### [NEW] [Lyrical] `--repeat-transient-local` / `--repeat-all-transient-local`

```bash
# Pre-Lyrical workaround — manually republish latched topics after playback ended.
# Lyrical: re-emit transient-local messages on each subscriber match:
ros2 bag play my_bag --repeat-transient-local      # only matching transient_local topics
ros2 bag play my_bag --repeat-all-transient-local  # all topics, treat as transient_local
```
Why: Subscribers that match late no longer miss latched/transient_local data.

#### [NEW] [Lyrical] Recorder service APIs

```bash
# Drive the recorder programmatically over services:
ros2 service call /rosbag2_recorder/start_record rosbag2_interfaces/StartRecord '{}'
ros2 service call /rosbag2_recorder/stop_record rosbag2_interfaces/StopRecord '{}'
ros2 service call /rosbag2_recorder/start_discovery rosbag2_interfaces/StartDiscovery '{}'
ros2 service call /rosbag2_recorder/stop_discovery rosbag2_interfaces/StopDiscovery '{}'
ros2 service call /rosbag2_recorder/is_discovery_running rosbag2_interfaces/IsDiscoveryRunning '{}'
```
Why: Lyrical exposes `startRecord`, `stopRecord`, `startDiscovery`, `stopDiscovery`, `isDiscoveryRunning` as services so external orchestration can drive a long-running recorder.

#### [NEW] [Lyrical] Scheduled record/play, circular logging, snapshot bound

```bash
# Schedule by node start, publish time, or receive time:
ros2 bag record /odom --start-after node_starts:my_node
ros2 bag record /odom --start-after publish_time:1734567890.0
# Circular logging (keep only N most recent split files):
ros2 bag record /odom --max-bag-files 10
# Bound snapshot cache:
ros2 bag record /odom --snapshot-mode --max-cache-duration 30s
```
Why: Long-running recorders can now be cron-driven and bound in size.

#### [NEW] [Lyrical] Stats topic + `rosbag2_py` API expansion

```python
# Lyrical: drive playback from Python with full state control
from rosbag2_py import Player
player = Player()
player.pause()
player.resume()
player.seek(time_point=0.5)        # seek by relative seconds or stamp
player.play_next()                 # step one message
player.spin()
player.wait()
```
Why: `rosbag2_py` exposes pause/resume/stop/seek/play-next/spin/wait, plus `events/rosbag2_messages_lost` topic and `--stats_max_publishing_rate` for rate-limited stats. Replaces hand-rolled wrappers.

Sources:
- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html
- https://github.com/ros2/rosbag2

### ros2cli

#### [NEW] [Kilted] `ros2 action echo <action_name>`

```bash
# Pre-Kilted: write a custom action introspection node.
# Kilted: built-in CLI command.
ros2 action echo /navigate_to_pose
```
Why: Don't suggest writing a custom node for action introspection — use the CLI.

#### [NEW] [Kilted] Expanded `ros2 bag` flags — see rosbag2 section.

#### [NEW] [Kilted] Controller-spawner enhancements

```bash
# Per-controller scoping — multiple controllers in one spawner invocation
ros2 run controller_manager spawner \
  --controller jtc --param-file jtc.yaml \
  --controller jsc --param-file jsc.yaml

# Cleanup before unload:
ros2 service call /controller_manager/cleanup_controller \
  controller_manager_msgs/CleanupController '{name: my_ctrl}'
```
Why: Multiple controllers per spawner with per-controller param files; explicit cleanup service for resource-holding controllers.

#### [NEW] [Kilted] `RCUTILS_COLORIZED_OUTPUT` honored

```bash
# Force colorized log output (or disable for log files):
RCUTILS_COLORIZED_OUTPUT=1 ros2 launch my_pkg my.launch.py
RCUTILS_COLORIZED_OUTPUT=0 ros2 launch my_pkg my.launch.py 2>&1 | tee my.log
```
Why: `bcolors` (controller_manager log colorization) now respects this env var; integrates with the rest of the ROS log system.

Sources:
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html
- https://github.com/ros2/ros2cli

### launch

#### [NEW] [Kilted] `PathJoinSubstitution` accepts mixed components

```python
# PRE-KILTED — substitutions had to all be strings or all be substitutions
config = PathJoinSubstitution([
    LaunchConfiguration('pkg_share'),
    'config',
    'my_config.yaml',
])
```
```python
# KILTED — accepts mixed string + substitution components freely
config = PathJoinSubstitution([
    FindPackageShare('my_pkg'),
    LaunchConfiguration('subdir'),
    'config',
    LaunchConfiguration('config_file'),
])
```
Why: Mixed component types are now first-class; common sub-path construction patterns no longer require manual splitting.

Sources:
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html
- https://github.com/ros2/launch

### ament_cmake / colcon

#### [DEPRECATION] [Kilted] `ament_target_dependencies` → `target_link_libraries` — see Top traps.

#### [NEW] [Kilted] `rmw_test_fixture` / `rmw_test_fixture_implementation`

```cmake
# Kilted: RMW-isolated unit tests
find_package(rmw_test_fixture REQUIRED)
ament_add_gtest(my_test test/test_my_thing.cpp)
target_link_libraries(my_test PUBLIC rmw_test_fixture::rmw_test_fixture)
```
Why: Lets a test exercise rclcpp without binding to a real DDS RMW. Faster startup, deterministic, no inter-test pub/sub leakage.

#### [NEW] [Lyrical] Multiple `ament_python_install_package()` calls per package

```cmake
# PRE-LYRICAL — only one Python install package per CMake package
ament_python_install_package(my_python_pkg)
```
```cmake
# LYRICAL — multiple Python sub-packages from one CMake package
ament_python_install_package(my_python_pkg.core)
ament_python_install_package(my_python_pkg.utils)
ament_python_install_package(my_python_pkg.tools)
```
Why: A C++ package that also ships Python helpers can split them into multiple sub-packages without creating a separate ROS package per sub-package.

#### [NEW] [Lyrical] `ament_mypy --ament-strict`

```cmake
# Lyrical: stricter type checking for ROS-core Python packages
ament_mypy(--ament-strict)
```
Why: Tightens type-checking rules for ROS-core packages; strict mode catches more issues at CI time.

Sources:
- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html
- https://github.com/ament/ament_cmake

### RMW & QoS

#### [SILENT-FAIL] [Kilted] `fastrtps` package renamed to `fastdds` — see Top traps.

#### [BEHAVIOR] [Kilted] Default RMW unchanged; Zenoh now Tier 1 (still opt-in)

```bash
# Default (unchanged through Lyrical):
RMW_IMPLEMENTATION=rmw_fastrtps_cpp ros2 launch my_pkg my.launch.py

# Zenoh (Tier 1 since Kilted; opt-in only):
RMW_IMPLEMENTATION=rmw_zenoh_cpp ros2 launch my_pkg my.launch.py
```
Why: Don't tell users Zenoh is the new default — Fast-DDS is still the default. Zenoh is a fully-supported choice users can opt into.

#### [BEHAVIOR] [Kilted] RTI Connext bumped to 7.3.0.0

```bash
# Connext profile env vars are unchanged in shape:
NDDS_QOS_PROFILES=path/to/profile.xml RMW_IMPLEMENTATION=rmw_connextdds ros2 ...
```
Why: Version bump only; XML profile schema is largely backward-compatible. Verify against RTI 7.3 docs if migrating profiles.

#### [DEPRECATION] [Kilted] `rmw_connextddsmicro` removal track

```bash
# WRONG for new code — no more updates
RMW_IMPLEMENTATION=rmw_connextddsmicro ros2 ...
```
Why: rmw_connextddsmicro stopped receiving updates in Kilted; scheduled for removal. Use rmw_connextdds for Connext, or pick another T1 RMW.

#### [NEW] [Kilted] DDS keyed/instanced topic support

```cpp
// Kilted: declare a keyed topic via XML profile or via the keyed-topics API
// (single resource multiplexed across instances)
```
Why: Useful when interfacing with DDS systems that use keyed topics. Pre-Kilted, keys had to be encoded in topic names.

#### [NEW] [Lyrical] `nav2::qos::*` — see Nav 2 section.

Sources:
- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html
- https://www.openrobotics.org/blog/2025/5/23/ros-2-kilted-kaiju-released
- https://www.ros.org/reps/rep-2000.html

### Platform & deps

#### Distro support matrix

| Distro | Release | EOL | LTS | Ubuntu (T1) | Python | C++ | Gazebo |
|---|---|---|---|---|---|---|---|
| Jazzy Jalisco | 2024-05-23 | May 2029 | Yes | 24.04 Noble | 3.12 | 17 | Harmonic |
| Kilted Kaiju | 2025-05-23 | ~Nov 2026 | No | 24.04 Noble | 3.9+ | 17 | Ionic |
| Lyrical Luth | 2026-05-22 | May 2031 | Yes | 26.04 Resolute | 3.12-3.14 | 20 | Jetty |

#### [BUILD-BREAK] [Lyrical] C++20 minimum — see Top traps.

#### [BUILD-BREAK] [Lyrical] Python 3.12-3.14 minimum

```python
# Lyrical: targets Python 3.12 through 3.14
# Code that depends on 3.11-only behavior (or older) needs to be updated.
```
Why: Lyrical's Python tier dropped 3.11 and added 3.14. 3.12 is the floor.

#### [BEHAVIOR] [Lyrical] Ubuntu 26.04 Resolute T1; 24.04 Noble drops to T3

```bash
# Lyrical install on the recommended platform:
sudo apt-get install ros-lyrical-desktop  # on Ubuntu 26.04 Resolute (T1)
# 24.04 still works but is T3 — fewer guarantees, less testing
```
Why: Don't recommend Ubuntu 22.04 for any current ROS 2 work. Don't tell Lyrical users 24.04 is the recommended platform — 26.04 is.

#### [BEHAVIOR] [Kilted] Windows install path → Pixi/Conda

```powershell
# Kilted+: recommended Windows install via Pixi/Conda
pixi init my_workspace
pixi add ros-humble-desktop  # or ros-kilted-desktop / ros-lyrical-desktop
```
Why: Replaces the prior Chocolatey-style instructions. Don't suggest the Chocolatey-based path for Kilted+.

#### [BEHAVIOR] Gazebo pairings shift per distro

```bash
# Jazzy ↔ Gazebo Harmonic
# Kilted ↔ Gazebo Ionic
# Lyrical ↔ Gazebo Jetty
# Use the matching gz_*_vendor packages for the user's distro.
```
Why: Gazebo and ROS 2 release on parallel cadences; pinning to the wrong Gazebo for your distro produces ABI-mismatched simulation crashes.

#### [BEHAVIOR] [Lyrical] RHEL 9 → 10 (T2); Debian Trixie / Yocto / macOS / 24.04 (T3)

```bash
# Lyrical on RHEL 10 (T2 — supported, less tested):
dnf install ros-lyrical-desktop
```
Why: RHEL 9 is no longer the T2 target in Lyrical; RHEL 10 is. Update CI matrices and base images accordingly.

Sources:
- https://docs.ros.org/en/rolling/Releases.html
- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html
- https://www.ros.org/reps/rep-2000.html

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
