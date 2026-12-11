# tmux-fingers task list

From three full scans on 2026-12-11. The first took in every source file, the specs
and CI, upstream's issues and pull requests, and the branches of every fork with
recent commits (`docs/upstream.md` has that survey); the second went over them
again, tried the suspected bugs out, and added tmux-thumbs and its forks; the
third read 2.17.2 and found nothing new upstream. *Reproduced* means seen in a
private tmux server. Items marked **Decision** wait for an answer from Nick; the rest can be picked up as
they are.

Reviewed: 2026-12-11

Priority: `(p1)` urgent, `(p2)` normal, `(p3)` low.
Categories: bug feature refactor docs test chore perf

## 3. How it looks and what it does

- [x] **Keep the pane's colors behind the hints.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 11:15) Everything is drawn in one backdrop
  color, so diffs and test results lose theirs. The second most wanted thing in tmux-thumbs (#65, PR 148); sencer's
  fork dims the colors instead of dropping them. `capture-pane -e` has them and `Hyperlinks.parse` already strips them.
- [x] **Select a match in copy mode instead of copying it.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 11:15) For a match a few
  characters off: adjust, then copy (tmux-thumbs #146). A `:select:` action; `CopyMode.show` does it for fzx.
- [ ] **Hints in every pane of the window.** (p3) [feature] (added 2026-12-11) tmux-thumbs #165. Large: the pane swap,
  `SavedState` and the hint letters are all for one pane.
- [x] **Colors by pattern.** (p3) [feature] (added 2026-12-11) (done 2026-12-11 11:15) URLs, paths and hashes told apart, as aaronedev's
  tmux-thumbs fork does.
- [x] **Several picks, one action each.** (p3) [feature] (added 2026-12-11) (done 2026-12-11 11:15) They are joined with spaces. tmux-thumbs runs
  `@thumbs-multi-command` per pick; at least let the separator be a new line.
- [x] **Own alphabet.** (p3) [feature] (added 2026-12-11) (done 2026-12-11 11:15) What is left of upstream PR 188, and of tmux-thumbs PR 173.
- [x] **Make floating panes the default?** (p3) [feature] (added 2026-12-11) (done 2026-12-11 11:15) No: timed
  (`whole-use-floating`), they take 1 to 2 ms more, and they need tmux's development version.
- [x] **Space does nothing by itself.** (p3) [refactor] (added 2026-12-11) (done 2026-12-11 11:15) `fzf` was bound by `load-config` and ignored in
  `view.cr`. Removed; the tmux config's extrakto binding stays.
- [x] **An action for each pattern.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 12:39) **Decision**: URLs open, hashes `git show`, the rest is
  copied. At the least give actions the pattern's name in the environment; or `@fingers-main-action-NAME`, as highlights
  have.
- [x] **Without a display, copying reports a failure.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 12:39) *Reproduced*: with no `DISPLAY`, as over
  ssh, `wl-copy` or `xclip` is still run and "the action failed" shows, though tmux's buffer got the text. Skip them.
- [x] **Several picks and `:copy-line:`, `:select:` or `:jump:`.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 12:39) The first copies only the matches
  and `:select:` does nothing (both *reproduced*; `:jump:` by reading), as `process_result` looks up a hint and there is
  none. Copy the lines; for the others use the last pick. `HINT` and `MATCH_LINE` are missing too.
- [x] **Tell when several are being picked.** (p3) [feature] (added 2026-12-11) (done 2026-12-11 12:39) Nothing on the screen shows that Tab was pressed,
  or how many are picked.
- [x] **Old line drawing shows as letters.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 12:39) *Reproduced*: programs that use the terminal's
  alternate character set have `lqqk` for their boxes. `Hyperlinks.parse` drops the switches to it.

## Completed

### Options and patterns (completed 2026-12-11)

- [x] **One's own pattern loses to a built-in one of that name.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 12:39) *Reproduced*:
  `@fingers-pattern-url` is ignored without a word, as `add_builtin_patterns` writes over it.
- [x] **A dash in a pattern's name becomes an underscore.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 12:39) *Reproduced*: `@fingers-pattern-my-pat`
  is "unknown" to `--patterns my-pat`, and one named `git-status` is added beside the built-in. Take either.
- [x] **`on` means off.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 12:39) *Reproduced*: `@fingers-hyperlinks on` and `yes` turn it off, as only `1`
  and `true` are true. Take tmux's words, and report anything else. A spec states today's behavior.
- [x] **Plain words are hinted as kubernetes.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 12:39) *Reproduced*: `node_modules`, `eventually`,
  `podcast`, `secretary`, `services`. Ask for a `/` or a word boundary, and escape its dots.
- [x] **Hex colors and more styles.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 12:39) *Reproduced*: `fg=#ff8800`, `fg=brightred`, `underline`
  and `strikethrough` are refused, though the README promises tmux's syntax; `colour999` is taken.
- [x] **Old keys stay bound after a reload.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 12:39) *Reproduced*: after changing `@fingers-key` both
  work. Remember what was bound, and unbind it. The same goes for keys dropped from the fingers table.
- [x] **No way to have no jump key.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 12:39) *Reproduced*: an empty `@fingers-jump-key` only logs `unknown
  key`. Leave it unbound, and show the error for a key that is really wrong.
- [x] **Git status misses some.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 12:39) *Reproduced*: a submodule keeps ` (new commits, modified
  content)`; the branch in `ahead of 'origin/x'` is not hinted as a branch.
- [x] **More to hint.** (p3) [feature] (added 2026-12-11) (done 2026-12-11 12:39) `host:port` as one (`localhost:3000` gives `3000`), ticket numbers
  (`ABC-123`), ARNs, `name@version` (taken for an email), quoted paths with spaces, `Makefile` and other well-known
  names without a dot.
- [x] **Let `n` be a hint letter.** (p3) [feature] (added 2026-12-11) (done 2026-12-11 12:39) It is left out since the rewrite, and no key uses it. From
  TommyAmberson's fork; one letter more means fewer two-letter hints.

### Speed, tests and docs (completed 2026-12-11)

- [x] **`just lint` always fails.** (p2) [chore] (added 2026-12-11) (done 2026-12-11 12:39) On shellcheck notes about the checks' own `eval` strings
  (SC2016), so a real finding would go unseen. Turn that one off in `spec/e2e`.
- [x] **CI stops at the first tmux version that fails.** (p3) [test] (added 2026-12-11) (done 2026-12-11 12:39) And takes six minutes: the versions run one
  after the other. Use a matrix. Some checks take 30 s though they pass; find what they wait for.
- [x] **Benchmark `matches`.** (p3) [test] (added 2026-12-11) (done 2026-12-11 12:39) `just bench` leaves it out, and fzx waits for it: 0.7 s for 50,000
  lines, plus the capture.
- [x] **Test the bugs above in the drawing and the actions.** (p3) [test] (added 2026-12-11) (done 2026-12-11 12:39) The specs use a fake tmux, so odd
  directories, modes and window changes need end-to-end checks.
- [x] **`docs/upstream.md` points at finished items.** (p3) [docs] (added 2026-12-11) (done 2026-12-11 12:39) It still has things "in `TODO.md`" that were
  done in 2.16.0 and 2.17.0, or dropped.

### Reliability (completed 2026-12-11)

- [x] **Keys typed quickly arrive out of order on the newest tmux.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 12:26) *Reproduced*: since its commit
  `882528c64` (2026-12-09) a key's `run-shell` no longer makes the next key wait. Number the keys.
- [x] **Nothing happens in a directory with a quote in its name.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 12:26) *Reproduced* with `a"b`:
  `PANE_FORMAT` puts `pane_current_path` in JSON as it is, so parsing it fails. The `TODO` in `to_tmux_string` is this.
- [x] **A start that fails early says nothing.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 12:26) *Reproduced* with the one above: what is raised
  before the hints show only reaches the log. Show a message, as the later errors do.
- [x] **Over `view-mode` and the tree, the hints are for the text underneath.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 12:26) *Reproduced* with a
  `run-shell`'s output and `choose-tree`. `capture-pane -M` has the mode's screen since tmux 3.6; before that, say so.
- [x] **A slow pattern stops `matches`, so fzx's list is empty.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 12:26) *Reproduced* with `(x+x+)+y`:
  `match limit exceeded`. 2.15.0 made `start` go on without the pattern, not `MatchList`.
- [x] **A slow `@fingers-exclude-N` closes fingers mode.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 12:26) *Reproduced*. `drop_failing_patterns`
  does not try it. By reading, not reproduced: the regexes of `@fingers-highlight-style-NAME` have the same hole.
- [x] **After an update every option is at its default until a reload.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 12:26) *Reproduced*: a
  `config.json` without a newer option fails to load as a whole. Give the properties their defaults when reading it.
- [x] **Going to another window leaves the keyboard taken.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 12:26) *Reproduced* with a script's
  `select-window`: every key goes to hints nobody sees, until q. Leave, as on a detach.
- [x] **In a small pane the pattern menu works unseen.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 12:26) *Reproduced* in 9 columns: nothing is
  drawn, but a letter turns a pattern off. The help takes a key unseen too. Show a message instead.
- [x] **The window's name changes while hints show.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 12:26) *Reproduced* with `automatic-rename`: `sleep`
  becomes `tmux`. Turn it off for that window meanwhile, and put it back.
- [x] **A `TMUX` without commas crashes every command.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 12:26) *Reproduced* with an empty one, even for
  `version`: `Dirs::TMUX_PID` takes the second field.
- [x] **A development tmux may not be recognised.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 12:26) By reading: `tmux master` has no number, and
  `tmux_version_to_semver` raises. Take it as the newest.
- [x] **The log only grows.** (p3) [chore] (added 2026-12-11) (done 2026-12-11 12:26) Start anew above some size. `action-output` is also readable by
  other users of the machine, and can hold what an action printed.

### Tests (completed 2026-12-11)

- [x] **Test what only the end-to-end checks touch, or nothing.** (p2) [test] (added 2026-12-11) (done 2026-12-11 11:51) The view, the actions,
  the options and `load-config` have few unit specs or none.

### Reliability (completed 2026-12-11)

- [x] **`start` outlives its tmux server.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 11:24) When tmux ended while the hints showed, the
  process waited for ever for a key; the end-to-end checks left dozens.

### Speed, tests and docs (completed 2026-12-11)

- [x] **Long lines of dashes are slow.** (p3) [perf] (added 2026-12-11) (done 2026-12-11 11:01) 8,000 characters without a match take 58 ms, 12,000
  with one nothing. It was `path` and `kubernetes-pod`.
- [x] **CI misses the benchmark's tests and has a dead job.** (p3) [chore] (added 2026-12-11) (done 2026-12-11 11:15) `dev/bench/bench_test.py` is
  not run; the `benchmark` job only runs in upstream's repo, so it stays.
- [x] **test-progress sees no single tests.** (p3) [test] (added 2026-12-11) (done 2026-12-11 11:15) `just test` gives no results per test, so a
  run shows no progress. Print TAP from the end-to-end checks.
- [x] **Document `matches` and `show-match`.** (p3) [docs] (added 2026-12-11) (done 2026-12-11 11:15) fzx depends on their output, and only the
  source describes it.

### What gets hinted (completed 2026-12-11)

- [x] **URLs keep the characters around them.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 11:01) *Reproduced*: `<https://a.b/c>` keeps `>`
  and a URL in backticks keeps one, while `/wiki/A_(b)` loses `(b)`. Balance the brackets, as tmux-thumbs' PR 176 and
  svart's fork do.
- [x] **Paths stop at `+`, `[` and `%`.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 11:01) *Reproduced*: `/usr/include/c++/13/new`
  gives two matches, `app/[id]/page.tsx` gives `/page.tsx`. tmux-thumbs allows brackets.
- [x] **Hex patterns match inside words.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 11:01) *Reproduced*: `sha` hints `feedbac` in
  "feedback" and `defaced`. Ask for word boundaries and a digit.
- [x] **More built-in patterns.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 11:01) Missing: IPv6, email, hex colors, `s3://` and
  `postgres://` URLs, capital-letter UUIDs, `renamed:` in git status. tmux-thumbs has IPv6, colors, markdown URLs and
  docker digests. Each can be turned off with `,`.
- [x] **File names without a directory.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 11:01) `README.md` gets no hint. Check names against
  the pane's directory, so that only real files do; hellohake's tmux-thumbs fork goes by the look of them.
- [x] **`file:line` as one match.** (p2) [feature] (added 2026-12-11) (done 2026-12-11 11:01) `src/a.cr:12:3` copies only the path. With the line
  kept, `fingers-open.sh` could open the editor there; upstream's `vim-like-actions` branch has the idea.
- [x] **Patterns to leave out.** (p3) [feature] (added 2026-12-11) (done 2026-12-11 11:01) An `@fingers-exclude-*` for text never to hint, such as
  the prompt or clock times (flexphere's tmux-thumbs fork).
- [x] **Join paths and URLs that a program wrapped itself.** (p3) [feature] (added 2026-12-11) (done 2026-12-11 11:01) `-J` only joins what tmux
  wrapped; Claude Code breaks lines with an indent. Simplest is xuyangy 653e5873: in multi mode Enter joins the picks
  with no space. Guessing at it (markx b469ea02, hellohake's tmux-thumbs fork) joins lines that don't belong together.

### Reliability (completed 2026-12-11)

Those marked *reproduced* were seen in a private tmux server or a test program on 2026-12-11.

- [x] **An emoji with U+FE0F (the red heart, the warning sign) scrolls the hints off the screen.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 10:56) *Reproduced*: the top
  row disappears and an empty one shows below the emoji's. `CharWidth` counts a character followed by U+FE0F as one
  column where tmux draws two, so the row is padded one too far and wraps. Joined emoji (with U+200D) need the same check.
- [x] **An action that prints after fingers ends gets I/O errors.** (p1) [bug] (added 2026-12-11) (done 2026-12-11 10:56) *Reproduced*: its
  output is a pipe nobody reads once `tmux-fingers` exits, so a script with `set -e` stops half-way. Send it to a file
  or `/dev/null`.
- [x] **Shrinking the window while hints show blanks them.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 10:56) *Reproduced* from 80x24 to
  60x20: they scroll away and only leaving brings the text back. Redraw on a resize, or leave fingers mode.
- [x] **A pattern that hits PCRE's match limit stops fingers silently.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 10:56) *Reproduced* with
  `(x+x+)+y`: the log has `match limit exceeded`, the screen nothing. Name the pattern in a message, and go on without
  it. Upstream #113 saw it with the built-in ones.
- [x] **An action that fails says nothing.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 10:56) *Reproduced* with `exit 3`: its errors only
  reach `action-stderr`, which also grows for ever. Show a message when it cannot start or exits with an error.
- [x] **Text after a tab is misplaced when wide characters precede it.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 10:56) *Reproduced*:
  `日本<Tab>end` moves two columns. `Hinter#expand_tabs` counts characters, not columns.
- [x] **A hint over a wide character shifts the rest of the line.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 10:56) *Reproduced* on
  `日本x`: the letter takes one column of the two it replaces.
- [x] **Custom patterns affect each other.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 10:56) *Reproduced*: all are joined into one regex,
  so `(?i)` in one makes the later ones ignore case, and `\1` points at another group and never matches (a pattern
  for quoted strings). Wrap each in `(?:)`, and refuse or renumber `\1`.
- [x] **Detaching in fingers mode leaves the prefix off.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 10:56) *Reproduced*: the prefix stays
  `None` for every session, and the pane hidden, until someone attaches and leaves fingers mode. Not tested: what
  attaching again shows. Leave fingers mode when its client detaches.
- [x] **The prefix goes off in every session.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 10:56) `set -g prefix None` also hits clients of
  other sessions, while a session with a prefix of its own keeps it on and can leave fingers mode half-way. Set it
  on the target session alone, and unset it after.
- [x] **Jump mode replaces the paste buffer and clipboard.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 10:56) *Reproduced*: going to a match
  copies it. Nick: it should not; `:jump:` as an action
  still does.
- [x] **Picking the same match twice copies it twice.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 10:56) *Reproduced* in multi mode. A
  second pick should take it back.
- [x] **A `tmux-fingers` on PATH wins over the plugin's own.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 10:56) `tmux-fingers.tmux` looks
  there first, so an upstream binary from a package runs instead of the fork's. Prefer `bin/`.
- [x] **The install wizard reloads `~/.tmux.conf`.** (p3) [bug] (added 2026-12-11) (done 2026-12-11 10:56) This config is in `~/.config/tmux`.
  Run `tmux-fingers.tmux` instead.

- [x] **The help or the pattern list keeps fingers mode open.** (p2) [bug] (added 2026-12-11) (done 2026-12-11 10:56) While one shows, SIGTERM
  or a second start only closes it.

### Release and install (completed 2026-12-11)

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

### Reliability (completed 2026-12-11)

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

### Features (completed 2026-12-11)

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

### Speed (completed 2026-12-11)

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

### Tests and cleanup (completed 2026-12-11)

- [x] **Hinter specs assert nothing.** (p2) [test] (added 2026-12-11) (done 2026-12-11 07:38) The four older cases in `hinter_spec.cr` only check
  that nothing raises, and two never call `run`.
- [x] **The end-to-end checks fail under load.** (p1) [test] (added 2026-12-11) (done 2026-12-11 08:48) They wait fixed times, and keys typed
  quickly can overtake each other. Wait for what should happen instead (Nick).
- [x] **Run the end-to-end checks on older tmux.** (p3) [test] (added 2026-12-11) (done 2026-12-11 08:48) They use the installed one. The README
  promises 3.0. They pass on 3.0a to 3.6a, and CI runs them on all.
- [x] **Add end-to-end checks.** (p1) [test] (added 2026-12-11) (done 2026-12-11 07:22) `spec/e2e/run.sh`, 24 checks in
  private tmux servers; 16 failed before the fixes.
- [x] **Write the project docs.** (p2) [docs] (added 2026-12-11) (done 2026-12-11 07:24) `CLAUDE.md`, `TODO.md`,
  `docs/development.md`, `docs/upstream.md`, and the fork's options in the README.
