#!/usr/bin/env zsh
source "${0:A:h}/lib.zsh"

# scripts/cinit.py against a throwaway HOME

typeset -a RETIRED_ALLOW=(
  'Bash(env:*)' 'Bash(awk:*)' 'Bash(sed:*)' 'Bash(fd:*)' 'Bash(find:*)'
  'Bash(sort:*)' 'Bash(uniq:*)' 'Bash(rg:*)' 'Bash(bat:*)'
  'Bash(git branch:*)' 'Bash(git remote:*)' 'Bash(git diff:*)'
  'Bash(git log:*)' 'Bash(git show:*)' 'Bash(git grep:*)'
  'Bash(file:*)' 'Bash(tldr:*)'
)
typeset -a RETIRED_DENY=('Bash(sed -i:*)' 'Bash(sed --in-place:*)')
typeset -a OWNER_ALLOW=('Bash(kickflip board --site *)' 'Bash(make lint)')
typeset -a OWNER_DENY=('Bash(rm -rf:*)')

json_array() { jq -cn '$ARGS.positional' --args -- "$@"; }

## a HOME holding every retired entry, the owner's own, and stale skill links
setup_home() {
  TMP="$(mktemp -d "${TMPDIR:-/tmp}/cinit.XXXXXX")"
  mkdir -p "$TMP/.claude/skills" "$TMP/.codex/skills" "$TMP/elsewhere"
  jq -n \
    --argjson allow "$(json_array $RETIRED_ALLOW $OWNER_ALLOW)" \
    --argjson deny "$(json_array $RETIRED_DENY $OWNER_DENY)" \
    '{permissions: {allow: $allow, deny: $deny}}' > "$TMP/.claude/settings.json"
  local dir
  for dir in "$TMP/.claude/skills" "$TMP/.codex/skills"; do
    ln -s "$REPO_ROOT/configs/agents/skills/plan-build" "$dir/plan-build"
    ln -s "$TMP/elsewhere" "$dir/other"
  done
}

run_cinit() { HOME="$TMP" python3 "$REPO_ROOT/scripts/cinit.py" >/dev/null; }

## live <allow|deny> — that list in the throwaway settings, one per line
live() { jq -r ".permissions.$1[]" "$TMP/.claude/settings.json"; }

test_cinit_removes_only_retired_entries() {
  setup_home
  run_cinit; assert_ok $?
  local allow="$(live allow)" entry
  local -a lines=("${(@f)allow}")
  for entry in $RETIRED_ALLOW; do
    (( ${lines[(Ie)$entry]} )) && __fail "still allowed: $entry"
  done
  for entry in $OWNER_ALLOW 'Bash(git remote show:*)' 'Bash(git remote get-url:*)'; do
    (( ${lines[(Ie)$entry]} )) || __fail "not allowed: $entry"
  done
  assert_eq "${(F)OWNER_DENY}" "$(live deny)"
  rm -rf "$TMP"
}

test_cinit_drops_links_to_removed_skills() {
  setup_home
  run_cinit; assert_ok $?
  local dir
  for dir in "$TMP/.claude/skills" "$TMP/.codex/skills"; do
    [[ -L "$dir/plan-build" ]] && __fail "link left: $dir/plan-build"
    [[ -L "$dir/other" ]] || __fail "foreign link removed: $dir/other"
    [[ -f "$dir/wait/SKILL.md" ]] || __fail "skill not linked: $dir/wait"
  done
  rm -rf "$TMP"
}

test_cinit_second_run_changes_nothing() {
  setup_home
  run_cinit; assert_ok $?
  local before="$(cat "$TMP/.claude/settings.json"; ls -lR "$TMP/.claude/skills" "$TMP/.codex/skills" | awk '{print $NF}')"
  run_cinit; assert_ok $?
  assert_eq "$before" "$(cat "$TMP/.claude/settings.json"; ls -lR "$TMP/.claude/skills" "$TMP/.codex/skills" | awk '{print $NF}')"
  rm -rf "$TMP"
}

run_tests
