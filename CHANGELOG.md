# Changelog

The fork's versions are tagged `vX.Y.Z` and follow
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/). From 2.7.1 down, the
entries are upstream's.

## [Unreleased]

## [2.18.0] - 2026-12-11

### Added

- Actions are told the name of the pattern that found the match, as `MATCH_PATTERN`.
- More built-in patterns: `host-port`, `ticket`, `arn`, `package` and `quoted-path`. `file` takes well-known names
  without a dot, such as `Makefile`.
- Styles take hex colors, bright colors and the rest of tmux's attributes.
- In multi mode, the last row tells how many matches are picked.
- `n` can be a hint.

### Changed

- `kubernetes` needs a type and a name (`pod/nginx`): it hinted words such as `node_modules` and `services`.
- A pattern's name keeps its dashes, so `@fingers-pattern-my-pat` is `my-pat` to `--patterns` (`my_pat` still works).

### Fixed

- Your own pattern with the name of a built-in one was ignored.
- `on` and `yes` turned an option off. Anything that is neither on nor off is now reported.
- Keys bound by earlier settings stayed bound after loading new ones.
- An empty `@fingers-jump-key` or `@fingers-key` leaves that key out, and a key tmux does not know is reported.
- With several matches picked, `:copy-line:` copied the matches and `:select:` did nothing.
- Without a display, as over ssh, copying reported a failure.
- A style that takes something back, such as `nobold` or `fg=default`, put `[]` on the screen.
- The boxes of programs that use the terminal's line drawing showed as letters.
- In `git status`, a submodule's hint took what follows it, and a branch was only found when up to date.

## [2.17.3] - 2026-12-11

### Fixed

- Letters typed quickly could arrive in the wrong order on tmux's development version of December 2026 and later.
- fingers did not start in a directory with a quote in its name, and said nothing. Any start that fails now says why.
- Over another mode, such as the tree or a command's output, the hints were for the text underneath. tmux tells what
  the mode shows since 3.6; before that, a message says so.
- A pattern too slow for the text emptied the list of `matches`, and an exclusion too slow closed fingers mode.
- After an update, all options were at their defaults until tmux's configuration was loaded again.
- Going to another window in fingers mode left the keyboard taken.
- The help and the list of patterns took keys unseen in a pane too small for them.
- With `automatic-rename`, the window got another name while the hints showed.
- Commands crashed when `TMUX` was empty, and on a tmux that calls itself `master`.
- The log starts anew at 1 MB, and only you can read what the last action printed.

## [2.17.2] - 2026-12-11

### Fixed

- When there were many hints, a match shorter than the longest hint left got none, though shorter hints were free.
- A hyperlink too short for the hint it shared could give that hint to another match as well.

## [2.17.1] - 2026-12-11

### Fixed

- `tmux-fingers start` went on for ever when the tmux server ended while the hints showed.

## [2.17.0] - 2026-12-11

### Added

- `@fingers-keep-colors`: the text around the matches keeps its colors.
- `:select:`, an action that selects the match in copy mode.
- `@fingers-highlight-style-NAME`: a highlight for one pattern.
- `@fingers-alphabet-override`: letters of your own for the hints.
- `@fingers-multi-separator`: what goes between the matches of multi mode.

### Removed

- The Space key in fingers mode, which did nothing.

## [2.16.0] - 2026-12-11

### Added

- New built-in patterns: `ipv6`, `mac`, `color`, `email` and `file`, the files in the pane's directory. `url` knows
  more protocols, `uuid` takes capitals and `git-status` finds renamed files.
- `@fingers-exclude-N`: patterns of text that is never hinted.
- `MATCH_LINE` and `MATCH_COLUMN` for actions, from what follows a match as in `file.c:12:3`. Matches of one file on
  different lines get their own hints.
- Enter in multi mode joins the matches without spaces.

### Fixed

- URLs no longer take the `>` or backtick after them, and keep `(brackets)` of their own.
- Paths with `+`, `%` or `[brackets]` are found whole.
- The start of words like "feedback" was hinted as a SHA.
- Long lines without a slash took up to 60 ms.

## [2.15.0] - 2026-12-11

### Changed

- Jump mode no longer copies the match. `:jump:` as an action still does.
- Fingers mode only turns off the prefix of its own session.
- It ends when the window changes size, or when nobody is attached any more.
- A failed action, and an error that ends fingers mode, show a message. What the last action printed is in
  `action-output` in the state directory.
- The plugin runs its own binary rather than one on PATH.

### Fixed

- Emoji made of two characters, such as the warning sign, scrolled the hints off the screen.
- An action that printed something after fingers mode had ended got an I/O error.
- A pattern that PCRE gives up on stopped fingers; now it is left out, and named.
- `(?i)` in a custom pattern also applied to the patterns after it, and `\1` never matched.
- Text after a tab moved when there were wide characters before it, and after a hint over one.
- Picking a match twice in multi mode copied it twice; now the second time takes it back.
- With the help or the pattern list open, a signal or a second start did not end fingers mode.
- With several sessions, the pane could go to another one while the hints showed.
- After a build, the install wizard loaded `~/.tmux.conf`, which may not be the config.

## [2.14.0] - 2026-12-11

### Added

- `start --query TEXT` and `--query-option @OPTION` hint any text instead of the patterns. The README has a key that
  jumps to two typed characters.
- `@fingers-floating-pane`: the hints in a floating pane over the pane, which then never moves. Off by default; needs a
  tmux with `new-pane`.

### Changed

- `just bench` times both versions in turn, so a busy machine no longer looks like a slower version, and times a whole
  use. It no longer needs hyperfine and jq.

## [2.13.1] - 2026-12-11

### Changed

- Fingers mode starts and ends with 9 calls to tmux instead of 16.

### Fixed

- Letters typed quickly could arrive in the wrong order on a busy machine.
- tmux 3.0 and 3.1: error messages and the copied notification did not show.
- tmux 3.0: a key pressed after tmux-fingers was killed did not put the pane back.

## [2.13.0] - 2026-12-11

### Added

- `tmux-fingers matches` lists hyperlinks too.

### Changed

- The typed letters of a hint are dimmed.

## [2.12.0] - 2026-12-11

### Added

- Hyperlinks (OSC 8) get hints: text whose link is not on the screen, as `ls --hyperlink` prints. Picking one gives the
  link. `@fingers-hyperlinks 0` turns them off, as does `,` in fingers mode.

### Changed

- The install wizard makes an optimized build: a screen full of matches starts a third faster. It takes half a minute.

## [2.11.0] - 2026-12-11

### Added

- `,` in fingers mode turns patterns on and off, yours and the built-in ones. It lasts for the tmux session; `Enter`
  there saves it for all sessions, and `Backspace` goes back to what is saved.
- `tmux-fingers matches PANE` lists every match in a pane and its history, and `tmux-fingers show-match` scrolls the pane
  to one and selects it, for other programs such as fzx.

### Fixed

- A line on the screen that reads `cmd-end` no longer confuses tmux-fingers.

## [2.10.0] - 2026-12-11

### Changed

- A few matches get the easiest letters to type, the easiest of all at the bottom. Two used to get `y` and `b`.
- The install wizard builds from source. It offered upstream's binaries, which lack this fork's options.

## [2.9.0] - 2026-12-11

### Added

- `?` in fingers mode lists the keys that are not hints: what each modifier does, and your own keys too.
- `Backspace` takes back a letter of a hint, and a letter that starts no hint is ignored instead of hiding them all.
- The `:copy-line:` action copies the whole line a match is in.
- Actions get the pane's id in `PANE_ID`, and can start with `~/`.

### Changed

- `load-config` no longer takes most of a second.
- Starting is about 10 ms faster than in 2.8.0, which had made it slower.
- An invalid option is reported and left out. It used to stop everything, without a key bound.
- Starting fingers while it is running elsewhere on the server takes over from it.
- `:open:` hands the match to the opener as one argument.

### Fixed

- `:jump:` lands on matches below or inside wrapped lines.
- When tmux-fingers is killed, the next key also brings back the prefix and the pane.
- Matches with quotes or spaces can be opened.
- Patterns that only fail in combination are reported when the configuration loads.
- State of tmux servers that have ended is removed.
- The plugin works from a directory with spaces in its name.

## [2.8.1] - 2026-12-11

### Added

- `just bench` times tmux-fingers and compares it with the last recorded run; `just bench-history` lists them all.

## [2.8.0] - 2026-12-11

### Added

- `@fingers-hint-position before` draws the hint in the column before the match instead of over its first letter.
- The `:jump:` action puts the copy-mode cursor on the match.

### Changed

- The install wizard only shows up when the plugin is newer than the binary.
- `@fingers-show-copied-notification` is off unless set, as documented.
- State is kept under `XDG_STATE_HOME`. It used to follow `XDG_DATA_HOME`.

### Fixed

- Leaving part-way through a hint, or multi mode with `q`, no longer runs the action with an empty match. That could
  empty the clipboard or paste the last buffer.
- An error, or a signal to tmux-fingers, no longer leaves your pane hidden and your keys dead. If it is killed outright,
  the next key gives the keyboard back.
- A prefix set for one session no longer becomes the prefix of all of them.
- A hint typed right after starting is no longer lost.
- Jump mode lands on the match when the first line on screen is empty.
- Lines with CJK text or emoji no longer push the screen up.
- Paths and URLs leave out the full stop or comma after them.
- The copied notification shows up when turned on.
- Copying under X uses xclip or xsel even when wl-copy is installed.
- Actions run when the pane's directory has been deleted.
- An empty `@fingers-pattern-N` no longer turns off every hint.

## 2.7.1 - 09 Jun 2026

* fix parsing of @fingers-enabled-builtin-patterns ( Fixes #176 )
* update install-wizard and readme to show that shards is required
* relax parsing of --patterns flag in cli

## 2.7.0 - 31 May 2026

* improved performance: ~30% faster
* added macOS arm64 binary to the release/download pipeline
* added kubernetes-pod builtin pattern for pod names
* fixed clipboard integration in WSL
* fixed various styling rendering issues related to submatches and backdrop
* removed tput dependency
* improved error handling
* refactored option parsing, now with stricter validation
* updated to crystal 1.19

## 2.6.2 - 15 Feb 2026

* Fix line jumping and backdrop-style rendering issues related with tabs,
  double width characters, and zoomed panes.

## 2.6.1 - 27 Jan 2026

* Fix: close stdin before waiting for load-buffer command ( Fixes #157 )
* handle tab characters properly by prefilling line ( Fixes #155 and #140 )
* add SHELL variable to info command, and properly handle unset env vars
* misc dev improvements

## 2.6.0 - 05 Jan 2026

* Added new @fingers-enable-bindings option ( Fixes #149 )
* Fixed colors in tmux 3.6a
* Fixed case where hint is longer than text to highlight ( Fixes #139 and #154 )

## 2.5.1 - 04 Aug 2025

* Use pane_current_path with presence when chdir ( thanks @na0x2c6 ! )

## 2.5.0 - 17 Jul 2025

* Added new @fingers-use-system-clipboard option ( thanks @purajit ! )

## 2.4.1 - 18 May 2025

* Fix active pane restore when passing a format as target.

## 2.4.0 - 04 Apr 2025

* Add support to tmux target-pane tokens, which allows to target other panes
  rather than the active one like: adjacent panes, previous pane, etc... ( Fixes #138 )

## 2.3.3 - 06 Feb 2025

* Fix :paste: action again, this time for real. Working in copy mode and non-copy mode. ( Fixes #137 )

## 2.3.2 - 02 Feb 2025

* :paste: will now exit copy mode right before pasting.
* Documentation improvements.
* Properly handle single quotes in url pattern.

## 2.3.1 - 10 Dec 2024

* Fix :paste: action.

## 2.3.0 - 09 Dec 2024

* Added --(main|ctrl|alt|shift)-action cli options.
* Add info command to show information.
* Improved git-status builtin pattern
* Fixed root key table not being properly restored ( Fixes #130 )
* Updated to Crystal 1.14.
* Various perfomance improvements (from 50ms to 40ms on my machine :tm:)
* Improved benchmark and development scripts.

## 2.2.2 - 14 Aug 2024

* Fixed error in multi-user environments.
* Added XDG dirs, logs are now in ~/.local/state/tmux-fingers/fingers.log instead of /tmp/fingers.log.
* Action stderr is now logged to ~/.local/state/tmux-fingers/action-stderr

## 2.2.1 - 29 Jul 2024

* Tweaks to version detection logic ( Fixes #125 ).

## 2.2.0 - 21 Jul 2024

* Add new option @fingers-enabled-builtin-patterns ( Fixes #19 ).
* New way of setting up tmux-fingers bindings, with command line option to allow using only specific patterns (built-in or custom) ( Fixes #117 )
* Fix issue where zoom panes would be unzoomed when closing ( Fixes #123 ).
* Open tmux-fingers in same path as target pane path ( Fixes #120 ).

## 2.1.5 - 02 May 2024

* User defined patterns now take precedence over built-in ones.
* Fix blank screen under certain circumstances due to incorrect handling of capture groups.

## 2.1.4 - 08 Mar 2024

* Fixed "No last pane" error when using "tmux last-pane" ( Fixes #48 )

## 2.1.3 - 31 Jan 2024

* Fix "Too many matches" exception ( fixes #112 ).

## 2.1.2 - 19 Jan 2024

* Added termux support.
* Fixes to Fingers::Dirs to remove hardcoded paths. Default log path is now /tmp/fingers.log.
* Updated Crystal version to generate clean ELF executables.
* Improve exception handling when rendering.

## 2.1.1 - 16 Nov 2023

* Fix copy/jump when using special named capture group "match".

## 2.1.0 - 10 Nov 2023

* Added new jump functionality.
* Improved visual feedback by discarding unreachable highlights.

## 2.0.6 - 26 Oct 2023

* Added new option @fingers-show-copied-notification ( fixes #104 ).
* Fix problem expanding paths in Mac OS ( thanks @brttbndr ! ).
* Fix hints using disallowed characters like "q" ( fixes #105 ).
* Improve performance in hint generation.

## 2.0.5 - 06 Oct 2023

* Fix git/binary version mismatch again ( fixes #103 ).

## 2.0.4 - 05 Oct 2023

* Fix issues when using backquote as tmux prefix ( fixes #102 ).

## 2.0.3 - 29 Sep 2023

* Fix git/binary version mismatch by publishing a new version ( fixes #101 ).

## 2.0.2 - 28 Sep 2023

* Fix `prefix2` being lost after exiting fingers mode ( fixes #100 ).

## 2.0.1 - 27 Sep 2023

* Fix brew installation method and display load-config errors.

## 2.0.0 - 27 Sep 2023

* Code rewritten in [Crystal language](https://crystal-lang.org/).
* Greatly improved performance.
* Switched regex syntax from ERE to PCRE.
* Deprecated `@fingers-compact-hints` and all `@fingers-*-format-nocompact` format options.
* Deprecated all `@fingers-*-format` options in favour of their `@fingers-*-style` counterparts.
* Added new `@fingers-backdrop-style` option that allows you to customize all the background text that is not highlighted by the plugin. More info in `docs/migrating-from-1.md`.
* Patterns can now define a named capture to only highlight a part of the match.
* Added new built-in patterns.

## 1.1.3 - 27 Sep 2023

* Removed unused .cache folder creation ( fixes #98 )
* Clarified regexp syntax in README ( thanks @ilyagr ! )

## 1.1.2 - 05 May 2023

* Fix escaping issue with upcoming tmux 3.4 ( fixes #95 )

## 1.1.1 - 16 Nov 2020

* Don't allow patterns matching empty string ( fixes #86 )
* In health-check, suggest to reload tmux.conf when gawk is not found ( fixes #89 )

## 1.1.0 - 06 Mar 2020

* Extended default SHA pattern to match up to 128 digits ( fixes #73 )

## 1.0.1 - 05 Jan 2020

* Fix default open command discovery ( fixes #70 )

## 1.0.0 - 05 Jan 2020

* Added @fingers-keyboard-layout option which allows to customize which letters are used when highlighting matches. Designed to reduce finger movement IRL :tm:. ( fixes #16 )
* Added @fingers-ctrl-action, @fingers-shift-action and @fingers-alt-action to allow different actions when holding ctlr/alt/shift. Ctrl + a-z will open links in browser, SHIFT + a-z will automatically paste selected matches.
* Added integration with OS clipboard and file openers. This removes dependency with tmux-yank.
* Added multi mode, which allows to copy multiple matches at the same time. When pressing TAB. ( fixes #66 )
* Fixed WSL support ( fixes #64 )
* Fixed accidental window renaming ( fixes #65 )
* Fixed custom patterns parsing.
* Migrated tests to TravisCI, which allows to test in OSX and multiple tmux versions easily ( and for free $ ).
* Deprecated @fingers-copy-command and @fingers-copy-command uppercase in favour of @fingers-(main|ctrl|shift|alt)-action option set.

## 0.10.1 - 02 Jan 2019

* Fix dangling pane when cancelling fingers-mode.

## 0.10.0 - 29 Dec 2018

* New default pattern for uuids ( thanks @kidd ! ).
* `@fingers-copy-command` ( and uppercase alternative )  can now be configured
  to automatically paste copied stuff ( thanks @kidd also ! ).

## 0.9.0 - 08 Nov 2018

* Removed health check from startup, now needs to be run manually.
* Fixed health check handling of tmux rc versions ( thanks @ysf ! ).
* Tweaked hexadecimal default pattern ( thanks @giadomelio ! ).

## 0.8.0 - 28 Aug 2018

* New default pattern for kubernetes resource ( thanks @ryankemper ! )
* New default pattern for hexadecimal numbers ( thanks @ysf ! )
* Fixed broken "tmux last-pane" behavior ( Fixes #48 )
* Fixed broken "tmux attach" behavior ( Fixes #54 )
* Upgraded to CircleCI 2.0 and started using master/develop branching model.

## 0.7.2 - 30 Mar 2018

* Fix portability issues when copying results. Fixes #47

## 0.7.1 - 11 Mar 2018

* Fixed bug with sed BSD/OSX.
* Fixes in BSD tests.

## 0.7.0 - 15 Feb 2018

* Fixed issue when invoking fingers from an unzoomed pane. Fixes #44
* Fixed issues with `@fingers-copy-command`, now commands like `xdg-open` work.
* Added `@fingers-copy-command-uppercase` option. This command will be called
  when holding <kbd>SHIFT</kbd> while selecting hint. Fixes #43

## 0.6.3 - 08 Oct 2017

* Fixed more issues with clipboard integration, works now on OSX and Linux.
* Fixed line-jumping with user input
* Improved color defaults, for better readability when no dimmed colours are supported.
* Improved feedback, added checks and fixed issues of system health-check.

## 0.6.2 - 24 May 2017

* Fixed issues with `tmux-yank` in Mac OS ( thanks @john-kurkowski ! )

## 0.6.1 - 17 May 2017

* Fixed `tmux-yank` integration with tmux 2.4 in backwards compatible way.

## 0.6.0 - 02 May 2017

* Refactored configuration script. Now `.tmux.conf` must be re-sourced for changes to take effect.
* Added custom color support. Included in options `@fingers-hint-format` and `@fingers-highlight-format`.
* Configurable hint position with options `@fingers-hint-position`.
* All options above are available with `-nocompact` suffix to use when `@fingers-compact-hints` is set to 0.
* Fixed issue #26.

## 0.5.0 - 20 Apr 2017

* Added support for tmux of the future ( greater than 2.3 ). Thanks @fcsonline!
* Tests rewritten in bash. Bye bye `expect` tool!

## 0.4.1 - 09 Apr 2017

* Looks like `gawk` should be 4+ for things to go smooth.
* Improved output of system health check.

## 0.4.0 - 07 Apr 2017

* `gawk` is now a required dependency.
* Added a system health check on startup.

## 0.3.8 - 14 Feb 2017

* Fixed support for fish shell.

## 0.3.7 - 07 Feb 2017

* Match SHAs of variable size. ( thanks @jacob-keller ! )

## 0.3.6 - 09 Dec 2016

* Yep, finally fixed `.bash_history` pollution properly. With coffee and
  everything.

## 0.3.5 - 03 Dec 2016

* Reverted wrong commit, it was the `.bash_history` what was broken. Never code
  without enough coffee in your veins.

## 0.3.4 - 03 Dec 2016

* Oops, reverted tmp files fix, as it messes up with window name.

## 0.3.3 - 03 Dec 2016

* Fixed `.bash_history` pollution.
* Now all tmp files are properly deleted.

## 0.3.2 - 25 Oct 2016

* Now hints are unique. If a match has several occurrences it will always have
  the same hint.

## 0.3.1 - 22 Oct 2016

* Fixed parsing of @fingers-pattern-N option not working for more than one
  digit ( thanks @sunaku ! )

## 0.3.0 - 17 Oct 2016

* Hints now render in a compacter way, avoiding line wraps for better
  readability.
* New @fingers-compact-hints option to customize how hints are rendered.
* Added shorcuts while in **[fingers]** mode as well as help screen.
* Signifcantly improved performance by ignoring `.bashrc` and `.bash_profile`.
  ( It can't get any faster now! )

## 0.2.0 - 24 Aug 2016

* Hinter rewritten in awk for improved performance.

## 0.1.6 - 04 Aug 2016

* Preserve zoom state of pane when prompting hints.
* More robust input handling ( holding arrow keys does not output random shite
  any more )

## 0.1.5 - 14 Jul 2016

* Improved rendering of wrapped lines.
* Fixed more than one match per line in BSD/OSX.
* Added automated tests.

## 0.1.4 - 06 Jul 2016

* Fixed tmux-yank integration.

## 0.1.3 - 24 May 2016

* Fixed issues with @fingers-copy-command and xclip not working properly.

## 0.1.2 - 23 May 2016

* Fixed blank screen for certain outputs in BSD/OSX.

## 0.1.1 - 16 May 2016

* Partially fixed for BSD/OSX.

## 0.1.0 - 14 May 2016

* New @fingers-copy-command option.
* Slightly improved performance ( still work to do ).
* Improved rendering of hints.
* Fixed tabs not being preserved when showing results.
* Fixed problem with scrollback history clearing.
* fingers script is now executed silently to prevent shell history pollution.

## 0.0.1 - 3 May 2016

* Initial release.
