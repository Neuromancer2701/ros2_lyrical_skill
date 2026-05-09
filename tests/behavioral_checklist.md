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
