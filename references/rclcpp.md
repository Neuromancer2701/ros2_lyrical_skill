# rclcpp — Deep Reference

Companion to the rclcpp section in `SKILL.md`. Covers migration walkthroughs, edge cases, extended examples, and rationale for changes that span Jazzy → Lyrical.

## Migration: porting from `EventsExecutor` to `EventsCBGExecutor` (Lyrical)

The events-driven executor introduced in earlier releases delivered substantially better latency than `SingleThreadedExecutor` and `MultiThreadedExecutor` for IO-bound workloads. Lyrical Luth deprecates the original `rclcpp::experimental::executors::EventsExecutor` in favor of `EventsCBGExecutor` (Callback-Group-aware Events Executor). The new executor is a near drop-in replacement: in most cases swapping the type name and recompiling is enough.

The new executor adds two capabilities the old one did not have. First, it is callback-group-aware — bind any subset of your node's callback groups to it and let other groups run on a different executor. This is useful for separating high-priority lifecycle and parameter callbacks from data plane callbacks. Second, it supports multiple time sources, which previously required either a dedicated executor instance or careful sim-time plumbing.

Performance figures reported upstream show ~10-15% lower CPU than `EventsExecutor` on representative perception and control workloads, with no measurable latency regression. Migration is blocking for Lyrical-targeted code: the old type is marked `[[deprecated]]` and emits warnings on every translation unit that names it; planned removal is in the next non-LTS release.

To convert a multi-executor topology that previously assigned subgroups by hand, see the `add_callback_group_to_executor()` API on `EventsCBGExecutor`. Default behavior (no explicit assignment) is identical to `EventsExecutor` — every callback group runs on the executor.

## Migration: `rclcpp/qos_event.hpp` → `rclcpp/event_handler.hpp` (Jazzy)

This is a cosmetic but breaking rename that landed in Jazzy. The contents and class names in `event_handler.hpp` are identical to what was in `qos_event.hpp`; only the header name changed. The most common symptom of leaving the old include in place is a single missing-header error followed by cascading "incomplete type" errors for `QOSEventHandler`. Symptoms are diagnostic and obvious — a quick global search-and-replace is the entire fix.

## Plugin constructor arguments (Lyrical, class_loader/pluginlib)

For a decade, ROS 1 and ROS 2 plugin patterns required default-constructible plugin classes. The plugin loader would instantiate the class with no arguments, then call a virtual `initialize(...)` to pass real configuration. This led to a common bug class: subclasses that forgot to declare a default constructor, or that left member fields un-initialized between construction and `initialize()`.

In Lyrical, `class_loader` and `pluginlib` both accept constructor argument templates. A plugin can now declare a real explicit constructor that takes its dependencies, and the loader will route the matching instantiation. The `initialize()` virtual still exists for compatibility, but new plugins should prefer real constructors. The plugin manifest XML accepts a `<constructor>` element listing argument types; the matching `pluginlib::ClassLoader<Base>::createSharedInstance(args...)` template selects the right binding at load time.

Two edge cases to watch for. First, plugins with multiple constructor signatures still need a default constructor unless every loader call uses the templated form. Second, ABI compatibility: a constructor signature change in a plugin is now an ABI break, where previously only `initialize()` mattered. Pin plugin shared-object versions accordingly.

## image_transport and point_cloud_transport with LifecycleNode (Lyrical)

Pre-Lyrical, both transport packages assumed a plain `rclcpp::Node`. To use them inside a `rclcpp_lifecycle::LifecycleNode`, developers wrote a wrapper that owned a separate `rclcpp::Node` instance and forwarded lifecycle callbacks manually. The wrapper was clunky and lost some lifecycle integration (e.g., transport-level publishers were not auto-paused on `on_deactivate`).

Lyrical adds first-class lifecycle support: `image_transport::create_publisher(node, topic, qos)` accepts a `LifecycleNode*` directly, and the resulting publisher is a `LifecyclePublisher` under the hood. State transitions on the owning node propagate to the transport plumbing. The wrapper pattern is no longer required, and code that still uses it can be deleted.

Edge case: when `on_deactivate` is called, the transport-level publisher is paused, but the underlying transport plugin's connection is not torn down (e.g., a `compressed` transport keeps its codec state warm). On `on_cleanup` the connection is fully released. This matches the lifecycle expectations for plain rclcpp publishers.

## Sources

- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html — Lyrical-specific changes (EventsCBGExecutor, unified component container, plugin constructor args, image_transport lifecycle support).
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html — Kilted-specific changes (rclpy generics, RMW changes that affect rclcpp interop).
- https://docs.ros.org/en/rolling/Releases/Release-Jazzy-Jalisco.html — Jazzy baseline (qos_event.hpp removal, callback const signature requirement).
- https://github.com/ros2/rclcpp — release notes per tag.
