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
    {"1" => true, "true" => true, "TRUE" => true, "0" => false, "" => false, "on" => false}.each do |value, expected|
      config = Fingers::Config.new
      Fingers::Options.parse("keep_colors", value, config)
      config.keep_colors.should eq expected
    end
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
