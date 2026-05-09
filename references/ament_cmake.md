# ament_cmake / colcon — Deep Reference

Companion to the ament_cmake / colcon section in `SKILL.md`. Covers the `target_link_libraries` migration with imported-target naming conventions and multi-Python-package layouts.

## `target_link_libraries` migration walkthrough

Pre-Kilted convention used `ament_target_dependencies(target dep1 dep2 ...)` to express linkage and include-path dependencies in one call. The macro was a thin wrapper around `find_package(...)` + manual setting of `target_include_directories` and `target_link_libraries`. It was simple but pre-modern-CMake: dependencies leaked into transitive consumers in unintuitive ways, and the macro fought with users who wanted PUBLIC vs PRIVATE control.

Kilted onwards prefers modern CMake imported targets with explicit `target_link_libraries(target PUBLIC|PRIVATE|INTERFACE imported::target ...)`. ROS-core packages have migrated to provide imported targets following a consistent naming convention:

```cmake
# rclcpp
find_package(rclcpp REQUIRED)
target_link_libraries(my_node PUBLIC rclcpp::rclcpp)

# std_msgs (and other message packages — note the typesupport suffix)
find_package(std_msgs REQUIRED)
target_link_libraries(my_node PUBLIC std_msgs::std_msgs__rosidl_typesupport_cpp)

# geometry_msgs
find_package(geometry_msgs REQUIRED)
target_link_libraries(my_node PUBLIC geometry_msgs::geometry_msgs__rosidl_typesupport_cpp)

# rclcpp_lifecycle
find_package(rclcpp_lifecycle REQUIRED)
target_link_libraries(my_node PUBLIC rclcpp_lifecycle::rclcpp_lifecycle)

# nav2 (Lyrical+ — for plugins)
find_package(nav2_ros_common REQUIRED)
target_link_libraries(my_planner PUBLIC nav2_ros_common::nav2_ros_common)
```

Naming conventions:

- For runtime libraries: `<package>::<library>`. Most packages export a single library matching their name, so `rclcpp::rclcpp` works.
- For message/service/action typesupport: `<pkg>::<pkg>__rosidl_typesupport_cpp`. The double-underscore is intentional — it's the artifact name from the message generator.
- For C-language typesupport (rare; mostly internal): `<pkg>::<pkg>__rosidl_typesupport_c`.

## Multi-Python-package layouts

Lyrical lifts the previous one-call-per-CMake-package limit on `ament_python_install_package`. A typical layout for a package shipping both C++ and several Python helper modules:

```
my_pkg/
├── CMakeLists.txt
├── package.xml
├── include/my_pkg/                # C++ headers
├── src/                            # C++ sources
├── python/
│   ├── my_pkg/
│   │   ├── core/__init__.py        # importable as my_pkg.core
│   │   ├── utils/__init__.py       # importable as my_pkg.utils
│   │   └── tools/__init__.py       # importable as my_pkg.tools
└── test/
```

`CMakeLists.txt`:

```cmake
ament_python_install_package(my_pkg/core PACKAGE_DIR python/my_pkg/core)
ament_python_install_package(my_pkg/utils PACKAGE_DIR python/my_pkg/utils)
ament_python_install_package(my_pkg/tools PACKAGE_DIR python/my_pkg/tools)
```

This is preferred over creating three separate ROS packages purely to ship three Python sub-packages.

## Sources

- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html — multi-Python-package, ament_mypy strict.
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html — `ament_target_dependencies` deprecation, rmw_test_fixture.
- https://github.com/ament/ament_cmake — release notes.
