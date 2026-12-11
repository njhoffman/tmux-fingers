# Upstream and the forks

As of 2026-12-11. Upstream is
[Morantron/tmux-fingers](https://github.com/Morantron/tmux-fingers): 2.7.1, last
commit 2026-06-22 (on `develop`), 8 open issues and 5 open pull requests.

## Open pull requests

| PR | What | Here |
| --- | --- | --- |
| [189](https://github.com/Morantron/tmux-fingers/pull/189) | `PANE_ID` for actions | done in 2.9.0 |
| [188](https://github.com/Morantron/tmux-fingers/pull/188) | Easiest letters first, own alphabet, engram, the letter n | in 2.10.0, 2.17.0 and 2.18.0, without engram |
| [185](https://github.com/Morantron/tmux-fingers/pull/185) | Teardown after a crash | done in 2.8.0, more broadly |
| [184](https://github.com/Morantron/tmux-fingers/pull/184) | OSC 8 hyperlinks | in 2.12.0, rewritten |
| [183](https://github.com/Morantron/tmux-fingers/pull/183) | Homebrew in the README | not for the fork |
| [180](https://github.com/Morantron/tmux-fingers/pull/180) (closed) | CJK width | done in 2.8.0 |

## Open issues

| Issue | What | Here |
| --- | --- | --- |
| [187](https://github.com/Morantron/tmux-fingers/issues/187) | Full stop in paths | fixed in 2.8.0 |
| [186](https://github.com/Morantron/tmux-fingers/issues/186) | Stranded pane | fixed in 2.8.0 and 2.9.0 |
| [182](https://github.com/Morantron/tmux-fingers/issues/182) | OSC 8 hyperlinks | in 2.12.0, rewritten |
| [173](https://github.com/Morantron/tmux-fingers/issues/173) | Work outside tmux | no: built on tmux throughout |
| [172](https://github.com/Morantron/tmux-fingers/issues/172) | Copy the line | done in 2.9.0 |
| [169](https://github.com/Morantron/tmux-fingers/issues/169) | Candidate menu | as fzx's search, 2.11.0 |
| [142](https://github.com/Morantron/tmux-fingers/issues/142) | Jump misses | fixed in 2.8.0, and `:jump:` in 2.9.0 |
| [141](https://github.com/Morantron/tmux-fingers/issues/141) | Help on `?` | done in 2.9.0 |

## Upstream branches

- `develop`: one commit over `master`, the wizard showing only when the plugin is
  newer than the binary. Taken in 2.8.0.
- `floating-panes-support`: hints in a floating pane instead of a swap. Work in
  progress. In 2.14.0 as `@fingers-floating-pane`, rewritten; tmux's development version has the panes.
- The others are merged or years behind.

## Forks with something new

| Fork | Commit | What | Here |
| --- | --- | --- | --- |
| davidsierradz | `5aa85f65` | Jump to the right column | in 2.8.0 |
| inzeets | `3807d72d` | A session's prefix leaking | in 2.8.0 |
| inzeets | `dedd9f5d` | Jump to any typed text | in 2.14.0, without `--select` |
| j4hangir | `8a8ab7a5` | Crash safety, deleted directories | in 2.8.0, rewritten |
| rohitjagan | `8df65141` | Key table put back by unsetting it | in 2.8.0, rewritten |
| rohitjagan | `ee0fcde3` | Mouse support | no: hints are for the keyboard |
| xuyangy | `bbe92e92` | Batched tmux calls, listening early | in 2.8.0 and 2.13.1, rewritten |
| xuyangy | `82852e86` | Hide the typed part of a hint | in 2.13.0, dimmed |
| xuyangy | `05715cde` | 256 colors and more styles | have it: `fg=colour208` |
| noamsto | `46630a5c` and on | OSC 8 links over wrapped rows | no: tmux only tells the first row |
| twio142 | `03f26ac6` | All bindings in one tmux call | in 2.9.0, rewritten |
| joonhyungkimweb | `2c379000` | Draw screen rows, not joined lines | no: loses matches over wraps |
| joonhyungkimweb | `78b0825a` | Keep the copy-mode scroll position | in 2.9.0, rewritten |
| hvalec427 | `89c99735` | Mnemonic hints | no: longer hints, in a less easy order |
| sabrehagen | `97acc8d7` | Download the binary of this version | no: the wizard builds from source |
| anhpt379 | `d31d5abe` | Own alphabet | PR 188 covers it |
| markx | `b469ea02` | Join lines a program wrapped | no: joins any indented line after a match |
| xuyangy | `653e5873` | Enter joins the picks of multi mode | in 2.16.0 |
| sabrehagen | `0ab87e49` | The hidden window in its own session | no: hooks would see a session instead |

## tmux-thumbs

[fcsonline/tmux-thumbs](https://github.com/fcsonline/tmux-thumbs), the Rust
relative: last commit 2024-04-20, and an issue asks whether it goes on (#170).
Most of its open issues are wrong columns around wide characters, as here. What
is worth having from it and its forks:

| From | What | Here |
| --- | --- | --- |
| #65, PR 148, sencer | The pane's own colors behind the hints | in 2.17.0 |
| #146 | Select in copy mode instead of copying | in 2.17.0 |
| #165 | Hints in every pane | in `TODO.md` |
| PR 176, svart, hellohake | URLs without the brackets around them | in 2.16.0 |
| its patterns | IPv6, colors, brackets in paths | in 2.16.0 |
| hellohake | File names alone | in 2.16.0 |
| hellohake | Joining wrapped paths | by hand, with Enter in multi mode |
| aaronedev | Colors by kind of match | in 2.17.0 |
| flexphere | Patterns to leave out | in 2.16.0 |
| `@thumbs-multi-command` | An action per pick | no: a separator, in 2.17.0 |

Not taken: running outside tmux, and the options this fork has in another form.

## Ports to Rust

Two: [martintrojer/tmux-fingers-rs](https://github.com/martintrojer/tmux-fingers-rs)
(kept up with upstream 2.7.1) and marcelocra's branch
`claude/tmux-fingers-crystal-rust-0618s4`.

tmux-fingers-rs, by its own list of differences, has what upstream has and no
more: none of this fork's help, pattern toggles, hyperlinks, search, `:jump:` or
crash recovery. It gains prebuilt binaries. Its idea of compiling all patterns
together in `load-config` is here since 2.9.0. Nothing to take, and no reason to
switch.

Refresh with `gh pr list -R Morantron/tmux-fingers`, `gh issue list -R
Morantron/tmux-fingers`, and per fork branch
`gh api repos/Morantron/tmux-fingers/compare/Morantron:master...OWNER:BRANCH`.
