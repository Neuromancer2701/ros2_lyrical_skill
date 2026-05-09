cmake_minimum_required(VERSION 3.20)
project(legacy)

find_package(ament_cmake REQUIRED)
find_package(fastrtps REQUIRED)
find_package(rclcpp REQUIRED)

add_executable(node src/node.cpp)
ament_target_dependencies(node rclcpp)

ament_package()
