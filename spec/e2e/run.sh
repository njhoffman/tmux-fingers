#!/usr/bin/env bash
# End-to-end checks of bin/tmux-fingers (build it first) in private tmux servers.
# Usage: spec/e2e/run.sh

set -uo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[[ -x "$E2E_ROOT/bin/tmux-fingers" ]] || { echo "bin/tmux-fingers is missing: run shards build" >&2; exit 2; }

ran() { [[ -e "$E2E_TMP/action-ran" ]]; }
not_ran() { ! ran; }
restored() { wait_for not_in_fingers && wait_for fingers_window_gone; }

few="$E2E_TMP/few.txt"
printf 'see /tmp/alpha/one.txt here\nand 10.11.12.13 there\n' > "$few"

many="$E2E_TMP/many.txt"
for i in {10..29}; do printf '/tmp/f%s/a /tmp/g%s/b\n' "$i" "$i"; done > "$many"

# Picking a hint
e2e_start "$few" @fingers-keyboard-layout qwerty-homerow
enter_fingers --patterns ip
hint="$(screen | sed -n 's/^and \(.\)0\.11.*/\1/p')"
press "$hint"
check "picking a hint runs the main action" wait_for ran
check_eq "the action reads the match" 10.11.12.13 "$(cat "$E2E_TMP/action-stdin" 2> /dev/null)"
check "picking a hint leaves fingers mode" restored
check_eq "the prefix is restored" C-a "$(inner show -gv prefix)"
check_eq "no session key table is left" "" "$(inner show -qv key-table)"

# Cancelling. With this many matches on few letters, hints are two letters long.
first_letter() { screen | sed -n 's/^\([a-z]\)[a-z]mp.*/\1/p' | head -1; }
e2e_start "$many" @fingers-keyboard-layout qwerty-homerow
enter_fingers
press "$(first_letter)" Escape
check "Escape after part of a hint leaves fingers mode" restored
sleep 0.3
check "Escape after part of a hint runs no action" not_ran

e2e_start "$many" @fingers-keyboard-layout qwerty-homerow @fingers-shift-action "$E2E_TMP/action"
enter_fingers
letter="$(first_letter)"
press "${letter^^}" Escape
restored
sleep 0.3
check "Escape after part of a shifted hint runs no action" not_ran

e2e_start "$few"
enter_fingers --patterns ip
hint="$(screen | sed -n 's/^and \(.\)0\.11.*/\1/p')"
press Tab "$hint" q
restored
sleep 0.3
check "q in multi mode runs no action" not_ran

# A session's own prefix must not become the global one
e2e_start "$few"
inner split-window -d cat
inner last-pane
inner last-pane
inner set prefix C-x
enter_fingers
press Escape
restored
sleep 0.3
check_eq "a session prefix does not replace the global one" C-a "$(inner show -gv prefix)"

# Killing fingers must not strand the pane
for sig in TERM HUP INT; do
  e2e_start "$few"
  window="$(inner display-message -p -t "$E2E_PANE" '#{window_id}')"
  enter_fingers
  pkill "-$sig" -f "^$E2E_ROOT/bin/tmux-fingers start $E2E_PANE"
  check "SIG$sig leaves fingers mode" restored
  check_eq "SIG$sig puts the pane back" "$window" "$(inner display-message -p -t "$E2E_PANE" '#{window_id}' 2> /dev/null)"
  check_eq "SIG$sig restores the prefix" C-a "$(inner show -gv prefix)"
done

e2e_start "$few"
enter_fingers
pkill -KILL -f "^$E2E_ROOT/bin/tmux-fingers start $E2E_PANE"
# the first one may only close the "returned 137" view tmux opens
press Escape Escape
check "a key gets out after SIGKILL" wait_for not_in_fingers
check "a key puts the pane back after SIGKILL" wait_for fingers_window_gone
check_eq "a key restores the prefix after SIGKILL" C-a "$(inner show -gv prefix)"

e2e_start "$few"
window="$(inner display-message -p -t "$E2E_PANE" '#{window_id}')"
enter_fingers
pkill -KILL -f "^$E2E_ROOT/bin/tmux-fingers start $E2E_PANE"
sleep 0.3
enter_fingers
press q q
check "starting again cleans up after SIGKILL" restored
check_eq "starting again puts the pane back" "$window" "$(inner display-message -p -t "$E2E_PANE" '#{window_id}')"
check_eq "starting again restores the prefix" C-a "$(inner show -gv prefix)"

# A second start replaces the first
e2e_start "$few"
enter_fingers
inner run-shell -b "$E2E_ROOT/bin/tmux-fingers start $E2E_PANE >> $E2E_TMP/log 2>&1"
sleep 1
check "a second start leaves one fingers window" eval '[[ "$(inner list-windows -a -F "#{window_name}" | grep -cF "[fingers]")" == 1 ]]'
press Escape
check "a second start can be left" restored
check_eq "a second start keeps the prefix" C-a "$(inner show -gv prefix)"

# Jump mode: the cursor lands on the match after a blank first line (#142)
blank="$E2E_TMP/blank.txt"
printf '\nab 10.11.12.13\n' > "$blank"
e2e_start "$blank"
enter_fingers --mode jump --patterns ip
hint="$(screen | sed -n 's/^ab \(.\)0\.11.*/\1/p')"
press "$hint"
restored
sleep 0.3
check_eq "jump lands on the match" 3,1 "$(inner display-message -p -t "$E2E_PANE" '#{copy_cursor_x},#{copy_cursor_y}')"

# A directory that is gone must not stop the action
gone="$E2E_TMP/gone"
mkdir "$gone"
e2e_start "$few"
inner respawn-pane -k -t "$E2E_PANE" -c "$gone" "cat '$few'; exec cat > /dev/null"
sleep 0.3
rmdir "$gone"
enter_fingers --patterns ip
hint="$(screen | sed -n 's/^and \(.\)0\.11.*/\1/p')"
press "$hint"
check "the action runs when the pane's directory is gone" wait_for ran

# :jump: lands on a match after and inside wrapped lines
wrapped="$E2E_TMP/wrapped.txt"
{ printf 'x%.0s' {1..170}; printf '\nab 10.11.12.13\n'; } > "$wrapped"
e2e_start "$wrapped" @fingers-main-action :jump:
enter_fingers --patterns ip
hint="$(screen | sed -n 's/^ab \(.\)0\.11.*/\1/p')"
press "$hint"
restored
sleep 0.3
check_eq ":jump: lands below wrapped lines" 3,3 "$(inner display-message -p -t "$E2E_PANE" '#{copy_cursor_x},#{copy_cursor_y}')"

{ printf 'x%.0s' {1..100}; printf ' 10.11.12.13\n'; } > "$wrapped"
e2e_start "$wrapped" @fingers-main-action :jump:
enter_fingers --patterns ip
hint="$(screen | sed -n 's/^x* \(.\)0\.11.*/\1/p')"
press "$hint"
restored
sleep 0.3
check_eq ":jump: lands inside a wrapped line" 21,1 "$(inner display-message -p -t "$E2E_PANE" '#{copy_cursor_x},#{copy_cursor_y}')"

# Wrong letters, Backspace, help
e2e_start "$many" @fingers-keyboard-layout qwerty-homerow
enter_fingers
before="$(screen)"
letter="$(first_letter)"
press x
check_eq "a letter that starts no hint is ignored" "$before" "$(screen)"
press "$letter"
check "the typed letter is dimmed" eval 'outer capture-pane -pe | grep -q "\[2m$letter"'
check "a letter hides the other hints" eval '[[ "$(screen)" != "$before" ]]'
press BSpace
check_eq "Backspace takes the letter back" "$before" "$(screen)"
press '?'
check "? shows the keys" eval 'screen | grep -q "pick several"'
press q
check_eq "a key closes the help" "$before" "$(screen)"
check "closing the help does not leave" in_fingers
press q
check "q leaves after the help" restored

# Actions
e2e_start "$few" @fingers-main-action :copy-line:
enter_fingers --patterns ip
hint="$(screen | sed -n 's/^and \(.\)0\.11.*/\1/p')"
press "$hint"
restored
check_eq ":copy-line: copies the line" "and 10.11.12.13 there" "$(inner save-buffer -)"

mkdir -p "$E2E_TMP/bin"
cat > "$E2E_TMP/bin/xdg-open" <<OPEN
#!/bin/sh
printf '%s|' "\$@" "\$PANE_ID" > "$E2E_TMP/opened"
OPEN
chmod +x "$E2E_TMP/bin/xdg-open"
printf "go it's a b now\n" > "$E2E_TMP/quote.txt"
PATH="$E2E_TMP/bin:$PATH" e2e_start "$E2E_TMP/quote.txt" @fingers-main-action :open: @fingers-pattern-q "it's a b"
enter_fingers --patterns q
hint="$(screen | sed -n "s/^go \\(.\\)t's.*/\\1/p")"
press "$hint"
wait_for test -e "$E2E_TMP/opened"
check_eq ":open: passes quotes and spaces, and the pane" "it's a b|$E2E_PANE|" "$(cat "$E2E_TMP/opened" 2> /dev/null)"

# Config
old="$XDG_STATE_HOME/tmux-fingers/tmux-99999999"
mkdir -p "$old"
e2e_start "$few" @fingers-hint-position middle @fingers-pattern-good 'there' @fingers-pattern-bad '('
check "state of servers that ended is removed" eval '[[ ! -e "$old" ]]'
check "a bad option does not stop the keys" eval 'inner list-keys -T prefix | grep -q "tmux-fingers start"'
enter_fingers --patterns good
check "a bad option does not stop the patterns" eval 'screen | grep -q "10.11.12.13 [a-z]here"'
press Escape

spaced="$E2E_TMP/with a space"
mkdir -p "$spaced/bin"
cp "$E2E_ROOT/bin/tmux-fingers" "$spaced/bin/"
cp "$E2E_ROOT/shard.yml" "$E2E_ROOT/tmux-fingers.tmux" "$spaced/"
e2e_start "$few"
inner unbind -a -T fingers
inner run-shell "'$spaced/tmux-fingers.tmux'"
outer send-keys C-a F
check "it starts from a directory with a space" wait_for in_fingers
sleep 0.3
press Escape
check "its keys work from a directory with a space" restored

# Patterns on and off
pattern_key() { screen | sed -n "s/.*│ \([a-zA-Z]\) .*\[.\] $1 .*/\1/p"; }
off_option() { inner show -qv -t "$E2E_PANE" @fingers-off-patterns; }
e2e_start "$few" @fingers-pattern-there 'there'
enter_fingers
press ,
check ", shows the patterns" eval 'screen | grep -qF "[x] ip"'
key="$(pattern_key ip)"
press "$key"
check "a letter turns a pattern off" eval 'screen | grep -qF "[ ] ip"'
check_eq "turning a pattern off is kept for the session" =ip "$(off_option)"
press q
check "closing the patterns does not leave" in_fingers
check "the hints follow the patterns" eval 'screen | grep -q "^and 10.11.12.13 [a-z]here"'
press Escape
restored
enter_fingers
check "the session remembers" eval 'screen | grep -q "^and 10.11.12.13 [a-z]here"'
press , Enter
check "Enter saves" eval 'screen | grep -qF "saved for all sessions"'
check_eq "saving leaves nothing in the session" "" "$(off_option)"
press "$key"
check_eq "a session can differ from what is saved" = "$(off_option)"
press BSpace
check "Backspace goes back to what is saved" eval 'screen | grep -qF "[ ] ip"'
press q q
check "q leaves after the patterns" restored
e2e_start "$few" @fingers-pattern-there 'there'
enter_fingers
check "a new server keeps what is saved" eval 'screen | grep -q "^and 10.11.12.13 [a-z]here"'
press Escape
restored
enter_fingers --patterns ip
check "--patterns ignores what is off" eval 'screen | grep -q "^and [a-z]0.11.12.13 there"'
press Escape
rm -f "$XDG_STATE_HOME/tmux-fingers/off-patterns.json"

# Every match, history included
long="$E2E_TMP/long.txt"
{ echo 'first 10.11.12.13'; seq -f 'line-%g-x' 1 100; printf 'w%.0s' {1..100}; echo ' 10.11.12.14'; seq -f 'line-%g-x' 1 30; echo 'last 10.11.12.15 cmd-end'; echo cmd-end; } > "$long"
e2e_start "$long" @fingers-enabled-builtin-patterns ip
listed="$(inner run-shell "$E2E_ROOT/bin/tmux-fingers matches $E2E_PANE")"
listed="$(grep -P "^\d" <<< "$listed")"
check_eq "matches lists all, the lowest first" "15 14 13" "$(cut -f6 <<< "$listed" | sed 's/.*\.//' | xargs)"
check_eq "matches names the pattern" ip "$(cut -f5 <<< "$listed" | sort -u)"
show_match() { inner run-shell "$E2E_ROOT/bin/tmux-fingers show-match $E2E_PANE $(sed -n "$1p" <<< "$listed" | cut -f1-3 | tr '\t' ' ')"; }
selected() { inner display-message -p -t "$E2E_PANE" '#{selection_present}'; }
for match in 1:10.11.12.15 2:10.11.12.14 3:10.11.12.13 1:10.11.12.15; do
  show_match "${match%%:*}"
  check_eq "show-match selects ${match##*:}" 1 "$(selected)"
  inner send-keys -t "$E2E_PANE" -X copy-selection-no-clear
  check_eq "show-match finds ${match##*:}" "${match##*:}" "$(inner save-buffer -)"
done
enter_fingers
check "a line that reads cmd-end changes nothing" eval 'screen | grep -q "line-"'
press Escape
check "and fingers mode ends" restored

# Hyperlinks
links="$E2E_TMP/links.txt"
printf '\033[31msee \033]8;;https://example.com/a?b;c\033\\the docs\033]8;;\033\\ and 10.11.12.13\033[0m\n' > "$links"
e2e_start "$links"
enter_fingers --patterns hyperlink
check "a hyperlink is hinted" eval 'screen | grep -q "^see [a-z]he docs and 10"'
press "$(screen | sed -n 's/^see \(.\)he docs.*/\1/p')"
wait_for ran
check_eq "a hyperlink gives its link" "https://example.com/a?b;c" "$(cat "$E2E_TMP/action-stdin")"
restored
enter_fingers
check "hyperlinks are hinted with the patterns" eval 'screen | grep -q "^see [a-z]he docs and [a-z]0"'
press ,
press "$(pattern_key hyperlink)"
check "hyperlinks can be turned off" eval 'screen | grep -q "^see the docs and [a-z]0"'
press q q
restored
e2e_start "$links" @fingers-hyperlinks 0
enter_fingers
check "@fingers-hyperlinks 0 leaves them out" eval 'screen | grep -q "^see the docs and [a-z]0"'
press Escape

# A zoomed pane in copy mode stays where it is
e2e_start "$long"
inner split-window -d -t "$E2E_PANE" "cat"
inner resize-pane -Z -t "$E2E_PANE"
inner copy-mode -t "$E2E_PANE"
inner send-keys -t "$E2E_PANE" -X -N 40 scroll-up
sleep 0.3
before="$(screen)"
at="$(inner display-message -p -t "$E2E_PANE" '#{scroll_position}')"
enter_fingers
check "hints in a zoomed pane are on what it shows" eval '[[ "$(screen | grep -c "^.*line-\|^.ine-")" -ge 20 ]]'
press Escape
restored
sleep 0.3
check_eq "a zoomed pane keeps its scroll" "$at" "$(inner display-message -p -t "$E2E_PANE" '#{scroll_position}')"
check_eq "a zoomed pane shows the same after" "$(head -20 <<< "$before")" "$(screen | head -20)"
check_eq "it stays zoomed" 1 "$(inner display-message -p -t "$E2E_PANE" '#{window_zoomed_flag}')"

# Notification
e2e_start "$few" @fingers-show-copied-notification 1
inner set -g status on
enter_fingers --patterns ip
hint="$(screen | sed -n 's/^and \(.\)0\.11.*/\1/p')"
press "$hint"
check "the copied notification shows" eval 'inner show-messages | grep -qF "Copied: 10.11.12.13" || screen | grep -qF "Copied: 10.11.12.13"'

# Wide characters must not wrap the overlay
wide="$E2E_TMP/wide.txt"
printf '最終形のテストです 最終形のテストです\nnext 10.11.12.13\n' > "$wide"
e2e_start "$wide"
enter_fingers --patterns ip
check "wide characters do not push lines down" eval 'screen | sed -n 1p | grep -q "^最" && screen | sed -n 2p | grep -q "^next "'
press Escape

((E2E_FAILURES == 0)) || { echo "$E2E_FAILURES failed"; [[ -s "$E2E_TMP/log" ]] && cat "$E2E_TMP/log"; exit 1; }
