require "../../spec_helper"
require "../../../src/fingers/options"

describe Fingers::Options do
  it "accepts hint position before" do
    Fingers::Options.hint_position.valid?("before").should eq({true, "ok"})
    Fingers::Options.hint_position.valid?("middle")[0].should be_false
  end

  it "accepts the :jump: action" do
    Fingers::Options.alt_action.valid?(":jump:").should eq({true, "ok"})
    Fingers::Options.alt_action.valid?(":nope:")[0].should be_false
  end

  it "ignores empty custom patterns" do
    config = Fingers::Config.new(patterns: {} of String => String)
    Fingers::Options.parse("pattern_0", "", config)
    Fingers::Options.parse("pattern_1", "foo", config)
    config.patterns.should eq({"1" => "foo"})
  end

  it "does not notify about copies by default" do
    Fingers::Config.new.show_copied_notification.should be_false
  end

  describe "alphabet override" do
    it "takes letters that can be typed, each once" do
      Fingers::Options.alphabet_override.valid?("jfkd")[0].should be_true
      {"", "j", "jj", "jfc", "jF", "j1", "j f"}.each do |letters|
        Fingers::Options.alphabet_override.valid?(letters)[0].should eq letters.empty?
      end
    end
  end

  describe "a pattern's own style" do
    it "is kept by the pattern's name" do
      config = Fingers::Config.new(pattern_style: {} of String => String)
      Fingers::Options.valid?("highlight_style_git_status", "fg=red").should eq({true, "ok"})
      Fingers::Options.parse("highlight_style_git_status", "fg=red", config)

      config.pattern_style.should eq({"git_status" => "\e[38;5;1m"})
      Fingers::Options::PatternStyle.key("git-status").should eq "git_status"
    end

    it "is not the style of all" do
      config = Fingers::Config.new(pattern_style: {} of String => String)
      Fingers::Options.parse("highlight_style", "fg=blue", config)
      config.pattern_style.should be_empty
      config.highlight_style.should eq "\e[38;5;4m"
    end

    it "has to be one" do
      Fingers::Options.valid?("highlight_style_url", "fg=mauve")[0].should be_false
    end
  end

  it "keeps patterns and what to leave out apart" do
    config = Fingers::Config.new(patterns: {} of String => String, exclude: {} of String => String)
    Fingers::Options.parse("pattern_a_b", "x", config)
    Fingers::Options.parse("exclude_a_b", "y", config)
    Fingers::Options.parse("exclude_empty", "", config)

    config.patterns.should eq({"a_b" => "x"})
    config.exclude.should eq({"a_b" => "y"})
    Fingers::Options.valid?("exclude_0", "[")[0].should be_false
  end

  it "reads what is true" do
    {"1" => true, "true" => true, "TRUE" => true, "on" => true, "Yes" => true, "0" => false, "" => false, "off" => false, "no" => false}.each do |value, expected|
      config = Fingers::Config.new
      Fingers::Options.parse("keep_colors", value, config)
      config.keep_colors.should eq expected
    end
  end

  it "names what is neither true nor false" do
    Fingers::Options.keep_colors.valid?("on")[0].should be_true
    Fingers::Options.keep_colors.valid?("maybe")[0].should be_false
  end

  it "takes tmux's styles" do
    {"fg=#ff8800" => "\e[38;2;255;136;0m", "fg=brightred,bg=colour208" => "\e[38;5;9m\e[48;5;208m", "strikethrough" => "\e[9m", "fg=terminal" => "\e[0m", "bold,fg=red,nobold" => "\e[1m\e[38;5;1m\e[0m\e[38;5;1m", "bold,none" => "\e[1m\e[0m", "us=red,curly-underscore" => "\e[58;5;1m\e[4:3m"}.each do |style, codes|
      Tmux.style_printer.print(style).should eq codes
    end
    {"fg=colour256", "fg=#ff", "fg=mauve", "underline"}.each { |style| Fingers::Options.hint_style.valid?(style)[0].should be_false }
  end

  it "knows every built-in pattern" do
    names = Fingers::BUILTIN_PATTERNS.keys
    Fingers::Options.enabled_builtin_patterns.valid?(names.join(","))[0].should be_true
    Fingers::Options.enabled_builtin_patterns.valid?("all")[0].should be_true
    Fingers::Options.enabled_builtin_patterns.valid?("ip,nope").should eq({false, "Invalid value(s) 'nope'. Possible values are: all, #{names.join(", ")}"})
  end

  it "takes commands for actions, and :select:" do
    {":select:", ":copy-line:", "my-script --flag", "", "~/bin/x"}.each { |action| Fingers::Options.main_action.valid?(action)[0].should be_true }
  end
end
