# tmux-fingers task list

From a full scan on 2026-12-11: every source file, the specs and CI, all open
upstream issues and pull requests, the closed ones still relevant, and the
branches of every fork with recent commits (`docs/upstream.md` has that survey).
Items marked **Decision** wait for an answer from Nick; the rest can be picked
up as they are.

Reviewed: 2026-12-11

Priority: `(p1)` urgent, `(p2)` normal, `(p3)` low.
Categories: bug feature refactor docs test chore perf

## 1. Release and install

- [x] **Roll 2.9.0 out to the live plugin, here and on charon.** (p1) [chore] (added 2026-12-11) (done 2026-12-11 07:41)
  Tmux config 0.69.0 pins it; built and reloaded on both.
- [x] **The install wizard downloads upstream's binary.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 07:47) `install-wizard.sh`
  fetches the newest Morantron release (or brew formula). That binary knows neither `hint-position before` nor
  `:jump:`, so `load-config` rejects the whole config. It appears whenever `shard.yml` is newer than the binary.
  Either publish the fork's own binaries and download the one for `shard.yml`'s version, or only offer to build from
  source (recommended: no release pipeline to keep up).
- [x] **A GitHub release of the fork runs upstream's pipeline.** (p2) [chore] (added 2026-12-11) (done 2026-12-11 07:47)  It builds binaries but no longer tries to bump upstream's Homebrew formula; it uses retired
  actions (`upload-release-asset@v1.0.1`). `dev/release.cr` assumes a `develop` branch and unprefixed tags.
- [x] **CI does not run on the fork's branch.** (p2) [chore] (added 2026-12-11) (done 2026-12-11 07:38) `pull_request.yml` runs on pushes to
  `develop` and `master` only; `njhoffman` is neither. Add it, and the end-to-end checks, over the tmux versions
  `spec/install-tmux-versions.sh` builds.
- [x] **shard.yml asks for Crystal 1.19, this machine has 1.18.2.** (p3) [chore] (added 2026-12-11) (done 2026-12-11 10:20) It builds and passes,
  but CI and the Dockerfile use 1.19. 1.18 is also what keeps WSL1 working (upstream #174).

## 2. Reliability

- [x] **`:jump:` misses on wrapped lines and repeated matches.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 07:38) Found by reading, not yet
  reproduced. Outside jump mode `start.cr` captures with `-J`, so a target's line index counts joined lines while the
  cursor moves over screen rows; and repeats share a hint whose target is the last one. The live config binds it
  to alt-hint. Convert joined offsets to rows with `CharWidth` and the pane width.
- [x] **A dead helper shell hangs fingers for good.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:38) `Tmux::Shell#exec` reads in a fiber;
  at end of file `read_line` raises there and the main fiber waits on the channel forever, so teardown never runs.
  Send the error through the channel.
- [x] **SIGKILL still loses the prefix and the pane.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:38) Since 2.8.0 a key gets the keyboard
  back, but the prefix stays `None` and the pane stays in the `[fingers]` window. Save both to a file at start and let
  `send-input` (or the next start) restore them. Upstream #186.
- [x] **Two fingers at once fight over the socket and the prefix.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:38) A second client or
  session that starts fingers unlinks the first one's socket and records the prefix as `None`. Refuse the second start,
  or name the socket per client.
- [x] **One bad option silently disables everything.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:38) `load-config` prints to nowhere and
  exits before binding keys (upstream #179, where it looked like a dead plugin). Show it with `display-message`, and
  skip only the bad option.
- [x] **Patterns are only checked one by one.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:38) Two valid patterns can fail once joined
  with `|`, which shows up in the log when fingers starts. Compile the joined pattern in `load-config` too.
- [x] **`:open:` breaks on quotes and spaces.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:38) The match goes through
  `xargs xdg-open`, which splits on spaces and rejects a lone quote. Pass it as an argument. (The live config has its
  own ctrl action.)
- [x] **State directories pile up.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:38) One `~/.local/state/tmux-fingers/tmux-PID` per tmux
  server, never removed (10 here, 9 of dead servers), and a reused PID picks up an old config. Delete those of dead
  servers in `load-config`.
- [x] **Check that a zoomed pane keeps its copy-mode scroll.** (p3) [test] (added 2026-12-11) (done 2026-12-11 08:20) 2.9.0 scrolls it back (after
  joonhyungkimweb 78b0825a), and the end-to-end checks test it.
- [x] **start assumes tmux 3.3a.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 07:38) `Tmux.new("3.3a")` is hard-coded, so on 3.0, which the
  README supports, `swap-pane -Z` is used anyway. `config.tmux_version` has the real one.
- [x] **Paths with spaces break the plugin.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 07:38) `tmux-fingers.tmux`, `install-wizard.sh` and
  the bindings in `load_config.cr` leave the directory unquoted; shellcheck lists them.
- [x] **`~` in an action is not expanded.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 07:38) Promised in upstream #162; the action runs
  without a shell. Expand a leading `~/`.
- [x] **Cancelling could run the action with nothing picked.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 07:22)
  Escape after the first letter of a two-letter hint, or q with picks in multi mode, ran the action on an empty match:
  it emptied the clipboard, or pasted the last buffer with `:paste:`.
- [x] **A crash or a signal stranded the pane and the keyboard.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 07:22)
  Upstream #186, PR 185.
- [x] **A session's own prefix became the global one.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 07:22)
- [x] **Keys typed right after starting were lost.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:22) The key table
  was switched before the socket listened.
- [x] **Jump landed on the wrong column below an empty first line.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:22)
  Upstream #142.
- [x] **CJK text scrolled the overlay.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:22) Upstream PR 180.
- [x] **The copied notification never showed.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:22) It compared a
  boolean with `"1"`. Its text is now escaped: tmux would have run a `#(command)` found on screen.
- [x] **wl-copy was picked under X.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:22)
- [x] **Paths and URLs took the sentence's full stop.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:22)
  Upstream #187.
- [x] **An empty custom pattern disabled all hints.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:22)
  Upstream #181.
- [x] **Actions failed in a deleted directory.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 07:22)
- [x] **State ignored XDG_STATE_HOME.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 07:22) The shard read
  `XDG_DATA_HOME` for it; it is no longer a dependency.

## 3. Features

- [x] **Hint the commands Claude gives to run.** (p1) [feature] (added 2026-12-11) (done 2026-12-11 07:22) Claude's global
  instructions (`~/.shell/claude/CLAUDE.global.md`, shell 0.213.0) have it write them as `$> COMMAND <$` on one line;
  `@fingers-pattern-command` in the tmux config (0.68.0) hints the command alone. Commands over about 70 columns go
  in a script, since Claude Code wraps lines itself and fingers matches line by line.
- [x] **Search every match of the pane in fzf, scrollback included.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 08:10) A hotkey that
  captures the active pane with its history, runs the patterns over it and lists the matches in `fzf-tmux`, each
  labelled with how many lines up it is and the pattern it belongs to. Moving in the list scrolls the pane there in
  copy mode and highlights the match. Needs: the joined pattern to say which alternative matched (a named group per
  pattern), and an fzf `focus` binding that drives copy mode (`goto-line`, then select the match). fzf has to be a
  split, not a popup covering the pane. Upstream #169 asks for part of it. extrakto (ctrl-e, and Space in fingers
  mode) is close but has no labels and does not jump. Nick wants it on alt-o, integrated with fzx.
  `tmux-fingers matches` and `show-match` (2.11.0) and the `fingers` mode of fzx's capture module
  (0.165.0), which opens in a split as the popup of alt-o covers the pane.
- [x] **Turn patterns on and off while running.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 07:56) For the user's and the built-in ones.
  Today it takes an edit of `@fingers-enabled-builtin-patterns` and a reload, and custom ones cannot be turned off
  at all. `config.patterns` already holds both by name. Proposal: a key in fingers mode opens a menu of the patterns
  with their state, and toggling one redraws the hints. It lasts for the session, and
  can be saved for good (Nick).
- [x] **`?` shows the keys, like which-key.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 07:38) In fingers mode, a list of the keys that
  are not hints: Tab, q/Escape/C-c, Space, and what ctrl, shift and alt do with a hint, with their configured actions.
  The key is bound, and `toggle-help` does nothing since the 2.0 rewrite (upstream #141). Any key closes it.
  Build the list from the bindings so that it cannot go stale.
- [x] **Hint OSC 8 hyperlinks.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 08:16) Upstream #182, PR 184. The newest version is noamsto's
  `feat/1-hint-osc-8-hyperlinks-across-hard-wrappe`, which also follows links over wrapped rows. Touches `hinter.cr`
  where `hint-position before` does. Written anew and smaller: tmux only tells the first row of a wrapped link.
- [x] **Copy the whole line.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 07:38) Upstream #172: a `:copy-line:` action. `Target` already
  has the line index.
- [x] **Give PANE_ID to actions.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 07:38) Upstream PR 189, two lines. `copy-push.sh` already
  takes a pane.
- [x] **Put the easiest letters first.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 07:47)  it changes which letters show up.
  Hints are taken from the end of the alphabet, so two matches get `y` and `b`, the hardest. Upstream PR 188 fixes it
  and adds `@fingers-alphabet-override`.
- [x] **A mistyped letter leaves an empty screen.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 07:38) A letter that starts no hint hides
  them all and nothing but Escape works. Ignore it, and let Backspace take back the last letter.
- [x] **List hyperlinks in `tmux-fingers matches`.** (p3) [feature] (added 2026-12-11) (done 2026-12-11 08:20) fzx's list lacks them.
- [x] **Draw hints in a floating pane.** (p3) [feature] (added 2026-12-11) (done 2026-12-11 10:20) Upstream's `floating-panes-support` replaces
  the pane swap, and with it every stranded-pane bug. It needs a tmux fork's `new-pane`; check whether the local
  `next-3.9` has it.
- [x] **Dim the typed part of a hint.** (p3) [feature] (added 2026-12-11) (done 2026-12-11 08:20) After xuyangy 82852e86.
- [x] **Smaller ideas from forks.** (p3) [feature] (added 2026-12-11) (done 2026-12-11 10:20) Jump to any typed text (inzeets dedd9f5d), mouse picks (rohitjagan ee0fcde3), mnemonic hints (hvalec427 89c99735),
  256-color and more styles (xuyangy 05715cde). See `docs/upstream.md`.
- [x] **Compare with the Rust port.** (p3) [chore] (added 2026-12-11) (done 2026-12-11 10:20) martintrojer/tmux-fingers-rs tracks upstream with
  live tmux tests and prebuilt binaries, without this fork's two features.

## 4. Speed

- [x] **load-config starts about 90 tmux processes.** (p2) [perf] (added 2026-12-11) (done 2026-12-11 07:38) One per key, plus one per option,
  twice. twio142 03f26ac6 writes them to a file and sources it once; 0.99 s here (`just bench`, 2.8.0).
- [x] **start makes a dozen tmux calls in a row.** (p3) [perf] (added 2026-12-11) (done 2026-12-11 08:48) xuyangy bbe92e92 batches them. The
  listening part of that commit is in 2.8.0.

- [x] **Track speed over time.** (p2) [test] (added 2026-12-11) (done 2026-12-11 07:33) `just bench`, with the history
  in `dev/bench/history.jsonl`.
- [x] **The benchmark misses what matters.** (p2) [test] (added 2026-12-11) (done 2026-12-11 10:10) The same binary differs by 10 ms from run to
  run, as versions are timed minutes apart: alternate them. It also stops before the keys are taken and never times
  the way out: 2.13.1 took a whole use from 91 to 61 ms and it showed nothing.
- [x] **Try a release build.** (p2) [perf] (added 2026-12-11) (done 2026-12-11 08:16) The wizard and the benchmark build with `--production` only,
  which does not optimize; `--release` is what upstream's downloads use. It is worth 20 ms of 62 on a dense screen: used by the
  wizard, `just bench` and the tmux config's plugins.sh.

## 5. Tests and cleanup

- [x] **Hinter specs assert nothing.** (p2) [test] (added 2026-12-11) (done 2026-12-11 07:38) The four older cases in `hinter_spec.cr` only check
  that nothing raises, and two never call `run`.
- [x] **The end-to-end checks fail under load.** (p1) [test] (added 2026-12-11) (done 2026-12-11 08:48) They wait fixed times, and keys typed
  quickly can overtake each other. Wait for what should happen instead (Nick).
- [x] **Run the end-to-end checks on older tmux.** (p3) [test] (added 2026-12-11) (done 2026-12-11 08:48) They use the installed one. The README
  promises 3.0. They pass on 3.0a to 3.6a, and CI runs them on all.
- [ ] **Remove what the 2.0 rewrite left.** (p3) [chore] (added 2026-12-11) `spec/provisioning/` (Travis, bundler),
  `spec/stubs/`, most of `spec/conf/`, unused helpers in `tmux.cr`, `commands/base.cr`. Upstream files: removing them
  makes later merges harder, so best offered upstream.
- [ ] **Format the sources.** (p3) [chore] (added 2026-12-11) `crystal tool format --check` fails on most upstream files.
  Same trade-off.
- [x] **Add end-to-end checks.** (p1) [test] (added 2026-12-11) (done 2026-12-11 07:22) `spec/e2e/run.sh`, 24 checks in
  private tmux servers; 16 failed before the fixes.
- [x] **Write the project docs.** (p2) [docs] (added 2026-12-11) (done 2026-12-11 07:24) `CLAUDE.md`, `TODO.md`,
  `docs/development.md`, `docs/upstream.md`, and the fork's options in the README.
