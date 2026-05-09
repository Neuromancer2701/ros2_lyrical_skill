#!/usr/bin/env bats

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/../scripts/detect-distro.sh"
  TMP="$(mktemp -d)"
  cd "$TMP"
}

teardown() {
  rm -rf "$TMP"
}

@test "env var ROS_DISTRO=lyrical resolves to lyrical with high confidence" {
  ROS_DISTRO=lyrical run "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == "distro=lyrical source=env confidence=high" ]]
}

@test "env var ROS_DISTRO=kilted resolves to kilted" {
  ROS_DISTRO=kilted run "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"distro=kilted"* ]]
  [[ "$output" == *"source=env"* ]]
}

@test "package.xml ros_distro attribute resolves" {
  cat > package.xml <<'EOF'
<?xml version="1.0"?>
<package format="3">
  <name>my_pkg</name>
  <version>0.0.1</version>
  <description>test</description>
  <maintainer email="x@y.com">x</maintainer>
  <license>Apache-2.0</license>
  <depend ros_distro="lyrical">rclcpp</depend>
</package>
EOF
  unset ROS_DISTRO
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"distro=lyrical"* ]]
  [[ "$output" == *"source=package_xml"* ]]
  [[ "$output" == *"confidence=high"* ]]
}

@test "env wins over package.xml" {
  cat > package.xml <<'EOF'
<?xml version="1.0"?>
<package format="3"><depend ros_distro="kilted">rclcpp</depend></package>
EOF
  ROS_DISTRO=lyrical run "$SCRIPT"
  [[ "$output" == *"distro=lyrical"* ]]
  [[ "$output" == *"source=env"* ]]
}

@test "opt-ros single distro resolves to medium confidence" {
  unset ROS_DISTRO
  FAKE_OPT="$TMP/opt/ros"
  mkdir -p "$FAKE_OPT/kilted"
  touch "$FAKE_OPT/kilted/setup.bash"
  ROS_LYRICAL_SKILL_OPT_ROS="$FAKE_OPT" run "$SCRIPT"
  [[ "$output" == *"distro=kilted"* ]]
  [[ "$output" == *"source=opt_ros"* ]]
  [[ "$output" == *"confidence=medium"* ]]
}

@test "opt-ros multiple distros: most-recent primary, others in also_installed" {
  unset ROS_DISTRO
  FAKE_OPT="$TMP/opt/ros"
  mkdir -p "$FAKE_OPT/jazzy" "$FAKE_OPT/kilted" "$FAKE_OPT/lyrical"
  touch "$FAKE_OPT/jazzy/setup.bash" "$FAKE_OPT/kilted/setup.bash" "$FAKE_OPT/lyrical/setup.bash"
  ROS_LYRICAL_SKILL_OPT_ROS="$FAKE_OPT" run "$SCRIPT"
  [[ "$output" == *"distro=lyrical"* ]]
  [[ "$output" == *"source=opt_ros"* ]]
  [[ "$output" == *"also_installed=jazzy,kilted"* ]]
}
