require "./config"
require "./copy_mode"

module Fingers
  class ActionRunner
    @final_shell_command : String | Nil

    def initialize(
      @modifier : String,
      @match : String,
      @hint : String,
      @original_pane : Tmux::Pane,
      @offset : Tuple(Int32, Int32) | Nil,
      @mode : String,
      @main_action : String | Nil,
      @ctrl_action : String | Nil,
      @alt_action : String | Nil,
      @shift_action : String | Nil,
      @line : String | Nil = nil,
      @place : Array(String) = [] of String,
      @size : Int32 = 0,
      @pattern : String | Nil = nil,
    )
    end

    # What the last action printed
    OUTPUT_PATH = ::Fingers::Dirs::ROOT / "action-output"

    # The process it started, if any
    def run : Process | Nil
      tmux.set_buffer(copied_text, Fingers.config.use_system_clipboard) if copies?

      return if final_shell_command.nil? || final_shell_command.not_nil!.empty?

      cmd_path, *args = Process.parse_arguments(final_shell_command.not_nil!)
      cmd_path = Path[cmd_path].expand(home: true).to_s if cmd_path.starts_with?("~/")
      args << expanded_match.to_s if mode != "jump" && action == ":open:"

      # a file, as an action can outlive the process that would read a pipe
      log = File.open(OUTPUT_PATH, "w")
      # it may print what is nobody else's business
      log.chmod(0o600)

      cmd = Process.new(
        cmd_path,
        args,
        input: :pipe,
        output: log,
        error: log,
        chdir: working_directory,
        env: action_env
      )

      log.close

      begin
        cmd.input.print(action == ":copy-line:" ? copied_text : expanded_match)
        cmd.input.close
      rescue IO::Error
        # not every action reads it
      end

      cmd
    end

    private getter :match, :modifier, :hint, :original_pane, :offset, :mode, :main_action, :ctrl_action, :alt_action, :shift_action

    # Its last words, when it failed
    def self.failure(status : Process::Status) : String | Nil
      return if status.success?

      code = status.exit_code? || status.exit_signal?
      [code.to_s, File.read(OUTPUT_PATH).scrub.lines.reject(&.blank?).last?].compact.join(": ")
    end

    def final_shell_command
      return jump if mode == "jump"
      return @final_shell_command if @final_shell_command

      @final_shell_command = action_command
    end

    private def action_command
      case action
      when ":copy:", ":copy-line:"
        copy
      when ":open:"
        open
      when ":paste:"
        paste
      when ":jump:"
        jump
      when ":select:"
        select_match
      when nil
        # do nothing
      else
        shell_action
      end
    end

    private def copied_text : String
      line = @line
      return match if line.nil? || mode == "jump" || action != ":copy-line:"

      line.strip
    end

    def copy
      return unless system_copy_command

      system_copy_command
    end

    def open
      return unless system_open_command

      system_open_command
    end

    def jump
      return nil if offset.nil?

      pane_id = original_pane.pane_id
      line, column = offset.not_nil!

      `tmux copy-mode -t #{pane_id}`
      CopyMode.move(pane_id, line, column)

      nil
    end

    def select_match
      return nil if offset.nil?

      pane_id = original_pane.pane_id
      line, column = offset.not_nil!

      `tmux copy-mode -t #{pane_id}`
      `tmux send-keys -t #{pane_id} -X clear-selection`
      CopyMode.select_text(pane_id, line, column, @size)

      nil
    end

    # Whether the match is now in the clipboard
    def copies? : Bool
      mode != "jump" && action != ":select:"
    end

    def paste
      if original_pane.pane_in_mode
        "tmux send-keys -t #{original_pane.pane_id} -X cancel \; paste-buffer -t #{original_pane.pane_id}"
      else
        "tmux paste-buffer -t #{original_pane.pane_id}"
      end
    end

    def shell_action
      action
    end

    def action_env
      env = {"MODIFIER" => modifier, "HINT" => hint, "PANE_ID" => original_pane.pane_id}
      {"MATCH_LINE", "MATCH_COLUMN"}.zip?(@place) { |name, value| env[name] = value if value }
      if pattern = @pattern
        env["MATCH_PATTERN"] = pattern
      end
      env
    end

    private property action : String | Nil do
      case modifier
      when "main"
        main_action || Fingers.config.main_action
      when "shift"
        shift_action || Fingers.config.shift_action
      when "alt"
        alt_action || Fingers.config.alt_action
      when "ctrl"
        ctrl_action || Fingers.config.ctrl_action
      end
    end

    def system_copy_command
      return nil unless Fingers.config.use_system_clipboard

      @system_copy_command ||= if program_exists?("pbcopy")
                                 if program_exists?("reattach-to-user-namespace")
                                   "reattach-to-user-namespace"
                                 else
                                   "pbcopy"
                                 end
                               elsif program_exists?("clip.exe")
                                 "clip.exe"
                               elsif program_exists?("wl-copy") && wayland?
                                 "wl-copy"
                               elsif program_exists?("xclip") && x11?
                                 "xclip -selection clipboard"
                               elsif program_exists?("xsel") && x11?
                                 "xsel -i --clipboard"
                               elsif program_exists?("putclip")
                                 "putclip"
                               end
    end

    def system_open_command
      @system_open_command ||= if program_exists?("cygstart")
                                 "cygstart"
                               elsif program_exists?("xdg-open")
                                 "xdg-open"
                               elsif program_exists?("open")
                                 "open"
                               end
    end

    # Over ssh there is neither, and tmux's own way of copying is left
    private def x11?
      ENV["DISPLAY"]?.presence
    end

    # wl-copy may be installed but cannot work in an X session. It finds the
    # first display by itself.
    private def wayland?
      return true if ENV["WAYLAND_DISPLAY"]?.presence
      return false if x11?

      directory = ENV["XDG_RUNTIME_DIR"]?.presence
      directory && File.exists?(Path[directory] / "wayland-0")
    end

    # The pane's directory may have been deleted, or belong to a container
    private def working_directory : String | Nil
      path = original_pane.pane_current_path.presence
      path if path && Dir.exists?(path)
    rescue File::Error
      nil
    end

    def program_exists?(program)
      Process.find_executable(program)
    end

    def tmux
      Tmux.new(Fingers.config.tmux_version)
    end

    # This takes care of some path expansion weirdness when opening paths that start with ~ in MacOS
    def expanded_match
      return match unless should_expand_match?

      Path[match].expand(base: original_pane.pane_current_path, home: Path.home)
    end

    private def should_expand_match?
      action == ":open:" && match.starts_with?("~")
    end

  end
end
