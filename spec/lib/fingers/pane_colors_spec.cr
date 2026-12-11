require "../../spec_helper"
require "../../../src/fingers/pane_colors"

private def runs(captured)
  Fingers::PaneColors.parse(captured).map(&.map { |run| {run.start, run.style} })
end

describe Fingers::PaneColors do
  it "tells what is in effect from where" do
    runs("\e[31mred \e[1mbold\e[0m plain").should eq [[{0, "\e[31m"}, {4, "\e[1;31m"}, {8, ""}]]
  end

  it "goes on in the next line" do
    runs("a\e[44mb\nc\e[49md").should eq [[{1, "\e[44m"}], [{0, "\e[44m"}, {1, ""}]]
  end

  it "takes every kind of color" do
    runs("\e[38;5;208;1mx\e[38;2;1;2;3my\e[39;4:3;58:2::1:2:3mz").should eq [
      [{0, "\e[1;38;5;208m"}, {1, "\e[1;38;2;1;2;3m"}, {2, "\e[1;4:3;58:2::1:2:3m"}],
    ]
  end

  it "counts no other escape sequences" do
    runs("\e]8;;http://a/\e\\link\e]8;;\e\\\e[32mx").should eq [[{4, "\e[32m"}]]
  end

  it "paints a part of a line" do
    line = Fingers::PaneColors.parse("ab\e[31mcd\e[0mef")[0]
    Fingers::PaneColors.paint("abcdef", 1, 5, line, "<>").should eq "<>b<>\e[31mcd<>e<>"
    Fingers::PaneColors.paint("abcdef", 3, 4, line, "<>").should eq "<>\e[31md<>"
    Fingers::PaneColors.paint("abcdef", 2, 2, line, "<>").should eq ""
  end
end
