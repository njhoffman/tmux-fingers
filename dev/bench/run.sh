#!/usr/bin/env bash
# Times a tmux-fingers binary in private tmux servers and prints one JSON
# object: {"CASE": {"median": ms, "mean": ms, "stddev": ms, "min": ms}, ...}
#
# Usage: dev/bench/run.sh BINARY [RUNS]

set -euo pipefail

# The absolute path: the servers below run it from elsewhere
binary="$(realpath "$1")"
runs="${2:-60}"

# shellcheck source=../../spec/e2e/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../spec/e2e/lib.sh"
# 2.7.1 and older look for the state directory here
export XDG_DATA_HOME="$XDG_STATE_HOME"

columns=200
lines=50

# Screens to hint, the same in every run
sparse="$E2E_TMP/sparse.txt"
dense="$E2E_TMP/dense.txt"
wide="$E2E_TMP/wide.txt"
for ((i = 0; i < lines - 1; i++)); do
  printf 'line %s of ordinary prose with next to nothing in it to pick\n' "$((i % 10))"
done | sed '7s|.*|see /usr/share/doc/one for https://example.com/two|' > "$sparse"
for ((i = 0; i < lines - 1; i++)); do
  for ((j = 0; j < 12; j++)); do printf '%012x ' "$(((i * 12 + j) * 2654435761 + 1048576))"; done
  printf '\n'
done > "$dense"
for ((i = 0; i < lines - 1; i++)); do
  printf '最終形 %02d /tmp/日本/file%02d.txt\ttab\n' "$i" "$i"
done > "$wide"

# bench_server FILE: a server whose pane shows FILE, and the environment a
# binding's run-shell would have
bench_server() {
  e2e_stop
  inner -f /dev/null new-session -d -x "$columns" -y "$lines" "cat '$1'; exec cat > /dev/null"
  inner set -g @fingers-benchmark-mode 1
  inner set -g @fingers-use-system-clipboard 0
  inner run-shell "$binary load-config"
  pane="$(inner display-message -p '#{pane_id}')"
  TMUX="$E2E_INNER,$(inner display-message -p '#{pid}'),0"
  export TMUX
  state="$XDG_STATE_HOME/tmux-fingers/tmux-$(inner display-message -p '#{pid}')"
  sleep 0.5
  # benchmark mode stops with the panes swapped: keep only the real one
  cat > "$E2E_TMP/prepare" <<PREPARE
#!/bin/sh
tmux -S "$E2E_INNER" list-panes -a -F '#{pane_id}' | grep -vx '$pane' | xargs -r -n1 tmux -S "$E2E_INNER" kill-pane -t
[ -z "\$1" ] || find "$state" -maxdepth 1 -type f -name '*-[0-9]*' -delete
exit 0
PREPARE
  chmod +x "$E2E_TMP/prepare"
}

# bench CASE PREPARE COMMAND
bench() {
  hyperfine --shell=none --style none --warmup 5 --runs "$runs" --prepare "$2" \
    --export-json "$E2E_TMP/$1.json" "$3" > /dev/null 2> "$E2E_TMP/hyperfine.err" || {
    echo "bench: $1 failed" >&2
    cat "$E2E_TMP/hyperfine.err" >&2
    exit 1
  }
  jq --arg case "$1" '{($case): (.results[0] | ({median, mean, stddev, min} | map_values(. * 100000 | round / 100)) + {runs: (.times | length)})}' \
    "$E2E_TMP/$1.json" >> "$E2E_TMP/results.json"
}

start="$binary start"
bench_server "$sparse"
bench start-sparse "$E2E_TMP/prepare" "$start $pane"
# a second each
runs=$((runs / 4 + 1)) bench load-config true "$binary load-config"
bench_server "$dense"
bench start-dense "$E2E_TMP/prepare" "$start $pane"
# without the cached hints
bench start-dense-cold "$E2E_TMP/prepare cold" "$start $pane"
bench_server "$wide"
bench start-wide "$E2E_TMP/prepare" "$start $pane"
unset TMUX

jq -s add "$E2E_TMP/results.json"
