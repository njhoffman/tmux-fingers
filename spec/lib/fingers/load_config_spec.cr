require "file_utils"
require "../../fakes"

# With these options instead of a tmux server's
private class Loading < Fingers::Commands::LoadConfig
  property given = {} of String => String

  def fingers_options_names
    given.keys
  end

  def option_values(names : Array(String)) : Array(String)
    names.map { |name| given[name] }
  end
end

private def loading(options = {} of String => String)
  command = Loading.new
  command.given = options
  command.config = Fingers::Config.new(patterns: {} of String => String, exclude: {} of String => String, pattern_style: {} of String => String)
  command
end

describe Fingers::Commands::LoadConfig do
  it "reads the options" do
    command = loading({"@fingers-key" => "x", "@fingers-pattern-mine" => "a+", "@fingers-exclude-it" => "b+", "@fingers-hyperlinks" => "0", "@fingers-enabled-builtin-patterns" => "ip,sha"})
    command.validate_options.should be_empty
    command.parse_tmux_conf

    command.config.key.should eq "x"
    command.config.hyperlinks.should be_false
    command.config.patterns.keys.should eq ["mine", "ip", "sha"]
    command.config.exclude.should eq({"it" => "b+"})
    command.config.tmux_version.should_not be_empty
  end

  it "leaves out bad options, and names them" do
    command = loading({"@fingers-hint-position" => "middle", "@fingers-nope" => "1", "@fingers-pattern-bad" => "(", "@fingers-key" => "x", "@fingers-cli" => "/x"})
    errors = command.validate_options

    errors.size.should eq 3
    errors[0].should start_with("@fingers-hint-position: ")
    errors[1].should eq "@fingers-nope: Unknown option: nope"
    errors[2].should start_with("@fingers-pattern-bad: ")
    command.shell_safe_options.should eq({"key" => "x"})
  end

  it "has every built-in pattern unless told otherwise" do
    command = loading
    command.add_builtin_patterns
    command.config.patterns.keys.should eq Fingers::BUILTIN_PATTERNS.keys.to_a.map(&.to_s)
  end

  it "puts the user's patterns first" do
    command = loading({"@fingers-pattern-z" => "z"})
    command.parse_tmux_conf
    command.config.patterns.keys.first.should eq "z"
  end

  describe "patterns that do not go together" do
    it "keeps all that do" do
      command = loading
      command.config.patterns = {"a" => "a", "b" => "(?<match>b)", "c" => "(?<match>c)", "file" => ""}
      command.drop_broken_patterns.should be_empty
      command.config.patterns.size.should eq 4
    end

    it "drops the ones that break the others" do
      command = loading
      command.config.patterns = {"a" => "a", "bad" => "b(?#", "c" => "c"}
      errors = command.drop_broken_patterns

      errors.size.should eq 1
      errors[0].should start_with("@fingers-pattern-bad: ")
      command.config.patterns.keys.should eq ["a", "c"]
    end
  end

  it "binds a key for every letter and modifier, once" do
    bindings = loading.fingers_mode_bindings
    keys = bindings.map(&.[2])

    keys.uniq.size.should eq keys.size
    {"a", "A", "C-a", "M-a", "Tab", "Enter", "Escape", "?", ",", "Any"}.each { |key| keys.should contain(key) }
    {"c", "i", "m", "q"}.each { |key| bindings.any?(&.last.ends_with?("hint:#{key}:main")).should be_false }
    keys.should_not contain("Space")
    # in the background they could overtake each other
    bindings.each { |binding| binding.should_not contain("-b") }
  end

  it "binds the keys that start it" do
    bindings = loading.root_bindings
    bindings.map(&.[1]).should eq ["F", "J"]
    bindings[0].last.should contain(" start \#{pane_id} >>")
    bindings[1].last.should contain(" start --mode jump \#{pane_id} >>")
  end

  it "binds no key that is empty" do
    Fingers.config.jump_key = ""
    loading.root_bindings.map(&.[1]).should eq ["F"]
  ensure
    Fingers.reset_config
  end

  it "numbers the keys where tmux does not wait for them" do
    command = loading
    command.config.tmux_version = "next-3.9"
    binding = command.fingers_mode_bindings.first
    binding[3..6].should eq ["set-option", "-sF", "@fingers-key-count", "\#{e|+|:\#{@fingers-key-count},1}"]
    binding.last.should end_with("send-input hint:a:main '\#{@fingers-key-count}'")
  end

  it "lets one's own pattern win, whatever its name" do
    command = loading({"@fingers-pattern-url" => "mine", "@fingers-pattern-git-status" => "mine too", "@fingers-exclude-a-b" => "x"})
    command.validate_options.should be_empty
    command.parse_tmux_conf
    command.config.patterns["url"].should eq "mine"
    command.config.patterns["git-status"].should eq "mine too"
    command.config.patterns.has_key?("git_status").should be_false
    command.config.exclude.keys.should eq ["a-b"]
  end

  it "removes the state of servers that ended" do
    dead = Fingers::Dirs::STATE / "tmux-#{2_i64 ** 30}"
    other = Fingers::Dirs::STATE / "tmux-old"
    FileUtils.mkdir_p([dead.to_s, other.to_s])
    loading.remove_old_state

    Dir.exists?(dead).should be_false
    Dir.exists?(other).should be_true
    Dir.exists?(Fingers::Dirs::ROOT).should be_true
  ensure
    FileUtils.rm_rf(other) if other
  end

  it "turns option names into tmux's and back" do
    command = loading
    command.from_tmux_option("@fingers-hint-style").should eq "hint_style"
    command.to_tmux_option("hint_style").should eq "@fingers-hint-style"
  end
end

describe Fingers::Config do
  it "comes back from its file as it was" do
    config = Fingers::Config.new(patterns: {"a" => "(?<match>\\d\"')"}, exclude: {"b" => "x"}, pattern_style: {"url" => "\e[31m"}, multi_separator: "\\n", keep_colors: true)
    Fingers::Config.from_json(config.to_json).to_json.should eq config.to_json
  end

  it "has defaults for options that its file does not know" do
    config = Fingers::Config.from_json(%({"key":"x"}))
    config.key.should eq "x"
    config.multi_separator.should eq " "
  end

  it "has hints of the letters that can be typed" do
    Fingers::ALPHABET_MAP.each_key do |layout|
      letters = Fingers::Config.new(keyboard_layout: layout.to_s).alphabet
      letters.should_not be_empty
      (letters & ["c", "i", "m", "q"]).should be_empty
      letters.uniq.should eq letters
    end
  end

  it "takes letters of one's own" do
    Fingers::Config.new(alphabet_override: "kjh", keyboard_layout: "dvorak").alphabet.should eq ["k", "j", "h"]
    Fingers::Config.new(alphabet_override: "").alphabet.should eq Fingers::Config.new.alphabet
  end
end
