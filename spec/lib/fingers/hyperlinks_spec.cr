require "../../spec_helper"
require "../../../src/fingers/hyperlinks"

private def link(uri, text)
  "\e]8;;#{uri}\e\\#{text}\e]8;;\e\\"
end

describe Fingers::Hyperlinks do
  it "leaves plain text alone" do
    Fingers::Hyperlinks.parse("one\n\ntwo\tthree").should eq({["one", "", "two\tthree"], {} of Int32 => Array(Fingers::Hyperlinks::Link)})
  end

  it "takes out colors, and draws lines" do
    Fingers::Hyperlinks.parse("\e[1;38:5:4mone\e[0m \u000elqk\u000f qq\n\u000ex\nx\u000fx")[0].should eq ["one ┌─┐ qq", "│", "│x"]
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

  it "leaves out URLs that cannot be one" do
    Fingers::Hyperlinks.parse("\e]8;;not a url\e\\x\e]8;;\e\\ \e]8;;\e\\y")[1].should be_empty
  end

  it "joins the pieces of one link" do
    _, links = Fingers::Hyperlinks.parse("\e]8;;http://a/\e\\ab\e[31mcd\e]8;;\e\\ef")
    links[0].map { |link| {link.start, link.size, link.uri} }.should eq [{0, 4, "http://a/"}]
  end

  it "counts characters, not bytes" do
    lines, links = Fingers::Hyperlinks.parse("日本\e]8;id=1;http://a/\a語\e]8;;\a")
    lines.should eq ["日本語"]
    links[0].first.start.should eq 2
  end
end
