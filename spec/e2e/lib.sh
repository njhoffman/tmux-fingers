# shellcheck shell=bash
# Helpers for end-to-end checks: an inner tmux server running tmux-fingers, seen
# by a client that lives in a pane of an outer server, so keys can be typed.
# Nothing touches the user's own tmux server, state directory or shell history.

E2E_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
E2E_TMP="$(mktemp -d)"
E2E_INNER="$E2E_TMP/inner"
E2E_OUTER="$E2E_TMP/outer"
E2E_FAILURES=0

unset TMUX TMUX_PANE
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

# wait_for CMD...: until CMD succeeds, for at most 5 seconds.
wait_for() {
  local _
  for _ in {1..100}; do
    "$@" && return 0
    sleep 0.05
  done
  return 1
}

# e2e_start FILE [OPTION VALUE]...: a fresh server whose pane shows FILE.
e2e_start() {
  local file="$1"
  shift
  e2e_stop
  rm -f "$E2E_TMP"/action-*
  cat > "$E2E_TMP/action" <<ACTION
#!/bin/sh
cat > "$E2E_TMP/action-stdin"
touch "$E2E_TMP/action-ran"
ACTION
  chmod +x "$E2E_TMP/action"

  inner -f /dev/null new-session -d -x 80 -y 24 "cat '$file'; exec cat > /dev/null"
  inner set -g status off
  inner set -g escape-time 0
  inner set -g prefix C-a
  inner set -g @fingers-use-system-clipboard 0
  inner set -g @fingers-main-action "$E2E_TMP/action"
  while (($# > 1)); do
    inner set -g "$1" "$2"
    shift 2
  done
  inner run-shell "$E2E_ROOT/bin/tmux-fingers load-config"
  outer -f /dev/null new-session -d -x 80 -y 24 "TMUX= tmux -S '$E2E_INNER' attach"
  outer set -g status off
  # shellcheck disable=SC2016
  wait_for eval '[[ -n "$(inner list-clients)" ]]'
  E2E_PANE="$(inner display-message -p '#{pane_id}')"
  sleep 0.3
}

screen() { outer capture-pane -p; }
press() {
  local key
  for key in "$@"; do
    outer send-keys "$key"
    sleep 0.25
  done
}
in_fingers() { [[ "$(inner list-clients -F '#{client_key_table}')" == fingers ]]; }
not_in_fingers() { ! in_fingers; }
fingers_window_gone() { ! inner list-windows -a -F '#{window_name}' | grep -qF '[fingers]'; }
enter_fingers() {
  inner run-shell -b "$E2E_ROOT/bin/tmux-fingers start $E2E_PANE $* >> $E2E_TMP/log 2>&1"
  wait_for in_fingers
  sleep 0.3
}

check() {
  local name="$1"
  shift
  if "$@"; then
    echo "ok - $name"
  else
    echo "not ok - $name"
    E2E_FAILURES=$((E2E_FAILURES + 1))
  fi
}
check_eq() {
  if [[ "$2" == "$3" ]]; then
    echo "ok - $1"
  else
    printf 'not ok - %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"
    E2E_FAILURES=$((E2E_FAILURES + 1))
  fi
}
