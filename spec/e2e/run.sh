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
