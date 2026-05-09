# rclpy — Deep Reference

Companion to the rclpy section in `SKILL.md`. Covers AsyncNode migration, generics adoption, and the set-as-array-field deprecation timeline.

## AsyncNode migration walkthrough

The most common rclpy pattern in pre-Lyrical code is the future-driven service call. A typical orchestration node calls several services in sequence, each call producing a future, each future waited on with `spin_until_future_complete()`. The pattern is verbose, error-prone (forget to spin and the future never resolves), and incompatible with `asyncio` — code that wanted to use `asyncio.gather` or `asyncio.timeout` had to either spin manually in a thread or build a custom event-loop bridge.

Lyrical's `AsyncNode` (in `rclpy.node`) replaces this with native `asyncio` integration. Service calls return awaitable coroutines. Timers, subscription callbacks, and action goals can all be `async def`. The node itself runs on a `ROS2EventLoop` that integrates with the asyncio loop, so any standard asyncio primitive (`gather`, `wait`, `timeout`, `Queue`, etc.) works directly with ROS-driven coroutines.

A typical migration: replace `Node` with `AsyncNode`, mark service-callsites with `async def` and `await client.call(req)` instead of `client.call_async(req)` plus spin. Replace `time.sleep` (which blocks the event loop) with `await node.get_clock().sleep(seconds=N)` (which yields to the loop and respects `/clock`). Replace explicit `rclpy.spin(node)` with `await node.spin()` inside an `asyncio.run(main())`.

Edge cases. First, `AsyncNode` is experimental in Lyrical — APIs may shift before the next LTS. Pin the rclpy version if you depend on it. Second, mixing `AsyncNode` with synchronous third-party code (e.g., a blocking sensor SDK) requires running the blocking code in a thread executor (`asyncio.to_thread(...)`) or a process pool. Calling synchronous blocking code directly inside an async callback will starve the event loop and cause callback-deadline misses on other coroutines. Third, action server callbacks already supported `async def` in some pre-Lyrical scenarios; under `AsyncNode` they become first-class.

## Generics adoption

Generics on `Publisher`, `Subscription`, `Client`, `Server`, `ActionClient`, `Task`, `Future`, and `Parameter` arrived in Kilted. In Lyrical, generated message classes themselves are fully statically typed — every field on `msg.foo` is annotated, removing the `# type: ignore` comments that previously littered Python ROS code.

For new code, declare publishers and subscriptions with explicit generic types in annotations. For existing code, the generics are backward-compatible: untyped uses still work and run identically. The benefit is realized in editor tooling (Pyright, MyPy) rather than at runtime — incorrect message types are caught at edit time rather than discovered at deserialization.

Two edge cases. First, custom messages need their generated module to be on the type-checker's path; a fresh `colcon build` updates the install tree but the type checker may need a restart to pick up new symbols. Second, `ActionClient[GoalT, ResultT, FeedbackT]` takes three parameters; a single-parameter shorthand exists in some idiomatic uses but is not preferred for clarity.

## set-as-array-field deprecation timeline

Assigning a Python `set` to a ROS message sequence/array field has historically been silently allowed; the runtime would coerce the set to a list of indeterminate order. Because sets are unordered, the resulting wire format depended on Python's hash randomization, leading to test flakes and reproduction failures. Lyrical deprecates this with a warning on every assignment; ROS M will remove the implicit conversion entirely, raising a `TypeError`.

Fix every site by converting the set to a list, tuple, or numpy.ndarray before assignment. If the set semantics matter (deduplication), do the deduplication explicitly: `msg.field = list(sorted(my_set))` for a deterministic order, or `msg.field = list(my_set)` if order does not matter and you accept the warning until removal.

## EventsExecutor (Kilted, experimental)

The Kilted-era rclpy `EventsExecutor` is a Python port of the C++ events executor. Benchmarks reported up to ~10x lower callback latency on IO-bound graphs. The Lyrical-era `AsyncNode` is the more idiomatic Pythonic path forward; `EventsExecutor` is appropriate when you want events-driven dispatch but cannot adopt `AsyncNode` (e.g., compatibility with synchronous library code that owns the main thread).

## Sources

- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html — AsyncNode, full static typing of generated messages, set deprecation.
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html — generics, EventsExecutor.
- https://github.com/ros2/rclpy — per-tag release notes.
