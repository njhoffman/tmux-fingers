# CLAUDE.md

tmux-fingers: a tmux plugin, in Crystal, that puts letter hints on paths, URLs,
hashes and the like in a pane and copies the one you type. This is Nick's fork
of Morantron/tmux-fingers.

## Branches

- `njhoffman` is where the fork's work goes. The live tmux runs it: it is the
  pinned submodule at `~/.config/tmux/plugins/tmux-fingers` (never edit that
  checkout).
- `master` mirrors upstream's. Nothing of ours goes there.
- Keep changes to upstream's files small and leave their formatting alone, so
  that merging upstream stays easy.

## Commands

- `just test`: unit specs, then the end-to-end checks. Run it before committing.
- `just build`, `just spec FILE`, `just e2e`, `just lint`.
- `just bench` compares speed with the last recorded run; `--save` records one.
  Never run `dev/benchmark.cr` outside Docker: it kills the user's tmux server.
- `make test` is upstream's Docker way; not needed.

More in `docs/development.md`. Other people's fixes and features worth taking
are in `docs/upstream.md`.

## How it works

`tmux-fingers.tmux` runs `load-config`, which checks the `@fingers-*` options,
saves them to `config.json` in the state directory and binds the keys. Then, for
each use (`src/fingers/commands/start.cr`):

1. A hidden `[fingers]` window is made and the target pane captured.
2. `Hinter` finds the matches and prints the hinted text to that window's tty.
3. The two panes are swapped, the prefix is turned off and the session's key
   table set to `fingers`. Every key there runs `tmux-fingers send-input ...`,
   which writes to a unix socket `start` listens on.
   Since 3.9 tmux does not wait for one to end before the next, so there they
   are numbered (`key_order.cr`).
4. `ActionRunner` runs the action, and `teardown` undoes step 3.

Between 3 and 4 the user's real pane is hidden and their keyboard is ours, so
**every way out has to reach `teardown`**.

## Gotchas

- `@fingers-*` options are classes made by macros (`src/fingers/options.cr`,
  `options/macros.cr`); defining one adds the property to `Config`. Unknown or
  invalid options are reported and skipped (before 2.9.0, and upstream: nothing
  is bound at all).
- Outside jump mode the pane is captured with `-J`: a line of input is a joined
  line, not a screen row.
- tmux's `display-message` expands `#{}`, `#()` (it runs commands) and `%`:
  anything from the screen goes through `Tmux.escape_format`.
- A drawn line wider than the pane scrolls the overlay: measure text with
  `Fingers::CharWidth`, not `size`.
- The version is in `shard.yml`. Tags are `vX.Y.Z`; the unprefixed ones are
  upstream's. A version above the installed binary's makes the plugin show its
  install wizard, which builds from source.
- Two `crystal` compiles at once can crash the compiler; run it again.
