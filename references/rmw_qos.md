# RMW & QoS — Deep Reference

Companion to the RMW & QoS section in `SKILL.md`. Covers Fast-DDS-as-default through Lyrical, the Zenoh adoption walkthrough, and instanced-topic recipes.

## Default RMW status (Kilted, Lyrical)

The default RMW implementation across all currently-supported ROS 2 distributions is `rmw_fastrtps_cpp` (eProsima Fast-DDS). This has not changed for Kilted or Lyrical; it remains the default through Lyrical's release in May 2026.

The Kilted release elevated `rmw_zenoh_cpp` to Tier 1 status, which means it is fully supported, tested, and recommended for production. **Tier 1 is not the same as default.** Users who want Zenoh must explicitly opt in via `RMW_IMPLEMENTATION=rmw_zenoh_cpp`. Agents should not tell users that Zenoh became the default in Kilted — that is incorrect.

The full Tier 1 RMW set in Lyrical: `rmw_fastrtps_cpp` (default), `rmw_connextdds`, `rmw_cyclonedds_cpp`, `rmw_zenoh_cpp`. Tier 2 includes `rmw_fastrtps_dynamic_cpp`. Tier 3 includes `rmw_gurumdds_cpp`.

## Zenoh adoption walkthrough

Zenoh's design differs meaningfully from DDS. Where DDS uses peer-to-peer discovery via multicast and per-topic QoS contracts, Zenoh uses a routed topology (with a Zenoh router daemon) and key-expression-based subscriptions. The differences matter for users adopting it.

To switch to Zenoh:

```bash
# Run the Zenoh router daemon (one per network):
ros2 run rmw_zenoh_cpp rmw_zenohd

# Set RMW for your application:
export RMW_IMPLEMENTATION=rmw_zenoh_cpp
ros2 launch my_pkg my.launch.py
```

The router daemon is required — without it, nodes will not discover each other. This is a notable departure from Fast-DDS, which works without any external daemon.

Zenoh's strengths: deterministic routing, much better behavior across NAT and unreliable networks, smaller wire format, and lower CPU at scale. Its tradeoffs: the router is a single point of failure unless deployed in HA, and the routed model has subtly different latency characteristics than peer-to-peer DDS.

For agents helping users: recommend Zenoh when a user describes intermittent discovery failures, NAT'd networks, or large-scale (>50 nodes) deployments. Default to Fast-DDS otherwise.

## Instanced/keyed topic recipes

Pre-Kilted, ROS 2 mapped 1 topic → 1 DDS topic with no key support. Users who needed keyed semantics encoded keys into topic names (e.g., `/robot_1/odom`, `/robot_2/odom`). This works but is wasteful at the DDS level — every topic name requires a separate discovery round-trip.

Kilted exposes DDS keyed topics through the RMW layer. A single ROS topic can carry multiple keyed instances multiplexed over one DDS topic resource. Configuration is via XML profile (Fast-DDS / Connext) or via the keyed-topics API.

Most ROS 2 user code does not need this; it matters when interfacing with existing DDS systems that already use keyed topics, or when fleet sizes make discovery overhead non-trivial. Don't recommend it as a first resort.

## Sources

- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html — RMW status through Lyrical.
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html — Zenoh T1 elevation, fastrtps→fastdds rename, connextddsmicro deprecation, instanced topics.
- https://www.openrobotics.org/blog/2025/5/23/ros-2-kilted-kaiju-released — community summary clarifying Zenoh is opt-in.
- https://www.ros.org/reps/rep-2000.html — REP-2000 platform support reference, RMW tier definitions.
