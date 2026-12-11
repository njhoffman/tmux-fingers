# shellcheck shell=bash
# Helpers for end-to-end checks: an inner tmux server running tmux-fingers, seen
# by a client that lives in a pane of an outer server, so keys can be typed.
# Nothing touches the user's own tmux server, state directory or shell history.

E2E_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
E2E_TMP="$(mktemp -d)"
E2E_INNER="$E2E_TMP/inner"
E2E_OUTER="$E2E_TMP/outer"
E2E_FAILURES=0
E2E_CHECKS=0
E2E_SERVERS=0
# seconds to wait for what should happen: long, as only a failure takes all of it
E2E_WAIT="${E2E_WAIT:-30}"

unset TMUX TMUX_PANE
# tmux takes vi or emacs keys from these
unset EDITOR VISUAL
export SHELL_HISTORY=off HISTFILE=''
export XDG_STATE_HOME="$E2E_TMP/state"
export TERM=screen-256color SHELL=/bin/sh

inner() { tmux -S "$E2E_INNER" "$@"; }
outer() { tmux -S "$E2E_OUTER" "$@"; }

e2e_stop() {
  inner kill-server 2> /dev/null || true
  outer kill-server 2> /dev/null || true
  return 0
}
trap 'e2e_stop; rm -rf "$E2E_TMP"' EXIT

# wait_for CMD...: until CMD succeeds, for at most E2E_WAIT seconds.
wait_for() {
  local deadline=$((SECONDS + E2E_WAIT))
  until "$@"; do
    ((SECONDS < deadline)) || return 1
    sleep 0.05
  done
}

# read_until CMD...: what CMD prints, once it prints something.
read_until() {
  local deadline=$((SECONDS + E2E_WAIT)) text
  until text="$("$@")" && [[ -n "$text" ]]; do
    ((SECONDS < deadline)) || return 1
    sleep 0.05
  done
  printf '%s\n' "$text"
}

# shows FILE: a command for a pane that shows FILE and then sets its title
shows() { printf "%s" "cat '$1'; printf '\\033]2;shown\\033\\\\'; exec cat > /dev/null"; }
shown() {
  [[ "$(inner display-message -p -t "$E2E_PANE" '#{pane_title}')" == shown ]] &&
    [[ "$(screen | letters)" == "$(inner capture-pane -p -t "$E2E_PANE" | letters)" ]]
}
# without what two versions of tmux can give another width
letters() { LC_ALL=C tr -cd '!-~\n'; }

# e2e_start FILE [OPTION VALUE]...: a fresh server whose pane shows FILE.
e2e_start() {
  local file="$1"
  shift
  e2e_stop
  rm -f "$E2E_TMP"/action-*
  # new sockets, as a server that was told to stop may still hold its own
  E2E_SERVERS=$((E2E_SERVERS + 1))
  E2E_INNER="$E2E_TMP/inner.$E2E_SERVERS"
  E2E_OUTER="$E2E_TMP/outer.$E2E_SERVERS"
  cat > "$E2E_TMP/action" <<ACTION
#!/bin/sh
cat > "$E2E_TMP/action-stdin"
touch "$E2E_TMP/action-ran"
ACTION
  chmod +x "$E2E_TMP/action"

  inner -f /dev/null new-session -d -x 80 -y 24 "$(shows "$file")"
  inner set -g status off
  inner set -g escape-time 0
  # tmux 3.2 and 3.3 can crash when they copy with it on
  inner set -s set-clipboard off
  # keys that come in quickly are not a paste
  inner set -g assume-paste-time 0
  inner set -g prefix C-a
  inner set -g @fingers-use-system-clipboard 0
  inner set -g @fingers-main-action "$E2E_TMP/action"
  # shellcheck disable=SC2086 # several options and values
  set -- ${E2E_OPTIONS:-} "$@"
  while (($# > 1)); do
    inner set -g "$1" "$2"
    shift 2
  done
  inner run-shell "$E2E_ROOT/bin/tmux-fingers load-config"
  # what it says about a bad option covers the pane
  inner send-keys -t : -X cancel 2> /dev/null
  outer -f /dev/null new-session -d -x 80 -y 24 "TMUX= tmux -S '$E2E_INNER' attach"
  outer set -g status off
  # shellcheck disable=SC2016
  wait_for eval '[[ -n "$(inner list-clients)" ]]'
  E2E_PANE="$(inner display-message -p '#{pane_id}')"
  E2E_STATE="$XDG_STATE_HOME/tmux-fingers/tmux-$(inner display-message -p '#{pid}')"
  wait_for shown || echo "# e2e_start waited in vain for the pane to show $file"
}

# tmux_has VERSION: whether the tmux that runs is that new
tmux_has() { printf '%s\n' "$1" "$(tmux -V | grep -oE '[0-9]+\.[0-9]+')" | sort -VC; }

screen() { outer capture-pane -p; }
# Fast, but not so fast that Escape and the next key become one
press() {
  local key
  for key in "$@"; do
    outer send-keys "$key"
    sleep 0.1
  done
}
in_fingers() { [[ "$(inner list-clients -F '#{client_key_table}')" == fingers ]]; }
not_in_fingers() { ! in_fingers; }
# a window, or with @fingers-floating-pane a pane
fingers_window_gone() { ! inner list-panes -a -F '#{window_name} #{pane_title}' | grep -qF '[fingers]'; }
# The pid of the start command that has the keyboard. Never look for it by name:
# other runs of these checks have the same.
running_pid() { sed -n 's/.*"pid":\([0-9]*\).*/\1/p' "$E2E_STATE/running.json" 2> /dev/null; }
# restored: fingers mode has ended and everything is put back
restored() { not_in_fingers && fingers_window_gone && [[ ! -e "$E2E_STATE/running.json" ]]; }

# start_fingers ARG...: returns when the new start command takes the keys
start_fingers() {
  local before
  before="$(running_pid)"
  inner run-shell -b "$E2E_ROOT/bin/tmux-fingers start $E2E_PANE $* >> $E2E_TMP/log 2>&1"
  wait_for started_after "$before"
}
started_after() {
  local pid
  pid="$(running_pid)"
  [[ -n "$pid" && "$pid" != "$1" ]] && in_fingers
}
enter_fingers() { start_fingers "$@"; }

# press_until CMD KEY: KEY again and again until CMD succeeds
press_until() {
  local deadline=$((SECONDS + E2E_WAIT)) _
  while ((SECONDS < deadline)); do
    outer send-keys "$2"
    for _ in {1..20}; do
      "$1" && return 0
      sleep 0.05
    done
  done
  return 1
}

# check NAME CMD...: CMD succeeds, now or soon.
check() {
  local name="$1"
  shift
  E2E_CHECKS=$((E2E_CHECKS + 1))
  if wait_for "$@"; then
    echo "ok $E2E_CHECKS - $name"
  else
    echo "not ok $E2E_CHECKS - $name"
    E2E_FAILURES=$((E2E_FAILURES + 1))
  fi
}
# check_eq NAME EXPECTED CMD...: CMD prints EXPECTED, now or soon.
check_eq() {
  local name="$1" expected="$2"
  shift 2
  E2E_CHECKS=$((E2E_CHECKS + 1))
  if wait_for prints "$expected" "$@"; then
    echo "ok $E2E_CHECKS - $name"
  else
    printf 'not ok %s - %s\n#  expected: %s\n#  actual:   %s\n' "$E2E_CHECKS" "$name" "$expected" "$("$@" 2>&1)"
    E2E_FAILURES=$((E2E_FAILURES + 1))
  fi
}
prints() {
  local expected="$1"
  shift
  [[ "$("$@" 2> /dev/null)" == "$expected" ]]
}
