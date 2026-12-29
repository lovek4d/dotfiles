#!/usr/bin/env zsh
source "${0:A:h}/lib.zsh"

# xcode

test_ensure_xcode_accepts_an_unaccepted_license() {
  stub xcode-select /Applications/Xcode.app/Contents/Developer
  stub xcodebuild; stub_rc xcodebuild 69; stub sudo
  load bootstrap
  __ensure_xcode >/dev/null
  assert_ok $?
  assert_called "sudo xcodebuild -license accept"
}

test_ensure_xcode_leaves_an_accepted_license_alone() {
  stub xcode-select /Applications/Xcode.app/Contents/Developer
  stub xcodebuild; stub sudo
  load bootstrap
  __ensure_xcode
  assert_ok $?
  assert_not_called "sudo"
}

test_ensure_xcode_needs_no_license_for_command_line_tools() {
  stub xcode-select /Library/Developer/CommandLineTools
  stub xcodebuild; stub_rc xcodebuild 1; stub sudo
  load bootstrap
  __ensure_xcode
  assert_ok $?
  assert_not_called "sudo"
}

test_zinit_stops_while_xcode_tools_install() {
  stub xcode-select; stub_rc xcode-select 2; stub brew; stub ginit
  load bootstrap
  __is_macos() { true; }
  zinit >/dev/null
  assert_err $?
  assert_called "xcode-select --install"
  assert_not_called "brew"
  assert_not_called "ginit"
}

# brew

test_brew_installed_formula_follows_aliases() {
  load bootstrap
  local _BREW_PFX="$(mktemp -d)"
  mkdir -p "$_BREW_PFX/opt" "$_BREW_PFX/Cellar/python@3.15/3.15.3"
  ln -s ../Cellar/python@3.15/3.15.3 "$_BREW_PFX/opt/python3"
  assert_eq "python@3.15" "$(__brew_installed_formula python3)"
  __brew_installed_formula jq
  assert_err $?
  rm -rf "$_BREW_PFX"
}

# docker

test_docker_plugins_merge_into_existing_config() {
  load bootstrap
  local HOME="$(mktemp -d)" _BREW_PFX=/brew
  mkdir "$HOME/.docker"
  echo '{"currentContext":"colima"}' > "$HOME/.docker/config.json"
  __docker_use_brew_plugins
  __docker_use_brew_plugins
  assert_eq '{"currentContext":"colima","cliPluginsExtraDirs":["/brew/lib/docker/cli-plugins"]}' \
    "$(jq -c . "$HOME/.docker/config.json")"
  rm -rf "$HOME"
}

test_docker_plugins_create_a_missing_config() {
  load bootstrap
  local HOME="$(mktemp -d)" _BREW_PFX=/brew
  __docker_use_brew_plugins
  assert_eq '{"cliPluginsExtraDirs":["/brew/lib/docker/cli-plugins"]}' \
    "$(jq -c . "$HOME/.docker/config.json")"
  rm -rf "$HOME"
}

run_tests
