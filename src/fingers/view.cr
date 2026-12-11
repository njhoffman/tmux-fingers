require "../tmux"
require "./hinter"
require "./state"
require "./help"
require "./pattern_set"
require "./pattern_menu"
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
    @patterns : PatternSet
    @session_id : String
    @hyperlinks : Hash(Int32, Array(Hyperlinks::Link))

    def initialize(
      @hinter,
      @output,
      @original_pane,
      @state,
      @tmux,
      @mode,
      @actions = {} of String => String,
      @patterns = PatternSet.new({} of String => String),
      @session_id = "",
      @hyperlinks = {} of Int32 => Array(Hyperlinks::Link),
    )
    end

    def render
      clear_screen
      hide_cursor

      begin
        run_hinter
        draw_count if state.multi_mode
      rescue e
        Log.fatal { e }
        show_error(e.message || e.class.name)
        request_exit!
      end
    end

    # That several are being picked, in the last row
    private def draw_count
      text = " #{state.multi_matches.size} picked "
      column = original_pane.pane_width - text.size
      return if column < 1

      output.print "\e[#{original_pane.pane_height};#{column}H\e[0;7m#{text}\e[0m"
      output.flush
    end

    private def run_hinter
      hinter.run
    rescue e : Regex::Error
      failing = hinter.drop_failing_patterns
      raise e if failing.empty?

      names = failing.map { |pattern| @patterns.all.key_for?(pattern) || Fingers.config.exclude.key_for?(pattern).try { |name| "exclude-#{name}" } || pattern }
      show_error("left out, too slow or complex for this text: #{names.join(", ")}")
      hinter.run
    end

    private def show_error(message)
      Log.error { message }
      tmux.display_message(Tmux.escape_format("[tmux-fingers] #{message}"), 5000)
    end

    def process_input(input : String)
      command, *args = input.split(":")

      # unlike exit, whatever is shown
      return request_exit! if command == "quit"

      if state.show_help
        state.show_help = false
        render
        return
      end

      return process_pattern_key(command, args) if state.show_patterns

      case command
      when "hint"
        char, modifier = args
        process_hint(char, modifier)
      when "exit"
        request_exit!
      when "toggle-help"
        show_help
      when "patterns"
        state.show_patterns = draw_patterns
      when "backspace"
        take_back_letter
      when "toggle-multi-mode"
        process_multimode
      when "enter"
        finish_multimode("") if state.multi_mode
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
      help = Help.new(mode, @actions, tmux.other_fingers_keys(Process.executable_path || "tmux-fingers"))
      state.show_help = show_box(help.draw(original_pane.pane_width, original_pane.pane_height))
    end

    private def process_pattern_key(command, args)
      note = nil

      case command
      when "hint"
        name = pattern_menu.name_for(args[0], args[1])
        return unless name

        @patterns.toggle(name)
        store_patterns(@patterns.option_value)
        apply_patterns
      when "backspace"
        return if temporary_patterns?

        @patterns.restore_saved
        store_patterns(nil)
        apply_patterns
      when "enter"
        return if temporary_patterns?

        @patterns.save
        store_patterns(nil)
        note = "saved for all sessions"
      when "exit", "patterns"
        state.show_patterns = false
        render
        return
      else
        return
      end

      render
      draw_patterns(note)
    end

    # Without a session to keep them for, they are for this time only
    private def temporary_patterns?
      @session_id.empty?
    end

    private def store_patterns(value : String | Nil)
      return if temporary_patterns?

      target = "-t #{Process.quote(@session_id)} #{PatternSet::OPTION}"
      tmux.exec(value ? "set-option #{target} #{Process.quote(value)}" : "set-option -u #{target}")
    end

    private def apply_patterns
      hinter.change(@patterns.active, @patterns.hyperlinks? ? @hyperlinks : {} of Int32 => Array(Hyperlinks::Link))
      state.input = ""
      return if state.multi_matches.empty?

      # the hints picked so far are handed out anew
      render
      state.selected_hints = state.multi_matches.compact_map { |match| hinter.hint_for(match) }
    end

    private def draw_patterns(note = nil) : Bool
      show_box(pattern_menu.draw(original_pane.pane_width, original_pane.pane_height, note))
    end

    # Whether there is room for it: keys must not go to what nobody sees
    private def show_box(box : String) : Bool
      if box.empty?
        tmux.display_message("[tmux-fingers] the pane is too small to show it", 2000)
        return false
      end

      output.print box
      output.flush
      true
    end

    private getter pattern_menu : PatternMenu do
      PatternMenu.new(@patterns, temporary_patterns?)
    end

    private def process_multimode
      return if mode == "jump"

      prev_state = state.multi_mode
      state.multi_mode = !state.multi_mode
      current_state = state.multi_mode

      if prev_state == true && current_state == false
        finish_multimode(Fingers.config.multi_separator.gsub("\\n", "\n").gsub("\\t", "\t"))
      else
        render
      end
    end

    private def finish_multimode(separator)
      state.result = state.multi_matches.join(separator)
      request_exit!
    end

    private getter :output, :hinter, :original_pane, :state, :tmux, :mode

    private def handle_match(match)
      if state.multi_mode
        pick(match)
        state.input = ""
        render
      else
        state.result = match
        request_exit!
      end
    end

    # Picking a match again takes it back
    private def pick(match)
      if index = state.multi_matches.index(match)
        state.multi_matches.delete_at(index)
        state.selected_hints.delete(state.input)
      else
        state.multi_matches << match
        state.selected_hints << state.input
      end
    end

    private def request_exit!
      state.exiting = true
    end
  end
end
