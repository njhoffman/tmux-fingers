# Development

Needs Crystal 1.18 or newer with shards, tmux, and optionally `just` and
`shellcheck`.

```
shards install
just build     # bin/tmux-fingers
just test      # unit specs, then the end-to-end checks
just lint
```

## Tests

- `spec/lib`, `spec/tmux_spec.cr`: unit specs, no tmux. They keep their state in
  the temporary directory.
- `spec/e2e/run.sh`: the built binary in a private tmux server, with a client in
  a second one so that keys can be typed. It never touches your own tmux, state
  or shell history. `spec/e2e/lib.sh` has the helpers: `e2e_start FILE [OPTION
  VALUE]...` shows a file in a pane, then `enter_fingers`, `press`, `check`.
- A fix to anything that involves keys, panes or teardown gets an end-to-end
  check: unit specs cannot see those.

## Benchmarks

```
just bench                  # time the working tree, compare with the last run
just bench --save           # and record it, once the change is committed
just bench 2.7.1 njhoffman  # time other commits, tags or branches
just bench-history [CASE]
```

Needs hyperfine and jq. Each case runs in a private tmux server of 200x50:

| Case | What |
| --- | --- |
| `start-sparse` | Key press to hints on screen, two matches |
| `start-dense` | The same, about 600 matches |
| `start-dense-cold` | The same, without the cached hints |
| `start-wide` | The same, CJK text and tabs, which resizes the window |
| `load-config` | Reading the options and binding the keys |

Runs are kept in `dev/bench/history.jsonl`, in git, and compared only with runs
on the same processor. A case counts as slower when its median is up by more
than 10% and by more than chance explains; `just bench` then exits with 1. Save
a run after any change to speed, and with each minor release. A busy machine
gives noisy numbers: `load` in the record says how busy it was.

Do not run upstream's `dev/benchmark.cr`: it kills your tmux server.

## Where things are

| Path | What |
| --- | --- |
| `tmux-fingers.tmux`, `install-wizard.sh` | Plugin entry point; getting the binary |
| `src/fingers/commands/` | `load-config`, `start`, `send-input`, `info`, `version` |
| `src/fingers/hinter.cr` | Finds matches, hands out hints, prints the lines |
| `src/fingers/match_formatter.cr` | Draws one match with its hint |
| `src/fingers/view.cr`, `state.cr` | Keys typed so far, multi mode |
| `src/fingers/action_runner.cr` | Copy, open, paste, jump, commands |
| `src/fingers/options*` | The `@fingers-*` options |
| `src/fingers/constants.cr` | Built-in patterns, keyboard layouts |
| `src/huffman.cr` | Shortest hints for the number of matches |
| `src/tmux.cr` | tmux commands |

State is in `${XDG_STATE_HOME:-~/.local/state}/tmux-fingers`: `fingers.log`, and
per tmux server `tmux-PID/` with `config.json`, `fingers.sock`, `action-stderr`
and cached hints.

## Merging upstream

```
git fetch upstream
git switch master && git merge --ff-only upstream/master
git switch njhoffman && git merge master
just test
```

`CHANGELOG.md` will conflict at the top: upstream's new version goes below the
fork's.

## Releasing

Bump `version` in `shard.yml`, move the Unreleased entries of `CHANGELOG.md`
under the new version, commit, and tag `vX.Y.Z` (annotated). `dev/release.cr` is
upstream's and does not fit the fork.
