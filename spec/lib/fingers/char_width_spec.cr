require "../../spec_helper"
require "../../../src/fingers/char_width"

describe Fingers::CharWidth do
  it "counts the columns text takes" do
    Fingers::CharWidth.of("hello").should eq 5
    Fingers::CharWidth.of("最終形:").should eq 7
    Fingers::CharWidth.of("🦀 rust").should eq 7
    Fingers::CharWidth.of("│ box → ").should eq 8
    Fingers::CharWidth.of("e\u0301").should eq 1
  end
end
