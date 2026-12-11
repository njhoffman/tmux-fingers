require "../../spec_helper"
require "../../../src/fingers/screen_position"

describe Fingers::ScreenPosition do
  it "is the same place when nothing wraps" do
    Fingers::ScreenPosition.locate(["one", "", "three"], 2, 1, 10).should eq({2, 1})
  end

  it "counts the rows of wrapped lines" do
    lines = ["a" * 25, "b" * 10, "see here"]
    Fingers::ScreenPosition.locate(lines, 2, 4, 10).should eq({4, 4})
  end

  it "finds places in wrapped lines" do
    Fingers::ScreenPosition.locate(["a" * 25], 0, 9, 10).should eq({0, 9})
    Fingers::ScreenPosition.locate(["a" * 25], 0, 10, 10).should eq({1, 0})
    Fingers::ScreenPosition.locate(["a" * 25], 0, 23, 10).should eq({2, 3})
  end

  it "wraps wide characters whole, and counts tabs" do
    Fingers::ScreenPosition.locate(["a最最x"], 0, 3, 4).should eq({1, 1})
    Fingers::ScreenPosition.locate(["a\tb"], 0, 2, 20).should eq({0, 2})
    Fingers::ScreenPosition.locate(["a\tbcd", "x"], 1, 0, 10).should eq({2, 0})
  end
end
