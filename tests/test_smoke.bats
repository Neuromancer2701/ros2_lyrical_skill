#!/usr/bin/env bats

@test "bats is wired up" {
  result="hello"
  [ "$result" = "hello" ]
}
