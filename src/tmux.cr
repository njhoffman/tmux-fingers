require "json"
require "semantic_version"
require "./fingers/key_order"
require "./tmux_style_printer"

def to_tmux_string(value)
  # TODO tmux syntax to escape quotes
  "\"\#{#{value}}\""
end

def to_tmux_number(value)
  "\#{#{value}}"
end

def to_tmux_nullable_number(value)
  "\#{?#{value},\#{#{value}},null}"
end

def to_tmux_bool(value)
  "\#{?#{value},true,false}"
end

def build_tmux_format(hash)
  fields = hash.map do |field, type|
    if type == String
      "\"#{field}\": #{to_tmux_string(field)}"
    elsif type == Int32
      "\"#{field}\": #{to_tmux_number(field)}"
    elsif type == Int32 | Nil
      "\"#{field}\": #{to_tmux_nullable_number(field)}"
    elsif type == Bool
      "\"#{field}\": #{to_tmux_bool(field)}"
    end
  end

  "{#{fields.join(",")}}"
end

class Tmux
  class Shell
    def initialize
      @sh = Process.new("/bin/sh", input: :pipe, output: :pipe, error: :close)
    end

    def exec(cmd)
      # not something that can be a line of a captured pane
      done = "cmd-end-#{Random::Secure.hex(8)}"

      @sh.input.print("#{cmd}; echo #{done}\n")
      @sh.input.flush

      output = String::Builder.new
      while line = @sh.output.gets
        return output.to_s if line == done

        output << line << "\n"
      end

      raise IO::EOFError.new("the shell that runs tmux commands is gone")
    end
  end

  struct Pane
    include JSON::Serializable

    property pane_id : String
    property window_id : String
    property pane_width : Int32
    property pane_height : Int32
    property pane_left : Int32
    property pane_top : Int32
    property window_width : Int32
    property pane_current_path : String = ""
    property pane_in_mode : Bool
    property pane_mode : String = ""
    property scroll_position : Int32 | Nil
    property window_zoomed_flag : Bool

    # What PANE_FORMAT prints: the directory, which can hold quotes, comes after
    # the JSON
    def self.parse(line : String) : Pane
      json, brace, path = line.partition('}')
      pane = from_json(json + brace)
      pane.pane_current_path = path
      pane
    end

    # What is on the screen is not the pane's text, nor that of copy mode
    def other_mode? : Bool
      pane_in_mode && !pane_mode.empty? && pane_mode != "copy-mode"
    end
  end

  struct Window
    include JSON::Serializable

    property window_id : String
    property window_width : Int32
    property window_height : Int32
    property pane_id : String
    property pane_tty : String
  end

  # TODO make a macro or something
  PANE_FORMAT = build_tmux_format({
    pane_id:           String,
    window_id:         String,
    pane_width:        Int32,
    pane_height:       Int32,
    pane_left:         Int32,
    pane_top:          Int32,
    window_width:      Int32,
    pane_in_mode:      Bool,
    pane_mode:         String,
    scroll_position: Int32 | Nil,
    window_zoomed_flag: Bool,
  }) + "\#{pane_current_path}"

  WINDOW_FORMAT = build_tmux_format({
    window_id:     String,
    window_width:  Int32,
    window_height: Int32,
    pane_id:       String,
    pane_tty:      String,
  })

  @panes : Array(Pane) | Nil
  @version : SemanticVersion

  def self.style_printer
    @@style_printer ||= TmuxStylePrinter.new
  end

  def self.tmux_version_to_semver(version_string)
    match = version_string.match(/(?<major>[1-9]+[0-9]*)\.(?<minor>[0-9]+)(?<patch_letter>[a-z]+)?/)

    # built from its repository
    return SemanticVersion.new(999, 0, 0) if version_string == "master"

    raise "Invalid tmux version #{version_string}" unless match

    major = match["major"].not_nil!
    minor = match["minor"].not_nil!
    patch_letter = match["patch_letter"]?

    if patch_letter.nil?
      patch = 0
    else
      patch = patch_letter[0].ord - 'a'.ord + 1
    end

    SemanticVersion.parse("#{major}.#{minor}.#{patch}")
  end

  def initialize(version_string)
    @sh = Shell.new
    @version = Tmux.tmux_version_to_semver(version_string)
  end

  def list_panes(filters = "", target = nil) : Array(Pane)
    args = ["list-panes", "-F", PANE_FORMAT]

    if target.nil?
      args << "-a"
    else
      args.concat(["-t", target])
    end

    if !filters.empty?
      args.concat(["-f", filters])
    end

    exec(Process.quote(args)).chomp.split("\n").map do |pane|
      Pane.parse(pane)
    end
  end

  def find_pane_by_id(id) : Pane | Nil
    output = exec("display-message -t '#{id}' -F '#{PANE_FORMAT}' -p").chomp

    return nil if output.empty?

    Pane.parse(output)
  end

  def capture_pane(pane : Pane, join = true, escapes = false)
    flags = "#{join ? "-J" : ""} #{escapes ? "-e" : ""}"

    if pane.other_mode?
      raise "tmux only tells what this mode shows since 3.6" if @version < Tmux.tmux_version_to_semver("3.6")

      return exec("capture-pane -M #{flags} -p -t '#{pane.pane_id}'").chomp
    end

    if pane.pane_in_mode && !pane.scroll_position.nil?
      scroll_position = pane.scroll_position.not_nil!
      start_line = -scroll_position.to_i
      end_line = pane.pane_height.to_i - scroll_position.to_i - 1

      exec("capture-pane #{flags} -p -t '#{pane.pane_id}' -S #{start_line} -E #{end_line}").chomp
    else
      exec("capture-pane #{flags} -p -t '#{pane.pane_id}'").chomp
    end
  end

  def create_window(name, cmd, session)
    output = exec("new-window -t '#{session}:' -c '\#{pane_current_path}' -P -d -n '#{name}' -F '#{WINDOW_FORMAT}' '#{cmd}'").chomp

    Window.from_json(output)
  end

  # A pane above the others, of the size of pane. It is put beside the window, as
  # it is still empty: place_floating_pane shows it.
  def create_floating_pane(name, cmd, pane : Pane) : Window
    output = exec(Process.quote([
      "new-pane", "-d", "-A", "-B", "none", "-T", name, "-t", pane.pane_id,
      "-X", pane.window_width.to_s, "-Y", "0", "-x", pane.pane_width.to_s, "-y", pane.pane_height.to_s,
      "-P", "-F", WINDOW_FORMAT, cmd,
    ])).chomp

    Window.from_json(output)
  end

  def place_floating_pane(id, pane : Pane, before = [] of Array(String))
    exec_all(before + [
      ["move-pane", "-X", pane.pane_left.to_s, "-Y", pane.pane_top.to_s, "-t", id],
      ["select-pane", "-t", id] + zoom_flag,
    ])
  end

  # before: commands to run first
  def swap_panes(src_id, dst_id, before = [] of Array(String))
    args = ["swap-pane", "-d", "-s", src_id, "-t", dst_id]

    if @version >= Tmux.tmux_version_to_semver("3.1")
      args << "-Z"
    end

    exec_all(before + [args])
  end

  def kill_pane(id)
    exec("kill-pane -t #{id}")
  end

  def kill_window(id)
    exec("kill-window -t #{id}")
  end

  # TODO: this command is version dependant D:
  def resize_window(window_id, width, height)
    exec(["resize-window", "-t", window_id, "-x", width.to_s, "-y", height.to_s].join(' '))
  end

  # TODO: this command is version dependant D:
  def resize_pane(pane_id, width, height)
    exec(["resize-pane", "-t", pane_id, "-x", width.to_s, "-y", height.to_s].join(' '))
  end

  def set_window_option(name, value)
    exec(["set-window-option", name, value].join(' '))
  end

  # Several commands in one call, as each call takes milliseconds. tmux stops at
  # the first that fails. otherwise: what to run in that case.
  def exec_all(commands : Array(Array(String)), otherwise : Array(String) | Nil = nil)
    line = commands.map { |command| Process.quote(command) }.join(" \\; ")
    line += " || #{tmux} #{Process.quote(otherwise)}" if otherwise

    exec(line)
  end

  # Takes over the keyboard
  def grab_keys(table, session)
    exec_all([
      ["set-option", "-s", Fingers::KeyOrder::OPTION, "0"],
      ["set-option", "-t", session, "prefix", "None"],
      ["set-option", "-t", session, "prefix2", "None"],
      ["set-option", "-t", session, "key-table", table],
      ["switch-client", "-T", table],
    ])
  end

  def zoom_flag : Array(String)
    @version >= Tmux.tmux_version_to_semver("3.1") ? ["-Z"] : [] of String
  end

  def set_key_table(table)
    exec(["set-window-option", "key-table", table].join(' '))
    exec(["switch-client", "-T", table].join(' '))
  end

  # Undoes set_key_table. Without a table of its own the session goes back to
  # following the global option.
  def restore_key_table(table : String | Nil)
    if table
      exec(Process.quote(["set-option", "key-table", table]))
    else
      exec("set-option -u key-table")
    end

    exec(Process.quote(["switch-client", "-T", table || "root"]))
  end

  # Text as it is, for commands that expand formats and strftime sequences
  def self.escape_format(text : String)
    text.gsub("#", "##").gsub("%", "%%")
  end

  # A binding's command without what it takes to leave fingers mode and run it
  def self.readable_command(command : String) : String
    command.sub(/^run-shell (-b )?/, "").strip('"').sub(/^.*send-input exit; */, "").strip
  end

  # The keys of the fingers table that do not go to tmux-fingers itself, with
  # what they run
  def other_fingers_keys(cli : String) : Array(Tuple(String, String))
    exec("list-keys -T fingers").lines.compact_map do |line|
      next if line.includes?("#{cli} send-input") || line.includes?("#{Process.quote(cli)} send-input")

      match = line.match(/^bind-key\s+(?:-r\s+)?-T\s+fingers\s+(?<key>\S+)\s+(?<command>.*)$/)
      {match["key"].lchop('\\'), Tmux.readable_command(match["command"])} if match
    end
  end

  def server_start : String
    exec("display-message -p '\#{start_time}'").chomp
  end

  def disable_prefix
    set_global_option("prefix", "None")
    set_global_option("prefix2", "None")
  end

  def set_global_option(name, value)
    exec(Process.quote(["set-option", "-g", name, value]))
  end

  def get_global_option(name)
    exec(["show", "-gqv", name].join(' ')).chomp
  end

  def set_buffer(value, use_system_clipboard = true)
    return unless value

    if @version >= Tmux.tmux_version_to_semver("3.2") && use_system_clipboard
      args = ["load-buffer", "-w", "-"]
    else
      args = ["load-buffer", "-"]
    end

    # To avoid shell escaping nightmares, we'll use Process and write directly to stdin
    cmd = Process.new(
      tmux,
      args,
      input: :pipe,
      output: :pipe,
      error: :pipe,
    )

    cmd.input.print(value)
    cmd.input.close

    cmd.wait

    nil
  end

  def select_pane(id)
    args = ["select-pane", "-t", id]

    if @version >= Tmux.tmux_version_to_semver("3.1")
      args << "-Z"
    end

    exec(args.join(' '))
  end

  def zoom_pane(id)
    exec(["resize-pane", "-Z", "-t", id].join(' '))
  end

  # TODO
  def parse_style(style)
    style_printer.print(style).chomp
  end

  def style_printer
    @style_printer ||= TmuxStylePrinter.new
  end

  def tmux
    "tmux"
  end

  def build_tmux_output_format(fields)
    fields.map { |field| format("\#{%<field>s}", field: field) }.join(";")
  end

  def parse_tmux_formatted_output(output)
    output.split("\n").map do |line|
      fields = line.split(";")
      yield fields
    end
  end

  def socket_flag_value
    return ENV["FINGERS_TMUX_SOCKET"] if ENV["FINGERS_TMUX_SOCKET"]
    socket
  end

  def display_message(msg, delay = 100)
    duration = @version >= Tmux.tmux_version_to_semver("3.2") ? ["-d", delay.to_s] : [] of String
    exec(Process.quote(["display-message"] + duration + [msg]))
  end

  def exec(cmd)
    @sh.exec("#{tmux} #{cmd}")
  end
end
