require "cling"
require "file_utils"
require "./base"
require "../dirs"
require "../config"
require "../pattern_join"
require "../saved_state"
require "../options"
require "../options/*"
require "../../tmux"
require "colorize"

class Fingers::Commands::LoadConfig < Cling::Command
  @fingers_options_names : Array(String) | Nil

  # as it was loaded last
  @previous : Fingers::Config | Nil

  property config : Fingers::Config = Fingers::Config.new

  PRIVATE_OPTIONS = [
    "cli"
  ]

  def setup : Nil
    @config = Fingers::Config.new
    @name = "load-config"
  end

  def run(arguments, options) : Nil
    @previous = Config.load_from_cache rescue nil
    errors = validate_options
    parse_tmux_conf
    errors.concat(drop_broken_patterns)
    errors.concat(drop_floating_pane)

    save_config
    remove_old_state
    errors.concat(setup_bindings)

    report(errors)
  end

  # private

  def parse_tmux_conf
    shell_safe_options.each do |option, value|
      Fingers::Options.parse(option, value, config)
    end

    add_builtin_patterns

    config.tmux_version = tmux_version
  end

  def save_config
    Fingers.reset_config
    config.save
    Fingers.reset_config
  end

  # Only new versions of tmux have floating panes
  def drop_floating_pane : Array(String)
    return [] of String if !config.floating_pane || `tmux list-commands -F '\#{command_list_name}' 2>&1`.lines.includes?("new-pane")

    config.floating_pane = false
    ["#{to_tmux_option("floating_pane")}: this tmux has no floating panes"]
  end

  # Patterns that are fine alone can still fail together, as they are used
  def drop_broken_patterns : Array(String)
    errors = [] of String
    kept = {} of String => String

    begin
      Regex.new(PatternJoin.join(config.patterns.values))
      return errors
    rescue ArgumentError
      # one at a time, to find which
    end

    config.patterns.each do |name, pattern|
      Regex.new(PatternJoin.join([*kept.values, pattern]))
      kept[name] = pattern
    rescue e : ArgumentError
      errors << "#{to_tmux_option("pattern-#{name}")}: does not work with the other patterns: #{e.message}"
    end

    config.patterns = kept
    errors
  end

  # Every tmux server has its own directory: remove those of servers that ended
  def remove_old_state
    Dir.each_child(Fingers::Dirs::STATE) do |name|
      match = name.match(/^tmux-(\d+)$/)
      next unless match && !SavedState.alive?(match[1].to_i64)

      FileUtils.rm_rf(Fingers::Dirs::STATE / name)
    end
  rescue e : File::Error
    Log.error { "Could not remove old state: #{e.message}" }
  end

  def add_builtin_patterns
    pattern_names = [] of String

    if config.enabled_builtin_patterns == "all"
      pattern_names = ::Fingers::BUILTIN_PATTERNS.keys
    else
      pattern_names = config.enabled_builtin_patterns.split(",")
    end

    pattern_names.each do |name|
      pattern = Fingers::BUILTIN_PATTERNS[name]?
      # one's own of that name wins
      config.patterns[name.to_s] = pattern if pattern && !config.patterns.has_key?(name.to_s)
    end
  end

  # All in one tmux call: one per key takes most of a second
  def setup_bindings : Array(String)
    commands = stale_keys

    commands.concat(root_bindings) if Fingers.config.enable_bindings
    commands.concat(fingers_mode_bindings)
    commands << ["set-option", "-g", "@fingers-cli", quoted_cli]

    path = Fingers::Dirs::ROOT / "bindings.conf"
    File.write(path, commands.map { |command| Process.quote(command) }.join("\n") + "\n")

    error = IO::Memory.new
    status = Process.run("tmux", ["source-file", path.to_s], error: error)
    return [] of String if status.success?

    Log.error { "Could not bind keys: #{error}" }
    ["could not bind keys: #{error.to_s.lines.join(", ").strip}"]
  end

  # What an earlier load bound and this one does not
  def stale_keys : Array(Array(String))
    result = [] of Array(String)
    # the first time, there are none
    return result unless @previous

    mine = fingers_mode_bindings.map(&.[2])
    wanted = Fingers.config.enable_bindings ? root_bindings.map(&.[1]) : [] of String
    old = [@previous.try(&.key), @previous.try(&.jump_key)].compact

    tables = old == wanted ? ["fingers"] : ["fingers", "prefix"]
    tables.each do |table|
      keys = IO::Memory.new
      Process.run("tmux", ["list-keys", "-T", table], output: keys)

      keys.to_s.each_line do |line|
        next unless match = line.match(/^bind-key\s+(?:-r\s+)?-T\s+\S+\s+(\S+)\s+(.*)$/)

        key = match[1].strip("\"'").lchop('\\')
        stale = table == "fingers" ? match[2].includes?("#{quoted_cli} send-input") && !mine.includes?(key) : match[2].includes?("#{quoted_cli} start") && old.includes?(key) && !wanted.includes?(key)
        result << ["unbind-key", "-T", table, key] if stale
      end
    end

    result
  end

  def root_bindings
    log = Process.quote(Fingers::Dirs::LOG_PATH.to_s)

    {Fingers.config.key => "start", Fingers.config.jump_key => "start --mode jump"}.reject("").map do |key, command|
      ["bind-key", key, "run-shell", "-b", "#{quoted_cli} #{command} \#{pane_id} >>#{log} 2>&1"]
    end
  end

  def fingers_mode_bindings
    bindings = [] of Array(String)

    ("a".."z").to_a.each do |char|
      next if char.match(DISALLOWED_CHARS)

      bindings << fingers_mode_bind(char, "hint:#{char}:main")
      bindings << fingers_mode_bind(char.upcase, "hint:#{char}:shift")
      bindings << fingers_mode_bind("C-#{char}", "hint:#{char}:ctrl")
      bindings << fingers_mode_bind("M-#{char}", "hint:#{char}:alt")
    end

    {
      "C-c"    => "exit",
      "q"      => "exit",
      "Escape" => "exit",
      "?"      => "toggle-help",
      ","      => "patterns",
      "Enter"  => "enter",
      "Tab"    => "toggle-multi-mode",
      "BSpace" => "backspace",
      "Any"    => "noop",
    }.each { |key, command| bindings << fingers_mode_bind(key, command) }

    bindings
  end

  # The valid ones
  getter shell_safe_options : Hash(String, String) do
    names = fingers_options_names.reject { |name| PRIVATE_OPTIONS.includes?(from_tmux_option(name)) }

    names.map { |name| from_tmux_option(name) }.zip(option_values(names)).to_h
  end

  # One tmux call for all, as each takes milliseconds
  def option_values(names : Array(String)) : Array(String)
    return [] of String if names.empty?

    args = names.flat_map { |name| ["show-option", "-gv", name, ";"] }
    output = IO::Memory.new
    Process.run("tmux", args[0..-2], output: output)
    values = output.to_s.lines

    return values if values.size == names.size

    # some value has several lines
    names.map { |name| `tmux show-option -gv #{name}`.chomp }
  end

  def fingers_options_names
    @fingers_options_names ||= `tmux show-options -g | grep ^@fingers`
                                 .chomp.split("\n")
                                 .map { |line| line.split(" ")[0] }
                                 .reject { |option| option.empty? }
  end

  # Leaves invalid options out, so that one does not disable all the rest
  def validate_options : Array(String)
    errors = [] of String

    shell_safe_options.reject! do |option, value|
      is_valid, message = Fingers::Options.valid?(option, value)
      errors << "#{to_tmux_option(option)}: #{message}" unless is_valid
      !is_valid
    end

    errors
  end

  def report(errors : Array(String))
    return if errors.empty?

    puts "[tmux-fingers] Configuration errors:".colorize(:red)
    errors.each { |error| puts "  - #{error}" }
    tmux.display_message(Tmux.escape_format("[tmux-fingers] #{errors.join("; ")}"), 5000)
    exit(1)
  end

  def from_tmux_option(value)
    name = value.gsub(/^@fingers-/, "")
    # the name of a pattern stays as it is
    kind, dash, rest = name.partition('-')
    return "#{kind}_#{rest}" if {"pattern", "exclude"}.includes?(kind) && !rest.empty?

    name.tr("-", "_")
  end

  def to_tmux_option(value)
    "@fingers-#{value.to_s.tr("_", "-")}"
  end

  # Not in the background (-b): tmux then takes the next key when this one has been
  # handed over, so keys typed quickly cannot overtake each other.
  def fingers_mode_bind(key, command)
    send = ["run-shell", "#{quoted_cli} send-input #{command}"]
    return ["bind-key", "-Tfingers", key] + send unless numbered_keys?

    count = KeyOrder::OPTION
    send[1] += " '\#{#{count}}'"
    ["bind-key", "-Tfingers", key, "set-option", "-sF", count, "\#{e|+|:\#{#{count}},1}", ";"] + send
  end

  # tmux waits no more since 3.9: see KeyOrder
  getter? numbered_keys : Bool do
    !config.tmux_version.empty? && Tmux.tmux_version_to_semver(config.tmux_version) >= Tmux.tmux_version_to_semver("3.9")
  end

  getter quoted_cli : String do
    Process.quote(Process.executable_path || "tmux-fingers")
  end

  def tmux
    Tmux.new(tmux_version)
  end

  def tmux_version
    `tmux -V`.chomp.split(" ").last
  end
end
