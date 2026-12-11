require "./base"
require "cling"
require "../input_socket"
require "../../tmux"

module Fingers::Commands
  class SendInput < Cling::Command
    def setup : Nil
      @name = "send-input"
      @hidden = true
      add_argument "input", required: true
    end

    def run(arguments, options) : Nil
      socket = InputSocket.new

      socket.send_message(arguments.get("input"))
    rescue e : IO::Error | Socket::Error
      Log.error { "Could not reach tmux-fingers: #{e.message}" }
      leave_fingers_mode
    end

    # Nobody is listening (the start command was killed), so every key would be
    # swallowed: give the keyboard back.
    private def leave_fingers_mode
      tmux = Tmux.new("3.3a")
      stuck = tmux.show_options("show -qv key-table").first == "fingers"
      tmux.restore_key_table(nil)

      tmux.display_message("[tmux-fingers] not running any more: reload your tmux.conf to get the prefix key back", 5000) if stuck
    end
  end
end
