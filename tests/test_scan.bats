#!/usr/bin/env bats

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/../scripts/scan-anti-patterns.sh"
  FIXTURES="$BATS_TEST_DIRNAME/fixtures"
}

@test "no findings on empty fixture" {
  TMP="$(mktemp -d)"
  cd "$TMP"
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "no_findings" ]
  rm -rf "$TMP"
}

@test "twist-on-cmd-vel detected in fixture" {
  cd "$FIXTURES/twist_on_cmd_vel"
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"teleop.cpp"* ]]
  [[ "$output" == *"[SILENT-FAIL]"* ]]
  [[ "$output" == *"twist-on-cmd-vel"* ]]
}

@test "error-code-names-bt detected in BT XML" {
  cd "$FIXTURES/error_code_names"
  run "$SCRIPT"
  [[ "$output" == *"bt.xml"* ]]
  [[ "$output" == *"[RUNTIME-CRASH]"* ]]
  [[ "$output" == *"error-code-names-bt"* ]]
}

@test "gripper-effort detected" {
  cd "$FIXTURES/gripper_controllers"
  run "$SCRIPT"
  [[ "$output" == *"gripper-effort"* ]]
  [[ "$output" == *"[BUILD-BREAK]"* ]]
}

@test "gripper-position detected" {
  cd "$FIXTURES/gripper_controllers"
  run "$SCRIPT"
  [[ "$output" == *"gripper-position"* ]]
}

@test "nav2-util-lifecycle detected" {
  cd "$FIXTURES/nav2_lifecycle_old"
  run "$SCRIPT"
  [[ "$output" == *"nav2-util-lifecycle"* ]]
  [[ "$output" == *"[BUILD-BREAK]"* ]]
}

@test "nav2-rclcpp-lifecycle detected only inside nav2_* paths" {
  cd "$FIXTURES/nav2_lifecycle_old"
  run "$SCRIPT"
  [[ "$output" == *"nav2-rclcpp-lifecycle"* ]]
}

@test "pid-antiwindup-old detected" {
  cd "$FIXTURES/pid_antiwindup"
  run "$SCRIPT"
  [[ "$output" == *"pid-antiwindup-old"* ]]
  [[ "$output" == *"[BUILD-BREAK]"* ]]
}

@test "ament-target-deps detected" {
  cd "$FIXTURES/cmake_legacy"
  run "$SCRIPT"
  [[ "$output" == *"ament-target-deps"* ]]
  [[ "$output" == *"[DEPRECATION]"* ]]
}

@test "find-package-fastrtps detected" {
  cd "$FIXTURES/cmake_legacy"
  run "$SCRIPT"
  [[ "$output" == *"find-package-fastrtps"* ]]
  [[ "$output" == *"[SILENT-FAIL]"* ]]
}

@test "events-executor-old detected" {
  cd "$FIXTURES/rclcpp_legacy"
  run "$SCRIPT"
  [[ "$output" == *"events-executor-old"* ]]
}

@test "rclcpp-qos-event-header detected" {
  cd "$FIXTURES/rclcpp_legacy"
  run "$SCRIPT"
  [[ "$output" == *"rclcpp-qos-event-header"* ]]
}

@test "subscriber-non-const detected" {
  cd "$FIXTURES/rclcpp_legacy"
  run "$SCRIPT"
  [[ "$output" == *"subscriber-non-const"* ]]
}

@test "cpp-pre20-on-lyrical detected when package.xml targets lyrical" {
  cd "$FIXTURES/cpp_pre20"
  run "$SCRIPT"
  [[ "$output" == *"cpp-pre20-on-lyrical"* ]]
  [[ "$output" == *"[BUILD-BREAK]"* ]]
}

@test "build/ install/ log/ are not scanned" {
  TMP="$(mktemp -d)"
  cd "$TMP"
  git init -q
  git config user.email "x@x" && git config user.name "x"
  echo "build/" > .gitignore
  echo "install/" >> .gitignore
  echo "log/" >> .gitignore
  mkdir -p build install log src
  cat > build/teleop.cpp <<'EOF'
#include "geometry_msgs/msg/twist.hpp"
auto pub = create_publisher<geometry_msgs::msg::Twist>("cmd_vel", 10);
EOF
  git add .gitignore && git commit -q -m "init"
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "no_findings" ]
  rm -rf "$TMP"
}
