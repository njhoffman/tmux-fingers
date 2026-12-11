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
just bench                  # time the working tree next to the last recorded commit
just bench --save           # and record it, once the change is committed
just bench 2.7.1 njhoffman  # time other commits, tags or branches
just bench --against v2.13.1
just bench-history [CASE]
```

Each case runs in a private tmux server of 200x50:

| Case | What |
| --- | --- |
| `start-sparse` | Key press to hints on screen, two matches |
| `whole-use-floating` | `whole-use` with `@fingers-floating-pane`, where tmux can |
| `start-dense` | The same, about 600 matches |
| `start-dense-cold` | The same, without the cached hints |
| `start-wide` | The same, CJK text and tabs, which resizes the window |
| `load-config` | Reading the options and binding the keys |
| `matches` | Listing the matches of 1,900 lines of history |
| `whole-use` | Key press to hints, and out again with the exit key |

Both versions are timed now, in turn: a run of one, a run of the other. The same
binary can differ by 10 ms from one minute to the next, so times taken apart say
little. A case counts as slower when its runs are more than 5% slower than those
next to them, and by more than chance explains; `just bench` then exits with 1.
Binaries of other commits are kept in `~/.cache/tmux-fingers-bench`.

`--save` adds the run to `dev/bench/history.jsonl`, in git, with the change
against the commit it was timed next to. Save one after any change to speed, and
with each minor release.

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

## For other programs

`tmux-fingers matches PANE` lists every match in a pane and its history, the lowest first (fzx's search uses it). Each
is a line of tab-separated fields, a tab in the text being a space:

| Field | What |
| --- | --- |
| up | Rows above the bottom of the pane |
| column | Characters before it in its row |
| length | Characters it takes on the screen |
| lines up | Rows above the last one with text |
| pattern | The name of the pattern |
| text | What would be copied: for a link, its URL |

`tmux-fingers show-match PANE UP COLUMN LENGTH` scrolls the pane to one, in copy mode, and selects it.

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
