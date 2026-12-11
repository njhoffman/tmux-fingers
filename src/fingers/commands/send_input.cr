require "./base"
require "cling"
require "../input_socket"
require "../saved_state"
require "../../tmux"

module Fingers::Commands
  class SendInput < Cling::Command
    def setup : Nil
      @name = "send-input"
      @hidden = true
      add_argument "input", required: true
      add_argument "number", description: "which key this is, counted from the start", required: false
    end

    def run(arguments, options) : Nil
      socket = InputSocket.new

      number = arguments.get?("number").try(&.as_s)
      socket.send_message([arguments.get("input").as_s, number].compact.join('\t'))
    rescue e : IO::Error | Socket::Error
      Log.error { "Could not reach tmux-fingers: #{e.message}" }
      leave_fingers_mode
    end

    # Nobody is listening (the start command was killed), so every key would be
    # swallowed: give the keyboard back.
    private def leave_fingers_mode
      tmux = Tmux.new(Fingers.config.tmux_version.presence || "3.3a")
      return if SavedState.recover(tmux)

      tmux.restore_key_table(nil) if tmux.exec("show -qv key-table").chomp == "fingers"
    end
  end
end
