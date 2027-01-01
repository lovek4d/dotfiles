---
name: wait
description: Wait a set duration or until a wall-clock time, holding the Mac awake, then carry out a queued prompt. Use for "/wait 40m <prompt>", "/wait 1hr", "wait until 3pm then ...", or whenever work has to pause until a usage window resets.
---

# wait

Pause for a duration or until a clock time, keep the Mac awake, then do whatever
was queued behind the wait. Primary use: the Claude usage window is spent and
resets shortly, so one cheap turn arms the wait and the work runs on the fresh
window.

## Steps

### 1. Resolve the deadline to an epoch second

- **Relative**: `40m` `40min` `1h` `1hr` `2h30m` `90s`. A bare number is minutes.
- **Absolute**: `3pm` `15:30` `3:15pm`, the next occurrence (tomorrow if already
  past).

```bash
date +%s           # now
date -v+40M +%s    # 40 minutes out (BSD date)
```

More than ~6 hours out is nearly always a typo (`/wait 400m`): confirm with
AskUserQuestion before arming.

### 2. Arm the wait

One `Bash` call with `run_in_background: true`, the epoch deadline substituted in:

```bash
caffeinate -i sh -c 'until [ $(date +%s) -ge 1785350000 ]; do sleep 20; done'; echo "WAKE: wait elapsed at $(date +%H:%M:%S)"
```

Keep this shape:

- `caffeinate -i` blocks idle sleep and dies with the command, so there is
  nothing to clean up.
- The deadline is absolute because `sleep N` overshoots by however long the Mac
  was asleep.
- It runs backgrounded because the harness re-invokes the agent when it exits.
  Use this rather than Monitor.

### 3. End the turn

State the wake time in one line and stop, with no work on the queued prompt:

> Waiting until 15:30 (40m). Mac held awake; I'll pick up the refactor then.

### 4. On wake

Carry out the queued prompt without confirming or checking in. If the session was
used during the wait, account for changes already made. If nothing was queued,
say the wait is up and stop.

## Limits

- **Already hard-blocked?** The skill runs as the agent, so arm the wait before
  the window is fully spent. Once requests are rejected, run `denter <minutes>`
  from the shell: it waits with the Mac awake, then presses Enter from outside.
- **Lid closed on battery**: `caffeinate -i` will not prevent sleep, so the wake
  is late.
- **Hitting the limit again** does not self-recover. Re-arm manually.
- **macOS only.** The Linux equivalent is `systemd-inhibit --what=idle`.
