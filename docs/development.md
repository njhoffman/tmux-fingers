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
