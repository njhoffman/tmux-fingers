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
