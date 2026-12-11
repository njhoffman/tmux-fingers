#!/usr/bin/env bash

CURRENT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
action=$1

# set up exit trap
function finish {
  exit_code=$?

  # only intercept exit code when there is an action defined (build from
  # source), otherwise we'll enter an infinte loop of sourcing
  # tmux.conf
  if [[ -z "$action" ]]; then
    exit $exit_code
  fi

  if [[ $exit_code -eq 0 ]]; then
    echo "Loading tmux-fingers"
    "$CURRENT_DIR/tmux-fingers.tmux"
    exit 0
  else
    echo "Something went wrong. Please any key to close this window"
    read -n 1
    exit 1
  fi
}

trap finish EXIT

function install_from_source() {
  echo "Installing from source..."

  # check if crystal is installed
  if ! command -v crystal >/dev/null 2>&1; then
    echo "crystal is not installed. Please install it first."
    echo ""
    echo "  https://crystal-lang.org/install/"
    echo ""
    exit 1
  fi

  # check if shards is installed
  if ! command -v shards >/dev/null 2>&1; then
    echo "shards is not installed. Please install it first."
    echo ""
    echo "  https://crystal-lang.org/reference/latest/man/shards/index.html"
    echo ""
    exit 1
  fi

  pushd "$CURRENT_DIR" > /dev/null
    WIZARD_INSTALLATION_METHOD=build-from-source shards build --production --release
  popd > /dev/null

  echo "Build complete!"
  exit 0
}

if [[ "$1" == "install-from-source" ]]; then
  install_from_source
fi

function get_message() {
  if [[ "$FINGERS_UPDATE" == "1" ]]; then
    echo "It looks like tmux-fingers has been updated. We need to rebuild the binary."
  else
   echo "It looks like it is the first time you are running the plugin. We first need to get tmux-fingers binary for things to work."
  fi
}

menu_args=(
  -T "tmux-fingers"
  ""
  "- " "" ""
  "-  #[nodim,bold]Welcome to tmux-fingers! ✌️ " "" ""
  "- " "" ""
  "-  $(get_message) " "" ""
  "- " "" ""
  ""
)

# The binaries upstream publishes lack what this fork adds, so there is only one way
menu_args+=(
  "Build from source (crystal required)" s "new-window \"'$CURRENT_DIR/install-wizard.sh' install-from-source\""
  ""
  "Exit" q ""
)

tmux display-menu "${menu_args[@]}"
