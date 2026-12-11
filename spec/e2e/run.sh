#!/usr/bin/env bash
# shellcheck disable=SC2016 # eval and tmux expand what is in single quotes
# End-to-end checks of bin/tmux-fingers (build it first) in private tmux servers.
# Usage: spec/e2e/run.sh

set -uo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[[ -x "$E2E_ROOT/bin/tmux-fingers" ]] || { echo "bin/tmux-fingers is missing: run shards build" >&2; exit 2; }

ran() { [[ -e "$E2E_TMP/action-ran" ]]; }
not_ran() { ! ran; }
# at SED: the hint, once it is drawn, that SED finds on the screen
at() { read_until hint_on_screen "$1"; }
hint_on_screen() { screen | sed -n "$1" | head -1; }
pane_format() { inner display-message -p -t "$E2E_PANE" "$1"; }
# tmux tells since 3.1
cursor() { pane_format '#{copy_cursor_x},#{copy_cursor_y}'; }
# the session's, or else the global one
prefix() { local own; own="$(inner show -qv -t "$E2E_PANE" prefix)"; own="${own:-$(inner show -gv prefix)}"; echo "${own/#Invalid#*/None}"; }  # as 3.1 shows None
has() { screen | grep -q "$@"; }

few="$E2E_TMP/few.txt"
printf 'see /tmp/alpha/one.txt here\nand 10.11.12.13 there\n' > "$few"

many="$E2E_TMP/many.txt"
for i in {10..29}; do printf '/tmp/f%s/a /tmp/g%s/b\n' "$i" "$i"; done > "$many"

# Picking a hint
e2e_start "$few" @fingers-keyboard-layout qwerty-homerow
enter_fingers --patterns ip
hint="$(at 's/^and \([a-z]\)0\.11.*/\1/p')"
press "$hint"
check "picking a hint runs the main action" ran
check_eq "the action reads the match" 10.11.12.13 cat "$E2E_TMP/action-stdin"
check "picking a hint leaves fingers mode" restored
check_eq "the prefix is restored" C-a prefix
check_eq "no session key table is left" "" inner show -qv key-table

# Cancelling. With this many matches on few letters, hints are two letters long.
first_letter() { at 's/^\([a-z]\)[a-z]mp.*/\1/p'; }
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
wait_for restored
sleep 0.3
check "Escape after part of a shifted hint runs no action" not_ran

e2e_start "$few"
enter_fingers --patterns ip
hint="$(at 's/^and \([a-z]\)0\.11.*/\1/p')"
press Tab "$hint" q
wait_for restored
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
wait_for restored
check_eq "a session prefix does not replace the global one" C-a inner show -gv prefix
check_eq "a session prefix is put back" C-x prefix

# Other sessions keep theirs
e2e_start "$few"
inner new-session -d -s other cat
enter_fingers
check_eq "the prefix is off in fingers mode" None prefix
check_eq "the pane stays in its session" '$0' pane_format '#{session_id}'
check_eq "other sessions keep their prefix" C-a inner show -gv prefix
press Escape
wait_for restored
check_eq "no session prefix is left" "" inner show -qv -t "$E2E_PANE" prefix

# Killing fingers must not strand the pane
kill_fingers() {
  local pid
  pid="$(running_pid)"
  kill -KILL "$pid"
  wait_for eval "! kill -0 $pid 2> /dev/null"
}
for sig in TERM HUP INT; do
  e2e_start "$few"
  window="$(inner display-message -p -t "$E2E_PANE" '#{window_id}')"
  enter_fingers
  kill "-$sig" "$(running_pid)"
  check "SIG$sig leaves fingers mode" restored
  check_eq "SIG$sig puts the pane back" "$window" pane_format '#{window_id}'
  check_eq "SIG$sig restores the prefix" C-a prefix
done

e2e_start "$few"
enter_fingers
kill_fingers
# the first one may only close the "returned 137" view tmux opens
check "a key gets out after SIGKILL" press_until not_in_fingers q
check "a key puts the pane back after SIGKILL" fingers_window_gone
check_eq "a key restores the prefix after SIGKILL" C-a prefix

e2e_start "$few"
window="$(inner display-message -p -t "$E2E_PANE" '#{window_id}')"
enter_fingers
kill_fingers
enter_fingers
check "starting again cleans up after SIGKILL" press_until restored q
check_eq "starting again puts the pane back" "$window" pane_format '#{window_id}'
check_eq "starting again restores the prefix" C-a prefix

# A second start replaces the first
e2e_start "$few"
enter_fingers
start_fingers
check "a second start leaves one fingers window" eval '[[ "$(inner list-panes -a -F "#{window_name} #{pane_title}" | grep -cF "[fingers]")" == 1 ]]'
press Escape
check "a second start can be left" restored
check_eq "a second start keeps the prefix" C-a prefix

# Whatever is shown
e2e_start "$few"
enter_fingers
press '?'
wait_for has "pick several"
kill -TERM "$(running_pid)"
check "SIGTERM leaves fingers mode with the help open" restored

# Nobody left
e2e_start "$few"
enter_fingers
sleep 1.5
inner detach-client
check "detaching leaves fingers mode" eval 'fingers_window_gone && [[ ! -e "$E2E_STATE/running.json" ]]'

# tmux ending
e2e_start "$few"
enter_fingers
pid="$(running_pid)"
inner kill-server
check "fingers ends with tmux" eval "! kill -0 $pid 2> /dev/null"
e2e_start "$few"
enter_fingers
pid="$(running_pid)"
rm -r "$E2E_STATE"
kill -TERM "$pid"
check "SIGTERM works without the state directory" eval "fingers_window_gone && not_in_fingers && ! kill -0 $pid 2> /dev/null"

# A window of another size
if tmux_has 3.1; then
  e2e_start "$few"
  enter_fingers
  outer resize-window -x 60 -y 20
  check "a resize leaves fingers mode" restored
  check "and shows the pane" has "^and 10.11.12.13"
fi

# Jump mode: the cursor lands on the match after a blank first line (#142)
blank="$E2E_TMP/blank.txt"
printf '\nab 10.11.12.13\n' > "$blank"
e2e_start "$blank" @fingers-show-copied-notification 1
inner set-buffer kept
enter_fingers --mode jump --patterns ip
hint="$(at 's/^ab \([a-z]\)0\.11.*/\1/p')"
press "$hint"
wait_for restored
tmux_has 3.1 && check_eq "jump lands on the match" 3,1 cursor
check_eq "jump mode copies nothing" kept inner save-buffer -

# A directory that is gone must not stop the action
gone="$E2E_TMP/gone"
mkdir "$gone"
e2e_start "$few"
inner select-pane -t "$E2E_PANE" -T ""
inner respawn-pane -k -t "$E2E_PANE" -c "$gone" "$(shows "$few")"
wait_for shown
rmdir "$gone"
enter_fingers --patterns ip
hint="$(at 's/^and \([a-z]\)0\.11.*/\1/p')"
press "$hint"
check "the action runs when the pane's directory is gone" ran

# :jump: lands on a match after and inside wrapped lines
wrapped="$E2E_TMP/wrapped.txt"
{ printf 'x%.0s' {1..170}; printf '\nab 10.11.12.13\n'; } > "$wrapped"
e2e_start "$wrapped" @fingers-main-action :jump:
enter_fingers --patterns ip
hint="$(at 's/^ab \([a-z]\)0\.11.*/\1/p')"
press "$hint"
wait_for restored
tmux_has 3.1 && check_eq ":jump: lands below wrapped lines" 3,3 cursor

{ printf 'x%.0s' {1..100}; printf ' 10.11.12.13\n'; } > "$wrapped"
e2e_start "$wrapped" @fingers-main-action :jump:
enter_fingers --patterns ip
hint="$(at 's/^x* \([a-z]\)0\.11.*/\1/p')"
press "$hint"
wait_for restored
tmux_has 3.1 && check_eq ":jump: lands inside a wrapped line" 21,1 cursor

# Keys typed at once stay in order
e2e_start "$many" @fingers-keyboard-layout qwerty-homerow
for line in 11 12 14 17 20 23 26 29; do
  rm -f "$E2E_TMP"/action-*
  enter_fingers
  wait_for has "^[a-z]*mp/f29"
  outer send-keys -l "$(at "s/^\([a-z][a-z]\)mp\/f$line.*/\1/p; s/^\([a-z][a-z][^m]\)p\/f$line.*/\1/p")"
  check_eq "a hint typed at once picks f$line" "/tmp/f$line/a" cat "$E2E_TMP/action-stdin"
  wait_for restored
done

# Wrong letters, Backspace, help
e2e_start "$many" @fingers-keyboard-layout qwerty-homerow
enter_fingers
wait_for has "^[a-z][a-z]mp/f29.*[a-z][a-z]mp/g29"
before="$(screen)"
letter="$(first_letter)"
# the help after it shows that the letter was taken
press x '?'
wait_for has "pick several"
press q
check_eq "a letter that starts no hint is ignored" "$before" screen
press "$letter"
check "the typed letter is dimmed" eval 'outer capture-pane -pe | grep -q "\[2m$letter"'
check "a letter hides the other hints" eval '[[ "$(screen)" != "$before" ]]'
press BSpace
check_eq "Backspace takes the letter back" "$before" screen
press '?'
check "? shows the keys" eval 'screen | grep -q "pick several"'
press q
check_eq "a key closes the help" "$before" screen
check "closing the help does not leave" in_fingers
press q
check "q leaves after the help" restored

# Actions
e2e_start "$few" @fingers-main-action :copy-line:
enter_fingers --patterns ip
hint="$(at 's/^and \([a-z]\)0\.11.*/\1/p')"
press "$hint"
wait_for restored
check_eq ":copy-line: copies the line" "and 10.11.12.13 there" inner save-buffer -

mkdir -p "$E2E_TMP/bin"
cat > "$E2E_TMP/bin/xdg-open" <<OPEN
#!/bin/sh
printf '%s|' "\$@" "\$PANE_ID" > "$E2E_TMP/opened"
OPEN
chmod +x "$E2E_TMP/bin/xdg-open"
printf "go it's a b now\n" > "$E2E_TMP/quote.txt"
PATH="$E2E_TMP/bin:$PATH" e2e_start "$E2E_TMP/quote.txt" @fingers-main-action :open: @fingers-pattern-q "it's a b"
enter_fingers --patterns q
hint="$(at "s/^go \\([a-z]\\)t's.*/\\1/p")"
press "$hint"
wait_for test -e "$E2E_TMP/opened"
check_eq ":open: passes quotes and spaces, and the pane" "it's a b|$E2E_PANE|" cat "$E2E_TMP/opened"

# An action that prints, and one that fails
cat > "$E2E_TMP/prints" <<PRINTS
#!/bin/sh
set -e
cat > /dev/null
sleep 1
echo one
sleep 0.2
echo two
touch "$E2E_TMP/printed"
PRINTS
chmod +x "$E2E_TMP/prints"
e2e_start "$few" @fingers-main-action "$E2E_TMP/prints"
enter_fingers --patterns ip
press "$(at 's/^and \([a-z]\)0\.11.*/\1/p')"
check "an action can print after fingers mode" test -e "$E2E_TMP/printed"

printf '#!/bin/sh\necho "went wrong" >&2\nexit 3\n' > "$E2E_TMP/prints"
e2e_start "$few" @fingers-main-action "$E2E_TMP/prints"
enter_fingers --patterns ip
press "$(at 's/^and \([a-z]\)0\.11.*/\1/p')"
check "a failed action says so" eval 'inner show-messages | grep -qF "the action failed: 3: went wrong" || screen | grep -qF "the action failed: 3: went wrong"'

# Several picks, one taken back
two="$E2E_TMP/two.txt"
printf 'a 10.1.1.1 10.2.2.2\n' > "$two"
e2e_start "$two"
enter_fingers --patterns ip
first="$(at 's/^a \([a-z]\)0\.1.*/\1/p')"
second="$(at 's/^a .* \([a-z]\)0\.2.*/\1/p')"
press Tab "$first" "$second" "$first" Tab
wait_for ran
check_eq "picking a match again takes it back" 10.2.2.2 cat "$E2E_TMP/action-stdin"

enter_fingers --patterns ip
press Tab "$first" "$second" Enter
wait_for restored
check_eq "Enter joins the picks" 10.1.1.110.2.2.2 cat "$E2E_TMP/action-stdin"

# Files in the pane's directory, their lines, and text to leave out
mkdir -p "$E2E_TMP/files"
touch "$E2E_TMP/files/notes.txt"
printf 'in notes.txt:12 and other.txt\nvm 10.11.12.13\n' > "$E2E_TMP/names.txt"
printf '#!/bin/sh\necho "$(cat) $MATCH_LINE" > "%s"\n' "$E2E_TMP/place" > "$E2E_TMP/place-action"
chmod +x "$E2E_TMP/place-action"
e2e_start "$E2E_TMP/names.txt" @fingers-main-action "$E2E_TMP/place-action" @fingers-exclude-vm 'vm \S+'
inner select-pane -t "$E2E_PANE" -T ""
inner respawn-pane -k -t "$E2E_PANE" -c "$E2E_TMP/files" "$(shows "$E2E_TMP/names.txt")"
wait_for shown
enter_fingers
check "a file of the pane's directory is hinted" has "^in [a-z]otes.txt:12 and other.txt"
check "excluded text is not" has "^vm 10.11"
press "$(at 's/^in \([a-z]\)otes.*/\1/p')"
check_eq "the action gets the line" "notes.txt 12" cat "$E2E_TMP/place"

# :select:, letters of one's own, and a separator
e2e_start "$two" @fingers-main-action :select: @fingers-alphabet-override xyz
inner set-buffer kept
enter_fingers --patterns ip
check "hints use the letters given" has "^a [xyz]0.1.1.1 [xyz]0.2"
press "$(at 's/^a .* \([xyz]\)0\.2.*/\1/p')"
wait_for restored
check_eq ":select: copies nothing" kept inner save-buffer -
inner send-keys -t "$E2E_PANE" -X copy-selection
check_eq ":select: selects the match" 10.2.2.2 inner save-buffer -

e2e_start "$two" @fingers-multi-separator '\n'
enter_fingers --patterns ip
first="$(at 's/^a \([a-z]\)0\.1.*/\1/p')"
second="$(at 's/^a .* \([a-z]\)0\.2.*/\1/p')"
press Tab "$first" "$second" Tab
wait_for ran
check_eq "picks can be a line each" "10.1.1.1 10.2.2.2" eval 'xargs < "$E2E_TMP/action-stdin"; [[ "$(wc -l < "$E2E_TMP/action-stdin")" == 1 ]]'

# Colors
printf '\033[32mgreen\033[0m 10.1.1.1 \033[44mblue\033[0m\n' > "$E2E_TMP/colors.txt"
e2e_start "$E2E_TMP/colors.txt" @fingers-keep-colors 1 @fingers-highlight-style-ip fg=red
enter_fingers
check "the pane keeps its colors" eval 'outer capture-pane -pe | grep -q "\[32mgreen.*\[44mblue"'
check "a pattern has its own highlight" eval 'outer capture-pane -pe | grep -q "\[\(31\|38;5;1\)m\(.\[49m\)\?0.1.1.1"'
press Escape
wait_for restored

# A pattern PCRE gives up on
{ printf 'x%.0s' {1..60}; printf '\n10.11.12.13\n'; } > "$E2E_TMP/hard.txt"
e2e_start "$E2E_TMP/hard.txt" @fingers-pattern-hard '(x+x+)+y'
enter_fingers
check "a pattern that fails leaves the others" has "^[a-z]0\.11"
check "and is named" eval 'inner show-messages | grep -qF "for this text: hard" || screen | grep -qF "for this text: hard"'
press Escape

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
wait_for eval 'inner list-keys -T prefix | grep -qF "with a space"'
outer send-keys C-a F
check "it starts from a directory with a space" in_fingers
press Escape
check "its keys work from a directory with a space" restored

# Patterns on and off
pattern_key() { screen | sed -n "s/.*│ \([a-zA-Z]\) .*\[.\] $1 .*/\1/p"; }
off_option() { inner show -qv -t "$E2E_PANE" @fingers-off-patterns; }
e2e_start "$few" @fingers-pattern-there 'there'
enter_fingers
press ,
check ", shows the patterns" eval 'screen | grep -qF "[x] ip"'
key="$(read_until pattern_key ip)"
press "$key"
check "a letter turns a pattern off" eval 'screen | grep -qF "[ ] ip"'
check_eq "turning a pattern off is kept for the session" =ip off_option
press q
check "closing the patterns does not leave" in_fingers
check "the hints follow the patterns" eval 'screen | grep -q "^and 10.11.12.13 [a-z]here"'
press Escape
wait_for restored
enter_fingers
check "the session remembers" eval 'screen | grep -q "^and 10.11.12.13 [a-z]here"'
press , Enter
check "Enter saves" eval 'screen | grep -qF "saved for all sessions"'
check_eq "saving leaves nothing in the session" "" off_option
press "$key"
check_eq "a session can differ from what is saved" = off_option
press BSpace
check "Backspace goes back to what is saved" eval 'screen | grep -qF "[ ] ip"'
press q q
check "q leaves after the patterns" restored
e2e_start "$few" @fingers-pattern-there 'there'
enter_fingers
check "a new server keeps what is saved" eval 'screen | grep -q "^and 10.11.12.13 [a-z]here"'
press Escape
wait_for restored
enter_fingers --patterns ip
check "--patterns ignores what is off" eval 'screen | grep -q "^and [a-z]0.11.12.13 there"'
press Escape
rm -f "$XDG_STATE_HOME/tmux-fingers/off-patterns.json"

# Every match, history included
long="$E2E_TMP/long.txt"
{ echo 'first 10.11.12.13'; seq -f 'line-%g-x' 1 100; printf 'w%.0s' {1..100}; echo ' 10.11.12.14'; seq -f 'line-%g-x' 1 30; echo 'last 10.11.12.15 cmd-end'; echo cmd-end; } > "$long"
e2e_start "$long" @fingers-enabled-builtin-patterns ip
listed="$(TMUX="$E2E_INNER,$(inner display-message -p '#{pid}'),0" "$E2E_ROOT/bin/tmux-fingers" matches "$E2E_PANE")"
listed="$(grep -P "^\d" <<< "$listed")"
check_eq "matches lists all, the lowest first" "15 14 13" echo "$(cut -f6 <<< "$listed" | sed 's/.*\.//' | xargs)"
check_eq "matches names the pattern" ip echo "$(cut -f5 <<< "$listed" | sort -u)"
show_match() { inner run-shell "$E2E_ROOT/bin/tmux-fingers show-match $E2E_PANE $(sed -n "$1p" <<< "$listed" | cut -f1-3 | tr '\t' ' ')"; }
selected() { inner display-message -p -t "$E2E_PANE" '#{selection_present}'; }
for match in 1:10.11.12.15 2:10.11.12.14 3:10.11.12.13 1:10.11.12.15; do
  show_match "${match%%:*}"
  check_eq "show-match selects ${match##*:}" 1 selected
  inner send-keys -t "$E2E_PANE" -X copy-selection-no-clear
  check_eq "show-match finds ${match##*:}" "${match##*:}" inner save-buffer -
done
enter_fingers
check "a line that reads cmd-end changes nothing" eval 'screen | grep -q "line-"'
press Escape
check "and fingers mode ends" restored

# Hyperlinks
# tmux keeps them since 3.4
if tmux_has 3.4; then
  links="$E2E_TMP/links.txt"
  printf '\033[31msee \033]8;;https://example.com/a?b;c\033\\the docs\033]8;;\033\\ and 10.11.12.13\033[0m\n' > "$links"
  e2e_start "$links"
  enter_fingers --patterns hyperlink
  check "a hyperlink is hinted" eval 'screen | grep -q "^see [a-z]he docs and 10"'
  press "$(at 's/^see \([a-z]\)he docs.*/\1/p')"
  wait_for ran
  check_eq "a hyperlink gives its link" "https://example.com/a?b;c" cat "$E2E_TMP/action-stdin"
  wait_for restored
  enter_fingers
  check "hyperlinks are hinted with the patterns" eval 'screen | grep -q "^see [a-z]he docs and [a-z]0"'
  press ,
  press "$(read_until pattern_key hyperlink)"
  check "hyperlinks can be turned off" eval 'screen | grep -q "^see the docs and [a-z]0"'
  press q q
  wait_for restored
  e2e_start "$links" @fingers-hyperlinks 0
  enter_fingers
  check "@fingers-hyperlinks 0 leaves them out" eval 'screen | grep -q "^see the docs and [a-z]0"'
  press Escape
fi

top_rows() { screen | head -20; }

# A zoomed pane in copy mode stays where it is
# swap-pane keeps the zoom since 3.1
if tmux_has 3.1; then
  e2e_start "$long"
  inner split-window -d -t "$E2E_PANE" "cat"
  inner resize-pane -Z -t "$E2E_PANE"
  inner copy-mode -t "$E2E_PANE"
  inner send-keys -t "$E2E_PANE" -X -N 40 scroll-up
  wait_for has "\[40/"
  before="$(screen)"
  scrolled="$(pane_format '#{scroll_position}')"
  enter_fingers
  check "hints in a zoomed pane are on what it shows" eval '[[ "$(screen | grep -c "^.*line-\|^.ine-")" -ge 20 ]]'
  press Escape
  wait_for restored
  check_eq "a zoomed pane keeps its scroll" "$scrolled" pane_format '#{scroll_position}'
  check_eq "a zoomed pane shows the same after" "$(head -20 <<< "$before")" top_rows
  check_eq "it stays zoomed" 1 pane_format '#{window_zoomed_flag}'
fi

# Any text
e2e_start "$many" @fingers-main-action "$E2E_TMP/action"
enter_fingers --query F21/A
check "--query hints any text" has "^/tmp/[a-z]21/a /tmp/g21"
check "--query hints nothing else" has "^/tmp/f20/a /tmp/g20"
press Escape
wait_for restored
printf '%s\n' "price (a+b)* 'q' #{z}" > "$E2E_TMP/odd.txt"
e2e_start "$E2E_TMP/odd.txt"
inner set -g @text "(a+b)* 'q' #"
enter_fingers --query-option @text
check "--query-option takes any characters" has "^price [a-z]a+b"
press "$(at 's/^price \([a-z]\)a+b.*/\1/p')"
check_eq "--query gives the text" "(a+b)* 'q' #" cat "$E2E_TMP/action-stdin"
wait_for restored
inner set -g @text ""
inner run-shell "$E2E_ROOT/bin/tmux-fingers start $E2E_PANE --query-option @text"
check "an empty query changes nothing" restored

# Floating panes
if inner list-commands -F '#{command_list_name}' | grep -qx new-pane; then
  e2e_start "$few" @fingers-floating-pane 1
  inner split-window -h -d -t "$E2E_PANE" cat
  place="$(pane_format '#{window_id} #{pane_left},#{pane_top} #{pane_width}x#{pane_height}')"
  enter_fingers --patterns ip
  check "hints can float" eval '[[ "$(inner list-panes -F "#{pane_title} #{pane_floating_flag} #{pane_active}")" == *"[fingers] 1 1"* ]]'
  check_eq "the pane below stays" "$place" pane_format '#{window_id} #{pane_left},#{pane_top} #{pane_width}x#{pane_height}'
  press "$(at 's/^and \([a-z]\)0\.11.*/\1/p')"
  check "a floating hint runs the main action" ran
  check "and leaves" restored
  check_eq "the pane is active again" 1 pane_format '#{pane_active}'
else
  e2e_start "$few" @fingers-floating-pane 1
  enter_fingers --patterns ip
  check "without floating panes the hints still show" has "^and [a-z]0.11"
fi

# Notification
e2e_start "$few" @fingers-show-copied-notification 1
inner set -g status on
enter_fingers --patterns ip
hint="$(at 's/^and \([a-z]\)0\.11.*/\1/p')"
press "$hint"
check "the copied notification shows" eval 'inner show-messages | grep -qF "Copied: 10.11.12.13" || screen | grep -qF "Copied: 10.11.12.13"'

# Wide characters must not wrap the overlay
wide="$E2E_TMP/wide.txt"
printf '最終形のテストです 最終形のテストです\nnext 10.11.12.13\n' > "$wide"
e2e_start "$wide"
enter_fingers --patterns ip
check "wide characters do not push lines down" eval 'screen | sed -n 1p | grep -q "^最" && screen | sed -n 2p | grep -q "^next "'
press Escape

# The hints leave everything else where it was
printf 'top\na \xe2\x9d\xa4\xef\xb8\x8f x 10.11.12.13\n\xe6\x97\xa5\xe6\x9c\xac\tend\n\xe6\x97\xa5\xe6\x9c\xacx\tend\n' > "$wide"
masked() { screen | sed -e '/10\.11/d; /[a-z]0\.11/d; /x/d'; }
e2e_start "$wide" @fingers-pattern-w '日本x'
before="$(masked)"
enter_fingers
wait_for has "[a-z]0\.11"
check_eq "emoji and tabs after wide characters stay in place" "$before" masked
check "a hint over a wide character takes its place" has "^[a-z] 本x   end"
press Escape


# Odd places
mkdir -p "$E2E_TMP/a\"b"
e2e_start "$few"
inner respawn-pane -k -t "$E2E_PANE" -c "$E2E_TMP/a\"b" "$(shows "$few")"
wait_for shown
enter_fingers --patterns ip
check "a directory can have a quote in its name" has '^and [a-z]0\.11'
press q
wait_for restored
inner run-shell -b "$E2E_ROOT/bin/tmux-fingers start %99"
check "a start that fails says so" has '\[tmux-fingers\]'

e2e_start "$few"
inner run-shell -t "$E2E_PANE" 'echo 172.16.0.9 in view mode'
wait_for has 172.16.0.9
if tmux_has 3.6; then
  enter_fingers --patterns ip
  check "what another mode shows is hinted" has '^[a-z]72\.16\.0\.9'
else
  inner run-shell -b "$E2E_ROOT/bin/tmux-fingers start $E2E_PANE"
  check "another mode that tmux does not tell of is named" has 'since 3.6'
  check "and fingers mode is left" restored
fi

# The window
e2e_start "$few"
inner new-window -d -n other cat
enter_fingers
sleep 1
inner select-window -t other
check "going to another window leaves fingers mode" restored

e2e_start "$few"
inner set -g automatic-rename on
inner respawn-pane -k -t "$E2E_PANE" "cat '$few'; printf '\033]2;shown\033\\\\'; exec sleep 500"
check_eq "a window is named after its program" sleep pane_format '#{window_name}'
enter_fingers
sleep 1.2
check_eq "and keeps that name" sleep inner display-message -p '#{window_name}'
press q
wait_for restored
check_eq "which is automatic again after" "" inner show -wqv -t "$E2E_PANE" automatic-rename

e2e_start "$few"
inner rename-window mine
enter_fingers
press q
wait_for restored
check_eq "a name given by hand stays so" off inner show -wqv -t "$E2E_PANE" automatic-rename

e2e_start "$few"
inner split-window -h -l 70 cat
inner select-pane -t "$E2E_PANE"
enter_fingers --patterns ip
press ','
check "a pane too small for the patterns says so" has 'too small'
press '?'
sleep 0.3
check "and shows nothing that keeps it open" in_fingers
press q
check "so one q leaves" restored

# Slow patterns
printf '%060d 10.1.1.1\n' 0 | tr 0 x | sed 's/1x\.1\.1\.1/10.1.1.1/; s/ 1x/ 10/' > "$E2E_TMP/slow.txt"
e2e_start "$E2E_TMP/slow.txt" @fingers-exclude-slow '(x+x+)+y|\b\B'
enter_fingers --patterns ip
check "an exclusion that is too slow is named" has 'exclude-slow'
check "and left out" in_fingers
e2e_start "$E2E_TMP/slow.txt" @fingers-pattern-slow '(x+x+)+y|\b\B'
inner run-shell "$E2E_ROOT/bin/tmux-fingers matches $E2E_PANE > $E2E_TMP/matches 2> /dev/null"
check "matches leaves out a pattern that is too slow" grep -q '10.1.1.1$' "$E2E_TMP/matches"

# After an update
e2e_start "$few" @fingers-hint-position right
python3 - "$E2E_STATE/config.json" << 'PYTHON'
import json, sys
config = json.load(open(sys.argv[1]))
del config["multi_separator"]
json.dump(config, open(sys.argv[1], "w"))
PYTHON
enter_fingers --patterns ip
check "a config without a new option keeps the others" has '^and 10\.11\.12\.1[a-z]'

check "TMUX can be anything" env TMUX=x "$E2E_ROOT/bin/tmux-fingers" version

# Options
e2e_start "$few" @fingers-key g @fingers-jump-key ''
check "a key can be left out" eval '! inner list-keys -T prefix | grep -q "mode jump"'
inner set -g @fingers-key h
inner run-shell "$E2E_ROOT/bin/tmux-fingers load-config"
check "a new key replaces the old one" eval 'inner list-keys -T prefix | grep -q " h  *run-shell.*tmux-fingers start" && ! inner list-keys -T prefix | grep -q " g  *run-shell.*tmux-fingers start"'
inner bind -T fingers F5 run-shell "$E2E_ROOT/bin/tmux-fingers send-input noop"
inner bind -T fingers F6 display-message hello
inner run-shell "$E2E_ROOT/bin/tmux-fingers load-config"
check "keys that fingers no longer has go, others stay" eval 'inner list-keys -T fingers | grep -q F6 && ! inner list-keys -T fingers | grep -q F5'
check_eq "all others are there still" 1 eval 'inner list-keys -T fingers | grep -c "hint:a:main"'

e2e_start "$few" @fingers-pattern-my-pat here
start_fingers --patterns my-pat
check "a pattern's name can have a dash" has ' [a-z]ere'
press q
wait_for restored
start_fingers --patterns my_pat
check "or as it was before" has ' [a-z]ere'

# Several picks
printf 'one 10.0.0.1\ntwo 10.0.0.2\n' > "$E2E_TMP/two.txt"
e2e_start "$E2E_TMP/two.txt" @fingers-main-action :copy-line:
enter_fingers --patterns ip
one="$(at 's/^one \([a-z]\)0\.0.*/\1/p')"
two="$(at 's/^two \([a-z]\)0\.0.*/\1/p')"
press Tab "$one" "$two"
check "what is picked is counted" has ' 2 picked'
press Tab
check_eq "several picks copy their lines" "$(cat "$E2E_TMP/two.txt")" inner show-buffer

e2e_start "$E2E_TMP/two.txt" @fingers-main-action :select:
enter_fingers --patterns ip
two="$(at 's/^two \([a-z]\)0\.0.*/\1/p')"
press Tab "$two" Tab
check_eq "the last pick can be selected" 1 pane_format '#{pane_in_mode}'

# The pattern's name
cat > "$E2E_TMP/pattern-action" << ACTION
#!/bin/sh
echo "\$MATCH_PATTERN" > "$E2E_TMP/action-pattern"
ACTION
chmod +x "$E2E_TMP/pattern-action"
e2e_start "$few" @fingers-main-action "$E2E_TMP/pattern-action"
enter_fingers
press "$(at 's/^and \([a-z]\)0\.11.*/\1/p')"
check_eq "an action is told the pattern" ip cat "$E2E_TMP/action-pattern"

# Boxes of old programs
printf '\033(0lqk\033(B 10.0.0.1\n' > "$E2E_TMP/box.txt"
e2e_start "$few"
inner respawn-pane -k -t "$E2E_PANE" "$(shows "$E2E_TMP/box.txt")"
wait_for has '10\.0\.0\.1'
enter_fingers
check "lines are drawn as lines" has '^┌─┐ [a-z]0\.0'

echo "1..$E2E_CHECKS"
((E2E_FAILURES == 0)) || { echo "$E2E_FAILURES failed"; [[ -s "$E2E_TMP/log" ]] && cat "$E2E_TMP/log"; exit 1; }
