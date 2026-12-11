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

  it "counts an emoji of several characters once" do
    Fingers::CharWidth.of("\u2764\ufe0f").should eq 2
    Fingers::CharWidth.of("\u{1f980}\ufe0f").should eq 2
    Fingers::CharWidth.of("\u{1f469}\u200d\u{1f467}").should eq 2
    Fingers::CharWidth.of("\u2764").should eq 1
  end

  it "cuts columns off" do
    Fingers::CharWidth.drop_first("hello", 2).should eq "llo"
    Fingers::CharWidth.drop_first("日本x", 1).should eq " 本x"
    Fingers::CharWidth.drop_first("日本x", 2).should eq "本x"
    Fingers::CharWidth.drop_first("e\u0301a", 1).should eq "a"
    Fingers::CharWidth.drop_first("ab", 3).should eq ""
    Fingers::CharWidth.drop_last("hello", 2).should eq "hel"
    Fingers::CharWidth.drop_last("x日本", 1).should eq "x日 "
  end
end
