# The allow list holds reads, and retired entries are named

An entry in `configs/claude-permissions.json` is for a command that should run
unasked. A command that can write a file or run another program stays off the
list, even when its usual use is a read: a rule matches how a command starts, so
it cannot tell the read form from the write form. Run with only the repo's rules
in Claude Code 2.1.358, `sort -o`, `uniq in out`, `fd -x`, `rg --pre` and
`git branch -D` all ran unprompted under their entries. Claude Code still runs
many plain reads unasked without an entry.

The list has no deny rules. The `sed -i` and `sed --in-place` rules were passed
by `sed -E -i`, and with `sed` off the allow list an in-place edit goes through
the normal permission check.

## Consequences

- `cinit` adds entries to the live settings, which also hold entries added on
  that machine, so it cannot drop whatever the repo no longer lists. It removes
  only what the `retired` lists name. An entry taken off `allow` or `deny` goes
  in `retired`, and one put back comes out of it.
