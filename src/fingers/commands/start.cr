require "cling"
require "./base"
require "../file_names"
require "../hinter"
require "../hyperlinks"
require "../match_list"
require "../view"
require "../state"
require "../saved_state"
require "../screen_position"
require "../pattern_set"
require "../input_socket"
require "../../tmux"

lib LibTerminal
  {% if flag?(:darwin) || flag?(:bsd) %}
    TIOCGWINSZ = 0x40087468_u64
  {% else %}
    TIOCGWINSZ = 0x5413_u64
  {% end %}

  struct Winsize
    ws_row, ws_col, ws_xpixel, ws_ypixel : UInt16
  end

  fun ioctl(fd : Int32, request : UInt64, ...) : Int32
end

module Fingers::Commands
  class PanePrinter < Fingers::Printer
    @pane_tty : String
    @file : File

    def initialize(pane_tty)
      @pane_tty = pane_tty
      @file = File.open(@pane_tty, "w")
    end

    def print(msg)
      @file.print(msg)
    end

    def flush
      @file.flush
    end

    # Columns and rows of the pane
    def size : Tuple(Int32, Int32) | Nil
      winsize = LibTerminal::Winsize.new
      return if LibTerminal.ioctl(@file.fd, LibTerminal::TIOCGWINSZ, pointerof(winsize)) != 0

      {winsize.ws_col.to_i, winsize.ws_row.to_i}
    end
  end

  class Start < Cling::Command
    # How long an action is watched, to tell when it fails
    ACTION_TIMEOUT = 10.seconds

    @action : Process | Nil
    @saved : SavedState | Nil
    @fingers_window : Tmux::Window | Nil
    @last_pane_id : String | Nil
    @mode : String = "default"
    @pane_id : String = ""
    @active_pane : Tmux::Pane | Nil
    @patterns : PatternSet = PatternSet.new({} of String => String)
    @session_id : String = ""
    @main_action : String | Nil
    @ctrl_action : String | Nil
    @shift_action : String | Nil
    @alt_action : String | Nil

    def setup : Nil
      @name = "start"
      add_argument "pane_id",
                 description: "pane id (also accepts tmux target-pane tokens specified in tmux man pages)",
                 required: true
      add_option "mode",
                 description: "can be \"jump\" or \"default\"",
                 type: :single,
                 default: "default"

      add_option "patterns",
                 description: "comma separated list of pattern names",
                 type: :single

      add_option "query",
                 description: "text to hint instead of the patterns, in upper or lower case",
                 type: :single

      add_option "query-option",
                 description: "tmux option that holds the --query",
                 type: :single

      add_option "main-action",
                 description: "command to which the output will be piped",
                 type: :single

      add_option "ctrl-action",
                 description: "command to which the output will be piped when holding CTRL key",
                 type: :single

      add_option "alt-action",
                 description: "command to which the output will be piped when holding ALT key",
                 type: :single

      add_option "shift-action",
                 description: "command to which the output will be pipedwhen holding SHIFT key",
                 type: :single

      add_option 'h', "help", description: "prints help"
    end

    def pre_run(arguments, options) : Bool
      if options.has?("help")
        puts help_template
        false
      else
        true
      end
    end

    def run(arguments, options) : Nil
      start(arguments, options)
    rescue e
      # nobody reads the log when nothing happens
      Log.fatal(exception: e) { "Could not start" }
      tmux.display_message(Tmux.escape_format("[tmux-fingers] #{e.message || e.class.name}"), 5000)
    end

    private def start(arguments, options)
      replace_running

      @mode = options.get("mode").as_s
      parse_pane_target_format!(arguments.get("pane_id").as_s)

      @main_action = options.get?("main-action").try(&.as_s)
      @ctrl_action = options.get?("ctrl-action").try(&.as_s)
      @alt_action = options.get?("alt-action").try(&.as_s)
      @shift_action = options.get?("shift-action").try(&.as_s)

      track_tmux_state

      if options.has?("patterns")
        # asked for by name: whatever the session has turned off
        @patterns = PatternSet.new(patterns_from_options(options.get("patterns").as_s), PatternSet::MARK)
        @session_id = ""
      end

      if query = query_from_options(options)
        return if query.empty?

        @patterns = PatternSet.new({"query" => "(?i:#{Regex.escape(query)})"}, PatternSet::MARK)
        @session_id = ""
      end

      # Listening before the keys are bound, so that a hint typed right away
      # waits in the backlog instead of failing to connect.
      input_socket.listen
      exit_on_signals

      # From here on the user's pane may be swapped out and their prefix off:
      # whatever happens, put them back.
      begin
        show_hints

        if Fingers.config.benchmark_mode
          saved.delete
          exit(0)
        end

        handle_input
        process_result
      ensure
        teardown
      end

      watch_action
    end

    private def watch_action
      return unless action = @action

      done = Channel(Process::Status).new(1)
      spawn { done.send(action.wait) }

      select
      when status = done.receive
        if failure = ActionRunner.failure(status)
          tmux.display_message(Tmux.escape_format("[tmux-fingers] the action failed: #{failure}"), 5000)
        end
      when timeout(ACTION_TIMEOUT)
        # it goes on without us
      end
    end

    # Leaves when the pane changes size, as the hints are then in the wrong
    # places, and when nobody is left to type one
    private def exit_when_gone
      had_clients = false

      spawn do
        own_tmux = Tmux.new(Fingers.config.tmux_version.presence || "3.3a")

        (1..).each do |tick|
          sleep 200.milliseconds
          break if state.exiting

          size = pane_printer.size
          # none when the pane is gone, with all of tmux maybe
          gone = size != {target_pane.pane_width, target_pane.pane_height}

          if tick % 5 == 1
            # somebody looks at the window
            attached, window = own_tmux.exec("display-message -p -t '#{saved.session}:' '\#{session_attached} \#{window_id}'").chomp.partition(" ").values_at(0, 2)
            clients = attached != "0" && window == target_pane.window_id
            gone ||= had_clients && !clients
            had_clients ||= clients
          end

          break quit if gone
        end
      rescue e
        Log.error { "Stopped watching the pane: #{e.message}" }
      end
    end

    # Ends fingers mode from anywhere
    private def quit
      InputSocket.new.send_message("quit")
    rescue e
      # the state directory is gone, as after the tmux server ended: nobody will
      # send us anything any more
      Log.error { "Could not reach ourselves to leave: #{e.message}" }
      teardown
      exit 1
    end

    # A signal ends fingers mode the way the exit keys do.
    private def exit_on_signals
      [Signal::INT, Signal::TERM, Signal::HUP].each do |signal|
        signal.trap do
          quit
        end
      end
    end

    private def patterns_from_options(pattern_names_option : String)
      pattern_names = pattern_names_option.split(",")

      result = {} of String => String

      pattern_names.each do |pattern_name|
        available = PatternSet.available(Fingers.config)
        # by the name it had before 2.18.0 too, with _ for -
        pattern = available[pattern_name]? || available.find { |name, _| name.tr("-", "_") == pattern_name.tr("-", "_") }.try(&.last)
        if pattern
          result[pattern_name] = pattern
        else
          tmux.display_message("[tmux-fingers] error: Unknown pattern #{pattern_name}", 5000)
          exit 0
        end
      end

      result
    end

    # A tmux option can hold text that a command line would have to quote
    private def query_from_options(options) : String | Nil
      return options.get("query").as_s if options.has?("query")
      return unless options.has?("query-option")

      tmux.exec(Process.quote(["show", "-gqv", options.get("query-option").as_s])).chomp
    end

    private def track_tmux_state
      # One tmux call, as each adds milliseconds to the start. Each option comes
      # after a line that names it, and is only there when the session has its
      # own. The pane comes last, as tmux stops there when there is no last pane.
      options = ["prefix", "prefix2", "key-table"]
      commands = [["display-message", "-t", @pane_id, "-p", "\#{start_time} \#{session_id} \#{#{PatternSet::OPTION}}"]]
      options.each do |option|
        commands << ["display-message", "-t", @pane_id, "-p", option]
        commands << ["show-options", "-qv", "-t", @pane_id, option]
      end
      commands << ["display-message", "-t", @pane_id, "-p", "automatic-rename \#{window_id}"]
      commands << ["show-options", "-wqv", "-t", @pane_id, "automatic-rename"]
      commands << ["display-message", "-t", @pane_id, "-p", "pane"]
      commands << ["display-message", "-t", "{last}", "-p", "\#{pane_id}"]

      first, *rest = tmux.exec_all(commands).lines
      found = {} of String => String
      name = ""
      rest.each do |line|
        next name = line if options.includes?(line) || line == "pane" || line.starts_with?("automatic-rename ")
        found[name] = line unless line.empty?
      end

      @last_pane_id = found["pane"]?
      # "fingers" is what a killed run left behind
      found.delete("key-table") if found["key-table"]? == "fingers"

      start_time, session_id, off_patterns = "#{first}  ".split(" ", 3)
      @session_id = session_id
      @patterns = PatternSet.new(PatternSet.available(Fingers.config), off_patterns.strip)

      @saved = SavedState.new(start_time, session_id, found["prefix"]?, found["prefix2"]?, found["key-table"]?)

      # a window that was named by hand has it off
      rename = rest.find(&.starts_with?("automatic-rename ")) || ""
      unless rename.empty? || found[rename]? == "off"
        saved.renamed_window = rename.split(" ")[1]
        saved.automatic_rename = found[rename]?
      end
    end

    # Fingers mode takes over the keys of everybody on the server, so there can
    # only be one: the newest. A killed one is cleaned up after.
    private def replace_running
      return unless running = SavedState.load

      if running.running?
        begin
          input_socket.send_message("quit")
          100.times do
            break unless running.running?
            sleep 10.milliseconds
          end
        rescue IO::Error | Socket::Error
          # it is on its way out, or not a tmux-fingers any more
        end
      end

      SavedState.recover(tmux)
    end

    private def restore_last_pane
      tmux.select_pane(@last_pane_id) if @last_pane_id
      select_active_pane
    end

    private def parse_pane_target_format!(pane_target_format)
      if pane_target_format.match(/^%[0-9]+$/)
        @pane_id = pane_target_format
        @active_pane = target_pane
      else
        @pane_id = tmux.exec("display-message -t #{pane_target_format} -p '\#{pane_id}'").chomp
        @active_pane = tmux.list_panes("\#{pane_active}", target_pane.window_id).first
      end
    end

    private def show_hints
      return show_floating_hints if Fingers.config.floating_pane

      # It is very important to resize the window at this point to match the
      # dimensions of the target pane. Otherwise weird linejumping will occur
      # when we have wrapped lines.
      tmux.resize_window(
        fingers_window.window_id,
        target_pane.pane_width,
        target_pane.pane_height,
      ) if needs_resize?

      # Swapping panes with -Z flag causes some issues with rendering panes
      # with tabs or double width characters
      if target_pane.window_zoomed_flag
        swap_in_fingers_pane
        view.render
      else
        view.render
        swap_in_fingers_pane
      end
    end

    # The target pane stays where it is, so there is only the new one to remove
    private def show_floating_hints
      saved.fingers_pane = fingers_window.pane_id
      saved.save
      view.render
      tmux.place_floating_pane(fingers_window.pane_id, target_pane, before: saved.keep_name)
    end

    private def swap_in_fingers_pane
      saved.fingers_pane = fingers_window.pane_id
      saved.target_pane = target_pane.pane_id
      saved.save
      tmux.swap_panes(fingers_window.pane_id, target_pane.pane_id, before: saved.keep_name)
    end

    private def handle_input
      # rendering failed, there is nothing to pick from
      return if state.exiting

      tmux.grab_keys "fingers", saved.session

      exit_when_gone

      input_socket.on_input do |input|
        view.process_input(input)
        break if state.exiting
      end
    end

    private def process_result
      # Nothing was picked: running the action would hand it an empty match
      return if state.result.empty?

      # one, or those picked in multi mode
      picks = state.selected_hints.empty? ? [state.input] : state.selected_hints
      targets = picks.compact_map { |hint| hinter.lookup(hint) }
      match = targets.last?
      only = targets.size == 1 ? match : nil

      runner = ActionRunner.new(
        hint: only ? only.hint : "",
        modifier: state.modifier,
        match: state.result,
        original_pane: active_pane,
        offset: match ? screen_offset(match.offset) : nil,
        place: only ? only.place : [] of String,
        pattern: only ? pattern_of(only) : nil,
        size: match ? match.size : 0,
        line: targets.empty? ? nil : targets.map { |target| pane_contents[target.offset[0]].strip }.uniq.join('\n'),
        mode: mode,
        main_action: @main_action,
        ctrl_action: @ctrl_action,
        alt_action: @alt_action,
        shift_action: @shift_action,
      )
      @action = runner.run

      tmux.display_message("Copied: #{Tmux.escape_format(state.result)}", 1000) if should_notify? && runner.copies?
    rescue e
      Log.error { "Error processing result: #{e.message}" }

      tmux.display_message("#[bg=red,fg=white,bold][tmux-fingers]#[bg=red,fg=black,nobold] #{Tmux.escape_format(e.message || "")}".ljust(target_pane.pane_width * 2, ' '), 3000)
    end

    # The name of the pattern that found it
    private def pattern_of(target) : String | Nil
      return if mode == "jump"

      links = @patterns.hyperlinks? ? capture[1] : {} of Int32 => Array(Hyperlinks::Link)
      patterns = @patterns.active_by_name.reject { |_, pattern| pattern.empty? }
      line, column = target.offset
      MatchList.new(pane_contents, patterns, target_pane.pane_width, links).pattern_at(line, column)
    rescue e : Regex::Error
      nil
    end

    # Jumping needs the place on the screen, where long lines are wrapped
    private def screen_offset(offset)
      return offset if mode == "jump"

      ScreenPosition.locate(pane_contents, offset[0], offset[1], target_pane.pane_width)
    end

    private def select_active_pane
      tmux.select_pane(active_pane.pane_id)
    end

    private def needs_resize?
      pane_width = target_pane.pane_width.to_i
      pane_contents.any? do |line|
        line.bytesize > line.size || line.size > pane_width
      end
    end

    private def teardown
      # rendering can fail before the panes are swapped
      saved.fingers_pane ||= @fingers_window.try(&.pane_id)

      saved.restore_panes(tmux)
      restore_last_pane
      saved.restore_keys(tmux)
      saved.delete

      restore_scroll_position
    end

    # Swapping a zoomed pane can scroll its copy mode
    private def restore_scroll_position
      return unless target_pane.window_zoomed_flag && mode != "jump"
      return unless position = target_pane.scroll_position

      pane = tmux.find_pane_by_id(target_pane.pane_id)
      return if pane.nil? || !pane.pane_in_mode || pane.scroll_position == position

      tmux.exec("send-keys -t #{pane.pane_id} -X goto-line #{position}")
    end

    private def saved : SavedState
      @saved.not_nil!
    end

    private getter target_pane : Tmux::Pane do
      tmux.find_pane_by_id(@pane_id).not_nil!
    end

    private getter active_pane : Tmux::Pane do
      @active_pane.not_nil!
    end

    private getter mode : String do
      @mode.not_nil!
    end

    private def fingers_window : Tmux::Window
      @fingers_window ||= if Fingers.config.floating_pane
                            tmux.create_floating_pane("[fingers]", "cat", target_pane)
                          else
                            tmux.create_window("[fingers]", "cat", saved.session)
                          end
    end

    private getter input_socket : InputSocket do
      InputSocket.new
    end

    private getter pane_printer : PanePrinter do
      PanePrinter.new(fingers_window.pane_tty)
    end

    private getter state : Fingers::State do
      ::Fingers::State.new
    end

    private getter hinter : Hinter do
      @patterns.fill("file") { FileNames.pattern(target_pane.pane_current_path, pane_contents.join('\n')) }

      Fingers::Hinter.new(
        input: pane_contents,
        patterns: @patterns.active,
        hyperlinks: @patterns.hyperlinks? ? capture[1] : {} of Int32 => Array(Hyperlinks::Link),
        width: target_pane.pane_width.to_i,
        state: state,
        output: pane_printer,
        reuse_hints: mode != "jump",
        colors: Fingers.config.keep_colors ? PaneColors.parse(raw_capture) : nil,
        styles: pattern_styles,
      )
    end

    private getter capture : Tuple(Array(String), Hash(Int32, Array(Hyperlinks::Link))) do
      Hyperlinks.parse(raw_capture)
    end

    private getter raw_capture : String do
      tmux.capture_pane(target_pane, join: mode != "jump", escapes: Fingers.config.hyperlinks || Fingers.config.keep_colors)
    end

    private def pattern_styles : Array(Tuple(Regex, String))
      styles = Fingers.config.pattern_style
      @patterns.all.compact_map do |name, pattern|
        style = styles[Options::PatternStyle.key(name)]?
        {Regex.new(pattern), style} if style && !pattern.empty?
      end
    end

    private def pane_contents : Array(String)
      capture[0]
    end

    private getter view : View do
      ::Fingers::View.new(
        hinter: hinter,
        state: state,
        output: pane_printer,
        original_pane: target_pane,
        tmux: tmux,
        mode: mode,
        patterns: @patterns,
        hyperlinks: capture[1],
        session_id: @session_id,
        actions: {
          "main"  => @main_action || Fingers.config.main_action,
          "shift" => @shift_action || Fingers.config.shift_action,
          "ctrl"  => @ctrl_action || Fingers.config.ctrl_action,
          "alt"   => @alt_action || Fingers.config.alt_action,
        },
      )
    end

    private getter tmux : Tmux do
      Tmux.new(Fingers.config.tmux_version.presence || "3.3a")
    end

    private def should_notify?
      !state.result.empty? && Fingers.config.show_copied_notification
    end
  end
end
