require "../tmux"
require "./hinter"
require "./state"
require "./help"
require "./action_runner"

module Fingers
  class View
    CLEAR_SEQ = "\e[H\e[J"
    HIDE_CURSOR_SEQ = "\e[?25l"

    @hinter : Hinter
    @state : State
    @output : Printer
    @original_pane : Tmux::Pane
    @tmux : Tmux
    @mode : String
    @actions : Hash(String, String)

    def initialize(
      @hinter,
      @output,
      @original_pane,
      @state,
      @tmux,
      @mode,
      @actions = {} of String => String,
    )
    end

    def render
      clear_screen
      hide_cursor

      begin
        hinter.run
      rescue e
        Log.fatal { e }
        request_exit!
      end
    end

    def process_input(input : String)
      command, *args = input.split(":")

      if state.show_help
        state.show_help = false
        render
        return
      end

      case command
      when "hint"
        char, modifier = args
        process_hint(char, modifier)
      when "exit"
        request_exit!
      when "toggle-help"
        show_help
      when "backspace"
        take_back_letter
      when "toggle-multi-mode"
        process_multimode
      when "fzf"
        # soon
      end
    end

    private def hide_cursor
      output.print HIDE_CURSOR_SEQ
    end

    private def clear_screen
      output.print CLEAR_SEQ
    end

    private def process_hint(char, modifier)
      # a letter that leads nowhere would hide every hint
      return unless hinter.hint_starting_with?(state.input + char)

      state.input += char
      state.modifier = modifier

      match = hinter.lookup(state.input)

      if match.nil?
        render
      else
        handle_match(match.not_nil!.text)
      end
    end

    private def take_back_letter
      return if state.input.empty?

      state.input = state.input.rchop
      render
    end

    private def show_help
      state.show_help = true
      help = Help.new(mode, @actions, tmux.other_fingers_keys(Process.executable_path || "tmux-fingers"))
      output.print help.draw(original_pane.pane_width, original_pane.pane_height)
      output.flush
    end

    private def process_multimode
      return if mode == "jump"

      prev_state = state.multi_mode
      state.multi_mode = !state.multi_mode
      current_state = state.multi_mode

      if prev_state == true && current_state == false
        state.result = state.multi_matches.join(' ')
        request_exit!
      end
    end

    private getter :output, :hinter, :original_pane, :state, :tmux, :mode

    private def handle_match(match)
      if state.multi_mode
        state.multi_matches << match
        state.selected_hints << state.input
        state.input = ""
        render
      else
        state.result = match
        request_exit!
      end
    end

    private def request_exit!
      state.exiting = true
    end
  end
end
