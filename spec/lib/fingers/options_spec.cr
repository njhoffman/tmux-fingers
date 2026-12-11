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
end
