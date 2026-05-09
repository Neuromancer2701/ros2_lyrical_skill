# ros2_control — Deep Reference

Companion to the ros2_control section in `SKILL.md`. Covers PID migration with full YAML examples, controller-spawner enhancements, chainable-hooks tutorial, and HW data-type selection.

## PID anti-windup migration walkthrough

Pre-Kilted, `control_toolbox` exposed three integrator-management knobs: `antiwindup` (a boolean turning on a basic clamp), `i_clamp_max`, and `i_clamp_min` (the upper and lower bounds of the integrator's accumulated value). The clamp implementation was a hard saturation on the integrator's internal state, which caused windup-recovery oscillation when the saturated boundary was approached from one side and released to the other.

Kilted replaces all three keys with a single `antiwindup_strategy` enum, plus the related parameters `u_min`, `u_max`, and `tracking_time_constant`. Old YAML containing any of `antiwindup`, `i_clamp_max`, `i_clamp_min` fails to load — `control_toolbox` will reject the parameter file at controller startup.

Strategy values:

- `none` — no anti-windup; integrator runs freely.
- `back_calculation` — the standard back-calculation method; integrator is corrected by `(u_clamped − u_uncorrected) / tracking_time_constant` per cycle. Smoothest behavior; good default for most servo systems.
- `conditional_integration` — integrator is paused while output is saturated. Faster recovery than back-calculation but can produce small steady-state errors near saturation boundaries.

Migration: replace the three old keys with `antiwindup_strategy: back_calculation` (recommended starting point), `u_min` / `u_max` set to the same numeric values previously in `i_clamp_min` / `i_clamp_max`, and a `tracking_time_constant` near the controller's settling time (a typical starting value is 0.1–1.0s, tuned empirically).

A worked example:

```yaml
# Pre-Kilted
my_pid:
  ros__parameters:
    p: 2.0
    i: 0.5
    d: 0.1
    antiwindup: true
    i_clamp_max: 10.0
    i_clamp_min: -10.0
```

```yaml
# Kilted+
my_pid:
  ros__parameters:
    p: 2.0
    i: 0.5
    d: 0.1
    antiwindup_strategy: back_calculation
    u_min: -10.0
    u_max: 10.0
    tracking_time_constant: 0.5
```

If reproducing the old "hard clamp" behavior is important for compliance reasons, use `antiwindup_strategy: conditional_integration` (closer to the old hard saturation) and set `u_min` / `u_max` accordingly.

## Controller-spawner enhancements (Kilted+)

The Kilted-era `ros2 control` and `controller_manager` add several CLI improvements worth knowing about:

- `--controller <name>` scopes spawner arguments per-controller, so a single spawner invocation can configure multiple controllers with distinct parameter files. Previously, multi-controller spawning required multiple separate invocations.
- `cleanup_controller` service is exposed alongside `unload_controller` — explicit cleanup before unload allows controllers that hold expensive resources (CAN buses, motor drivers) to release them deterministically.
- The spawner forwards parameter files to the controller, so controllers can declare their parameters in their own YAML rather than having the spawner re-declare them.
- `bcolors` (the controller_manager log colorization) now respects `RCUTILS_COLORIZED_OUTPUT`, so log output integrates with the rest of the ROS log system.

## Chainable-hooks tutorial

A "chainable" controller exposes some of its own command interfaces back to the controller_manager so that downstream controllers can drive it. Pre-Lyrical, this was done by manually maintaining a vector of `CommandInterface` objects in `on_init` and propagating it through `on_configure`. The pattern was error-prone: a missed propagation produced a subtle binding failure that wasn't detected until controller activation.

Lyrical adds `on_export_state_interfaces_list` and `on_export_reference_interfaces_list` virtual hooks. The controller declares the interfaces it exposes by overriding these hooks; the controller_manager calls them at the right point in the lifecycle and wires the bindings automatically.

The hooks return `std::vector<hardware_interface::StateInterface>` and `std::vector<hardware_interface::CommandInterface>` respectively. Each entry is constructed in-place and references either an internal field of the controller (for state) or a `command_interfaces_` element (for commands). The hooks are called once per `on_configure`; the returned vectors are owned by the controller_manager from that point on.

## Hardware data type selection

Pre-Lyrical, hardware interfaces stored values as `double`. Embedded controllers running on micro-ROS or talking over CAN often work with narrower native types (`float32`, `uint16_t`, etc.). The `double`-storage requirement forced unnecessary conversions on every cycle.

Lyrical expands the supported HW data types to include `float32`, `(u)int8`, `(u)int16`, `(u)int32`. Choose the type matching the embedded controller's native representation:

- Position encoders that report in counts: `int32` or `uint32`.
- Force-torque sensors with limited dynamic range: `float32`.
- Temperature, current sensors with native ADC width: `int16` / `uint16`.

The interface declares its storage type at construction; the controller_manager handles the conversion-free transport between hardware and controllers. Conversion to `double` happens only at the controller side if the controller code expects `double` (e.g., the `JointTrajectoryController`).

## Sources

- https://control.ros.org/rolling/doc/ros2_control/doc/release_notes.html — primary release notes including controller_manager, gripper migration, anti-windup, hooks, HW data types.
- https://control.ros.org/rolling/doc/migration/Kilted.html — Kilted-specific migration guide.
- https://control.ros.org/rolling/doc/migration/Lyrical.html — Lyrical-specific migration guide.
- https://github.com/ros-controls/ros2_control — per-tag changelogs.
