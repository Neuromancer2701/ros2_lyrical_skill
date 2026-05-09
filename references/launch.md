# launch — Deep Reference

Companion to the launch section in `SKILL.md`. Covers typical sub-path construction patterns and common pitfalls.

## Sub-path construction with mixed components

Pre-Kilted, `PathJoinSubstitution` accepted only `Substitution` instances or only string literals — mixing the two raised a runtime error. To compose a path from a package share path plus a configurable subdirectory plus a static filename, users wrapped string literals in `TextSubstitution(...)`:

```python
# Pre-Kilted boilerplate
PathJoinSubstitution([
    FindPackageShare('my_pkg'),
    LaunchConfiguration('subdir'),
    TextSubstitution(text='config'),
    LaunchConfiguration('config_file'),
])
```

Kilted accepts string literals and substitutions interleaved freely:

```python
PathJoinSubstitution([
    FindPackageShare('my_pkg'),
    LaunchConfiguration('subdir'),
    'config',                          # string literal works directly
    LaunchConfiguration('config_file'),
])
```

The behavior is equivalent — the launch system internally wraps string components in `TextSubstitution` — but the user-facing code is shorter and reads naturally.

## Common pitfalls

The most common mistake post-Kilted is leaving the wrapping `TextSubstitution` calls in place. They still work and produce identical paths, but they're noise; clean them up when touching launch files.

A subtler issue: launch configurations that resolve to absolute paths still produce absolute paths when joined. Callers that expected `PathJoinSubstitution(['/tmp', LaunchConfiguration('relpath')])` to always produce a path under `/tmp` will be surprised if the configuration value happens to be absolute. This is unchanged from pre-Kilted behavior; just a reminder.

## Sources

- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html — primary source for the Kilted launch change.
- https://github.com/ros2/launch — release notes per tag.
