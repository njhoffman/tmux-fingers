require "../../spec_helper"
require "../../../src/fingers/hyperlinks"

private def link(uri, text)
  "\e]8;;#{uri}\e\\#{text}\e]8;;\e\\"
end

describe Fingers::Hyperlinks do
  it "leaves plain text alone" do
    Fingers::Hyperlinks.parse("one\n\ntwo\tthree").should eq({["one", "", "two\tthree"], {} of Int32 => Array(Fingers::Hyperlinks::Link)})
  end

  it "takes out colors and charset switches" do
    Fingers::Hyperlinks.parse("\e[1;38:5:4mone\e[0m \u000eqq\u000f")[0].should eq ["one qq"]
  end

  it "finds links by character" do
    lines, links = Fingers::Hyperlinks.parse("x\n最 \e[31m#{link("http://a/", "one")} and #{link("http://b/", "two")}!")

    lines[1].should eq "最 one and two!"
    links.keys.should eq [1]
    links[1].map { |l| {lines[1][l.start, l.size], l.uri} }.should eq [{"one", "http://a/"}, {"two", "http://b/"}]
  end

  it "joins the parts of a link, and takes parameters and BEL" do
    lines, links = Fingers::Hyperlinks.parse("\e]8;id=1;http://a/?b;c\aon\e]8;id=1;http://a/?b;c\ae\e]8;;\a end")

    lines.should eq ["one end"]
    links[0].map { |l| {l.start, l.size, l.uri} }.should eq [{0, 3, "http://a/?b;c"}]
  end

  it "ends a link with its line, and ignores those with blanks" do
    _, links = Fingers::Hyperlinks.parse("\e]8;;http://a/\e\\one\ntwo\n#{link("http://a b/", "x")}")

    links.keys.should eq [0]
  end
end
