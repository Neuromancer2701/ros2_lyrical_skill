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
