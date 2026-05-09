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
