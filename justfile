# List the recipes
default:
    @just --list

# Build bin/tmux-fingers
build:
    shards build

# Unit specs, then the end-to-end checks in private tmux servers
test: spec e2e bench-test

# Unit specs
spec *ARGS:
    crystal spec {{ ARGS }}

# End-to-end checks of the built binary
e2e: build
    spec/e2e/run.sh

# Check the formatting of the Crystal sources and the shell scripts
lint:
    -crystal tool format --check src spec dev
    shellcheck -x -P SCRIPTDIR spec/e2e/*.sh dev/bench/*.sh

# Time the working tree (or REFs) against the last recorded run; --save records it
bench *ARGS:
    dev/bench/bench run {{ ARGS }}

# Every recorded benchmark of this machine
bench-history *CASE:
    dev/bench/bench history {{ CASE }}

# Tests of the benchmark's comparisons
bench-test:
    python3 -B dev/bench/bench_test.py
