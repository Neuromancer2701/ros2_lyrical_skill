# rosbag2 — Deep Reference

Companion to the rosbag2 section in `SKILL.md`. Covers scheduled record/play recipes, transient-local replay walkthroughs, and the `rosbag2_py` cheatsheet.

## Scheduled record/play recipes

Lyrical adds three scheduling axes for recording and playback:

- **Node-event triggers**: start (or stop) when a specified node starts (or exits). Useful for "record only while my_data_publisher is alive".
- **Publish-time triggers**: start (or stop) at a wall-clock time, expressed as a Unix stamp or ROS time.
- **Receive-time triggers**: start (or stop) when the recorder first receives a message on a specified topic.

Combine these for cron-driven recording without an external scheduler.

```bash
# Start recording when /perception/ready first publishes; stop after 5 minutes:
ros2 bag record /odom /tf \
  --start-after receive_time:/perception/ready \
  --stop-after duration:5m

# Record only while the navigator node is alive:
ros2 bag record /cmd_vel \
  --start-after node_starts:/nav2_navigator \
  --stop-after node_exits:/nav2_navigator
```

For long-running scenarios where bag size is a concern:

```bash
# Keep at most 10 split files, each up to 1 GB; oldest split is rotated out
ros2 bag record /odom \
  --max-bag-files 10 \
  --max-bag-size 1000000000

# Snapshot-mode recorder with a 30-second look-back buffer:
ros2 bag record /odom --snapshot-mode --max-cache-duration 30s
# Trigger via service:
ros2 service call /rosbag2_recorder/snapshot rosbag2_interfaces/Snapshot '{}'
```

## Transient-local replay walkthroughs

Pre-Lyrical, replaying a bag that contained transient-local (latched) topics produced a subtle bug: subscribers that started after playback ended (or after the relevant message was already played) never received the latched value. Workarounds typically required users to manually republish the latched topic after playback finished.

Lyrical adds two flags:

- `--repeat-transient-local` — for topics whose stored QoS is `transient_local`, the player keeps the most-recent message in a cache and re-publishes it whenever a new subscriber connects, throughout the playback.
- `--repeat-all-transient-local` — same behavior, but applied to *every* topic regardless of stored QoS. Useful when a downstream node expects latched semantics for what was originally a regular topic.

Recommended use: enable `--repeat-transient-local` by default for any bag that contains `tf_static`, `map`, or other latched topics. Use `--repeat-all-transient-local` only when a specific consumer requires it; broad use can mask real subscription-timing bugs.

## `rosbag2_py` cheatsheet (Lyrical)

The Python API gained the ability to drive the player programmatically with full state control. Method roundtrip:

```python
from rosbag2_py import Player, StorageOptions, PlayOptions

storage = StorageOptions(uri='/path/to/bag', storage_id='mcap')
play = PlayOptions(read_ahead_queue_size=1000, rate=1.0)
player = Player(storage_options=storage, play_options=play)

player.spin()                      # start (returns when done unless paused)

# Mid-flight controls:
player.pause()                     # halt playback (subscribers see nothing)
player.resume()                    # resume
player.seek(time_point=10.0)       # jump to t=10s in bag time
player.play_next()                 # advance one message; useful for stepping
player.stop()                      # full stop; cannot be resumed

player.wait()                      # block until playback completes
```

Recorder API gained matching service methods (StartRecord, StopRecord, StartDiscovery, StopDiscovery, IsDiscoveryRunning) so external orchestration can drive a long-running recorder by service call.

## Nested message-definition resolution and relative-include IDL

Lyrical adds two features for users authoring custom messages with non-trivial directory structures:

- Nested-directory message-definition resolution: a `MyPackage/msg/sub/Foo.msg` is supported, with `MyPackage/msg/sub` as the search prefix.
- Relative-include IDL: `#include "../Bar.idl"` works in IDL files, removing the need to flatten message definitions into a single directory.

These are quality-of-life improvements that affect message-author UX rather than agent code generation. Most agents won't encounter them directly, but should be aware that messages defined under nested paths are valid in Lyrical.

## Sources

- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html — recorder service APIs, transient-local replay, scheduled record/play, rosbag2_py expansion.
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html — action recording, multi-bag input, message-order flag, info enhancements.
- https://github.com/ros2/rosbag2 — release notes.
