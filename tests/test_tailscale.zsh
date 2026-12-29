#!/usr/bin/env zsh
source "${0:A:h}/lib.zsh"

_load_macos() {
  load tailscale
  __is_macos() { true; }
}

test_tsinit_connects_once_the_daemon_answers() {
  stub brew; stub sudo; stub sleep; stub tailscale
  _load_macos
  assert_eq "tailscale connected" "$(tsinit | tail -1)"
  assert_called "tailscale up"
  assert_not_called "sleep"
}

test_tsinit_stops_when_the_service_fails_to_start() {
  stub brew; stub sudo; stub_rc sudo 1; stub tailscale
  _load_macos
  tsinit >/dev/null
  assert_err $?
  assert_not_called "tailscale up"
}

test_tsinit_gives_up_when_the_daemon_never_answers() {
  stub brew; stub sudo; stub sleep; stub tailscale; stub_rc tailscale 1
  _load_macos
  tsinit >/dev/null 2>&1
  assert_err $?
  assert_not_called "tailscale up"
}

test_tsinit_does_not_claim_success_when_up_fails() {
  stub brew; stub sudo; stub_fn tailscale '[[ "$1" != up ]]'
  _load_macos
  local out; out=$(tsinit)
  assert_err $?
  [[ "$out" != *connected* ]] || __fail "claimed success: $out"
}

run_tests
