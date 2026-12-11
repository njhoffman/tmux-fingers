require "../../spec_helper"
require "../../../src/fingers/help"

describe Fingers::Help do
  actions = {"main" => ":copy:", "shift" => ":paste:", "ctrl" => "/opt/bin/open.sh --now", "alt" => ""}

  it "tells what each modifier does" do
    rows = Fingers::Help.new("default", actions, [{"Space", "run-shell foo"}]).rows.to_h

    rows["hint"].should eq "copy"
    rows["Shift+hint"].should eq "copy and paste"
    rows["Ctrl+hint"].should eq "copy, then open.sh"
    rows.has_key?("Alt+hint").should be_false
    rows["Space"].should eq "run-shell foo"
  end

  it "leaves out what jump mode does not have" do
    rows = Fingers::Help.new("jump", actions, [] of Tuple(String, String)).rows.to_h

    rows["hint"].should eq "jump to the match"
    rows.has_key?("Tab").should be_false
    rows.has_key?("Ctrl+hint").should be_false
  end

  it "stays inside the pane" do
    help = Fingers::Help.new("default", actions, [{"Space", "x" * 300}])

    help.draw(60, 8).scan(/\e\[(\d+);\d+H/).map { |m| m[1].to_i }.max.should be <= 8
    help.draw(60, 8).gsub(/\e\[[0-9;]*[mH]/, "\n").lines.max_of(&.size).should be <= 60
    help.draw(10, 2).should eq ""
  end
end
