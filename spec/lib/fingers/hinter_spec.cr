require "../../fakes"
require "spec"
require "../../spec_helper.cr"
require "../../../src/fingers/hinter"
require "../../../src/fingers/state"
require "../../../src/fingers/config"

record StateDouble, selected_hints : Array(String)

class TextOutput < ::Fingers::Printer
  def initialize
    @contents = ""
  end

  def print(msg)
    self.contents += msg
  end

  def flush
  end

  property :contents
end

def generate_lines
  input = 50.times.map do
    10.times.map do
      rand.to_s.split(".").last[0..15].rjust(16, '0')
    end.join(" ")
  end.join("\n")
end

describe Fingers::Hinter do
  it "works in a grid of lines" do
    width = 100
    input = generate_lines
    output = TextOutput.new

    patterns = Fingers::BUILTIN_PATTERNS.values.to_a
    alphabet = "asdf".split("")

    hinter = Fingers::Hinter.new(
      input: input.split("\n"),
      width: width,
      patterns: patterns,
      state: ::Fingers::State.new,
      alphabet: alphabet,
      output: output,
    )
  end

  it "only highlights captured groups" do
    width = 100
    input = "
On branch ruby-rewrite-more-like-crystal-rewrite-amirite
Your branch is up to date with 'origin/ruby-rewrite-more-like-crystal-rewrite-amirite'.

Changes to be committed:
  (use \"git restore --staged <file>...\" to unstage)
        modified:   spec/lib/fingers/match_formatter_spec.cr

Changes not staged for commit:
  (use \"git add <file>...\" to update what will be committed)
  (use \"git restore <file>...\" to discard changes in working directory)
        modified:   .gitignore
        modified:   spec/lib/fingers/hinter_spec.cr
        modified:   spec/spec_helper.cr
        modified:   src/fingers/cli.cr
        modified:   src/fingers/dirs.cr
        modified:   src/fingers/match_formatter.cr
    "
    output = TextOutput.new

    patterns = Fingers::BUILTIN_PATTERNS.values.to_a
    patterns << "On branch (?<capture>.*)"
    alphabet = "asdf".split("")

    hinter = Fingers::Hinter.new(
      input: input.split("\n"),
      width: width,
      patterns: patterns,
      state: ::Fingers::State.new,
      alphabet: alphabet,
      output: output,
    )
  end

  it "only reuses hints when allow duplicates is false" do
    width = 100
    output = TextOutput.new

    patterns = Fingers::BUILTIN_PATTERNS.values.to_a
    alphabet = "asdf".split("")

    input = "
          modified:   src/fingers/cli.cr
          modified:   src/fingers/cli.cr
          modified:   src/fingers/cli.cr
    "

    hinter = Fingers::Hinter.new(
      input: input.split("\n"),
      width: width,
      patterns: patterns,
      state: ::Fingers::State.new,
      alphabet: alphabet,
      output: output,
      reuse_hints: false
    )

    hinter.run

    alphabet.count { |hint| hinter.lookup(hint) }.should eq 3
    hinter.hint_starting_with?("a").should be_true
    hinter.hint_starting_with?("x").should be_false
  end

  it "can rerender when not reusing hints" do
    width = 100
    output = TextOutput.new

    patterns = Fingers::BUILTIN_PATTERNS.values.to_a
    alphabet = "asdf".split("")

    input = "
          modified:   src/fingers/cli.cr
          modified:   src/fingers/cli.cr
          modified:   src/fingers/cli.cr
    "

    hinter = Fingers::Hinter.new(
      input: input.split("\n"),
      width: width,
      patterns: patterns,
      state: ::Fingers::State.new,
      alphabet: alphabet,
      output: output,
      reuse_hints: false
    )

    hinter.run
    hinter.run
  end
  context "with hint position before" do
    plain = ::Fingers::MatchFormatter.new(
      hint_style: "", highlight_style: "", selected_hint_style: "",
      selected_highlight_style: "", backdrop_style: "", hint_position: "before",
      reset_sequence: ""
    )

    run_before = ->(input : String) do
      output = TextOutput.new
      hinter = Fingers::Hinter.new(
        input: input.split("\n"),
        width: 60,
        patterns: Fingers::Config::BUILTIN_PATTERNS.values.to_a,
        state: ::Fingers::State.new,
        alphabet: ["y"],
        output: output,
        formatter: plain,
        hint_position: "before"
      )
      hinter.run
      {output.contents, hinter}
    end

    it "puts the hint in the column before the match" do
      contents, hinter = run_before.call("see http://www.google.com now")
      contents.should contain("seeyhttp://www.google.com now")
      hinter.lookup("y").not_nil!.offset.should eq({0, 4})
    end

    it "covers the start of a match at the start of the line" do
      contents, _ = run_before.call("http://www.google.com now")
      contents.should contain("yttp://www.google.com now")
    end
  end

  context "with hyperlinks" do
    plain = ::Fingers::MatchFormatter.new(
      hint_style: "", highlight_style: "", selected_hint_style: "",
      selected_highlight_style: "", backdrop_style: "", hint_position: "left",
      reset_sequence: ""
    )

    run_links = ->(line : String, links : Array(Fingers::Hyperlinks::Link)) do
      output = TextOutput.new
      hinter = Fingers::Hinter.new(
        input: [line], width: 60, patterns: [Fingers::BUILTIN_PATTERNS["ip"]],
        state: ::Fingers::State.new, alphabet: ["y", "z"], output: output,
        formatter: plain, hint_position: "left", reuse_hints: true,
        hyperlinks: {0 => links}
      )
      hinter.run
      {output.contents, hinter}
    end

    it "hints the text and gives the link, between matches" do
      contents, hinter = run_links.call("10.0.0.1 docs 10.0.0.1", [Fingers::Hyperlinks::Link.new(9, 4, "http://a/")])

      contents.should contain("z0.0.0.1 yocs z0.0.0.1")
      hinter.lookup("y").not_nil!.text.should eq "http://a/"
      hinter.lookup("y").not_nil!.offset.should eq({0, 9})
    end

    it "wins over a match it overlaps" do
      contents, hinter = run_links.call("10.0.0.1 x", [Fingers::Hyperlinks::Link.new(0, 8, "http://a/")])

      contents.should contain("y0.0.0.1 x")
      hinter.lookup("y").not_nil!.text.should eq "http://a/"
    end

    it "is left out when turned off" do
      _, hinter = run_links.call("docs", [Fingers::Hyperlinks::Link.new(0, 4, "http://a/")])
      hinter.change([] of String, {} of Int32 => Array(Fingers::Hyperlinks::Link))
      hinter.run
      hinter.lookup("y").should be_nil
    end
  end

  describe "places and exclusions" do
    run_on = ->(lines : Array(String), exclude : Array(String)) do
      hinter = Fingers::Hinter.new(
        input: lines, width: 60, patterns: [Fingers::BUILTIN_PATTERNS["ip"], Fingers::BUILTIN_PATTERNS["path"]],
        state: ::Fingers::State.new, alphabet: ["x", "y", "z"], output: TextOutput.new,
        hint_position: "left", reuse_hints: true, exclude: exclude
      )
      hinter.run
      hinter
    end

    it "tells the line and column after a file" do
      hinter = run_on.call(["a/b.cr:12:3 x", "a/b.cr(7) x", "File \"/c/d.py\", line 9"], [] of String)

      ["z", "y", "x"].map { |hint| hinter.lookup(hint).not_nil! }.map { |target| {target.text, target.place} }.should eq [
        {"a/b.cr", ["12", "3"]}, {"a/b.cr", ["7"]}, {"/c/d.py", ["9"]},
      ]
    end

    it "has no places for anything else" do
      hinter = run_on.call(["10.0.0.1:80 10.0.0.1:90"], [] of String)
      hinter.lookup("z").should be_nil
      hinter.lookup("x").not_nil!.place.should be_empty
    end

    it "leaves out what is excluded" do
      hinter = run_on.call(["nick@host:/home/nick $ ls /tmp/x", "10.0.0.1"], ["^\\S+@\\S+ \\$", "\\.1\\b"])
      hinter.lookup("x").not_nil!.text.should eq "/tmp/x"
      hinter.lookup("y").should be_nil
    end
  end

  it "draws a pattern's own highlight, and the colors around matches" do
    output = TextOutput.new
    formatter = ::Fingers::MatchFormatter.new(hint_style: "[h]", highlight_style: "[hl]", backdrop_style: "", hint_position: "left", reset_sequence: "")
    pattern = "v(?<match>\\d\\d)|ab"
    Fingers::Hinter.new(
      input: ["x v12 ab"], width: 20, patterns: [pattern], state: ::Fingers::State.new, alphabet: ["y", "z"],
      output: output, formatter: formatter, hint_position: "left", reuse_hints: true,
      colors: [[Fingers::PaneColors::Run.new(1, "<red>"), Fingers::PaneColors::Run.new(3, "")]],
      styles: [{/ab/, "[own]"}]
    ).run

    output.contents.should contain("[h]z[hl]2")
    output.contents.should contain("[h]y[own]b")
    output.contents.should contain("x\e[0m<red> v")
  end

  describe "drawing" do
    draw = ->(line : String, patterns : Array(String), alphabet : Array(String), position : String, width : Int32) do
      screen = FakeScreen.new
      hinter = Fingers::Hinter.new(
        input: [line], width: width, patterns: patterns, state: ::Fingers::State.new, alphabet: alphabet, output: screen,
        formatter: ::Fingers::MatchFormatter.new(hint_style: "", highlight_style: "", backdrop_style: "", hint_position: position, reset_sequence: ""),
        hint_position: position, reuse_hints: true, exclude: [] of String
      )
      hinter.run
      {screen.text, hinter}
    end

    it "leaves every column where it was" do
      {"left", "right", "before"}.each do |position|
        {"ab 10", "日本10 x", "10\tx", "日\t10\tx", "a 10日本 20\tz", "\u{1f980} 10\t\u{1f980}\tx", "10"}.each do |line|
          plain, _ = draw.call(line, [] of String, ["x", "y"], position, 80)
          hinted, _ = draw.call(line, ["\\d\\d|日本"], ["x", "y"], position, 80)
          Fingers::CharWidth.of(hinted).should eq Fingers::CharWidth.of(plain)
        end
      end
    end

    it "turns tabs into the columns they take" do
      draw.call("a\tb\t日\tc", [] of String, ["x"], "left", 80)[0].should eq "a       b       日      c"
      # at the end of the row it stops
      draw.call("abcdefgh\tx", [] of String, ["x"], "left", 12)[0].should eq "abcdefgh   x"
    end

    it "gives no hint to what is shorter than it" do
      text, hinter = draw.call("ab cd ef 1 gh", ["[a-z]{2}|\\d"], ["x", "y"], "left", 80)
      text.should contain(" 1 ")
      # of hints of 1, 2, 3, 4 and 4 letters, two fit
      ["ab", "cd", "ef", "gh"].map { |match| hinter.hint_for(match).try(&.size) }.should eq [2, 1, nil, nil]
    end

    it "gives a hint in use to nothing else" do
      link = ->(start : Int32, size : Int32) { Fingers::Hyperlinks::Link.new(start, size, "http://a/") }
      screen = FakeScreen.new
      hinter = Fingers::Hinter.new(
        input: ["abcdef g 10000 20000 30000"], width: 80, patterns: ["\\d{5}"], state: ::Fingers::State.new, alphabet: ["x", "y"],
        output: screen, reuse_hints: true, exclude: [] of String, hyperlinks: {0 => [link.call(0, 6), link.call(7, 1)]}
      )
      hinter.run

      hints = ["http://a/", "10000", "20000", "30000"].map { |match| hinter.hint_for(match).not_nil! }
      hints.uniq.size.should eq 4
      # nor is it drawn where it does not fit
      screen.text.should contain(" g ")
    end

    it "covers the start where there is no room before" do
      draw.call("日10", ["\\d\\d"], ["x"], "before", 80)[0].should eq "日x0"
      draw.call("a 10", ["\\d\\d"], ["x"], "before", 80)[0].should eq "ax10"
    end

    it "finds nothing in nothing" do
      draw.call("", ["\\d"], ["x"], "left", 80)[0].should eq ""
      draw.call("10", [""], ["x"], "left", 80)[0].should eq "10"
    end

    it "tells which patterns PCRE gives up on" do
      _, hinter = draw.call("x" * 10, ["x{10}"], ["y"], "left", 80)
      hinter.drop_failing_patterns.should be_empty

      slow = Fingers::Hinter.new(
        input: ["x" * 60], width: 80, patterns: ["(x+x+)+y", "\\d"], state: ::Fingers::State.new, alphabet: ["y"],
        output: FakeScreen.new, exclude: [] of String
      )
      slow.drop_failing_patterns.should eq ["(x+x+)+y"]
      slow.run
    end
  end
end
