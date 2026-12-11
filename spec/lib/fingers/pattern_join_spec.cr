require "../../spec_helper"
require "../../../src/fingers/pattern_join"

private def found(patterns, text)
  text.scan(Regex.new(Fingers::PatternJoin.join(patterns))).map(&.[0])
end

describe Fingers::PatternJoin do
  it "finds what any of them does" do
    found(["a+", "b"], "caab").should eq ["aa", "b"]
  end

  it "keeps the options of a pattern to it" do
    found(["(?i)foo", "bar"], "FOO BAR bar").should eq ["FOO", "bar"]
  end

  it "keeps back references to the pattern's own groups" do
    found(["(x)(y)", %q((['"]).*?\1)], "say 'a b' xy").should eq ["'a b'", "xy"]
    found([%q((.)\1), %q((.)-\1)], "aa b-b").should eq ["aa", "b-b"]
  end

  it "leaves what only looks like one alone" do
    found(["(x)", %q([\1]a), %q((b)\1)], "bb").should eq ["bb"]
    found(["(x)", %q(\\\\1(b)\1)], %q(\\1bb)).should eq [%q(\\1bb)]
  end
end
