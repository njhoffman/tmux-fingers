# List the recipes
default:
    @just --list

# Build bin/tmux-fingers
build:
    shards build

# Unit specs, then the end-to-end checks in private tmux servers (through prove, so
# that test-progress can read each)
test: build
    crystal spec
    prove -v --exec bash spec/e2e/run.sh
    PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -v -s dev/bench -p "*_test.py"

# Unit specs
spec *ARGS:
    crystal spec {{ ARGS }}

# End-to-end checks of the built binary
e2e: build
    spec/e2e/run.sh

# Check the formatting of the Crystal sources and the shell scripts
lint:
    -crystal tool format --check src spec dev
    shellcheck -x -P SCRIPTDIR spec/e2e/*.sh

# Time the working tree (or REFs) next to the last recorded commit; --save records it
bench *ARGS:
    dev/bench/bench run {{ ARGS }}

# Every recorded benchmark of this machine
bench-history *CASE:
    dev/bench/bench history {{ CASE }}

# Tests of the benchmark's comparisons
bench-test:
    PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -v -s dev/bench -p "*_test.py"
