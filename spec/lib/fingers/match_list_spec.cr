require "../../spec_helper"
require "../../../src/fingers/match_list"

describe Fingers::MatchList do
  patterns = {"ip" => "\\d+\\.\\d+\\.\\d+\\.\\d+", "key" => "key=(?<match>\\w+)", "number" => "\\d+"}

  it "lists the lowest first, with the pattern and the place" do
    list = Fingers::MatchList.new(["a 1.2.3.4 key=abc", "", "42", "", ""], patterns, 80)

    list.matches.map(&.to_s).should eq [
      "2\t0\t2\t0\tnumber\t42",
      "4\t14\t3\t2\tkey\tabc",
      "4\t2\t7\t2\tip\t1.2.3.4",
    ]
  end

  it "counts wrapped rows" do
    list = Fingers::MatchList.new(["x" * 25 + " 42", "y" * 11], patterns, 10)

    match = list.matches.first
    match.up.should eq 2
    match.column.should eq 6
  end

  it "lists links, which win over matches they overlap" do
    links = {0 => [Fingers::Hyperlinks::Link.new(3, 4, "http://a/")]}
    list = Fingers::MatchList.new(["42 docs 1.2.3.4", ""], patterns, 80, links)

    list.matches.map(&.to_s).should eq [
      "1\t8\t7\t0\tip\t1.2.3.4",
      "1\t3\t4\t0\thyperlink\thttp://a/",
      "1\t0\t2\t0\tnumber\t42",
    ]
  end

  it "finds nothing without patterns" do
    Fingers::MatchList.new(["1.2.3.4"], {} of String => String, 80).matches.should be_empty
  end
end
