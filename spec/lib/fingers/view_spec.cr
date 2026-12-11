require "../../fakes"

private class Use
  getter state = Fingers::State.new
  getter screen = FakeScreen.new
  getter tmux = FakeTmux.new
  getter view : Fingers::View

  def initialize(lines : Array(String), patterns, mode = "default", session = "$1", alphabet = ["x", "y", "z"])
    set = Fingers::PatternSet.new(patterns, "=")
    hinter = Fingers::Hinter.new(
      input: lines, width: 40, patterns: set.active, state: state, alphabet: alphabet, output: screen,
      reuse_hints: true, hint_position: "left", exclude: [] of String
    )
    @view = Fingers::View.new(
      hinter: hinter, output: screen, original_pane: fake_pane, state: state, tmux: tmux, mode: mode,
      actions: {"main" => ":copy:"}, patterns: set, session_id: session
    )
    view.render
  end

  def keys(*inputs)
    inputs.each { |input| view.process_input(input) }
    self
  end
end

describe Fingers::View do
  patterns = {"number" => "\\d\\d", "word" => "[a-z]{3}"}
  one_line = ["10 20 abc"]

  describe "picking" do
    it "shows the hints and takes one" do
      use = Use.new(one_line, patterns)
      use.screen.text.should contain("z0 y0 xbc")

      use.keys("hint:y:main")
      use.state.result.should eq "20"
      use.state.modifier.should eq "main"
      use.state.exiting.should be_true
    end

    it "keeps the modifier" do
      Use.new(one_line, patterns).keys("hint:x:ctrl").state.modifier.should eq "ctrl"
    end

    it "ignores a letter that starts no hint" do
      use = Use.new(one_line, patterns).keys("hint:w:main", "noop")
      use.state.input.should eq ""
      use.state.exiting.should be_false
      use.screen.text.should contain("z0 y0 xbc")
    end

    it "takes hints of two letters, and letters back" do
      use = Use.new(["10 20 30 40 50"], patterns)
      hint = use.screen.text.match!(/\b([xyz]{2}) /)[1]

      use.keys("hint:#{hint[0]}:main")
      use.state.exiting.should be_false
      use.keys("backspace")
      use.state.input.should eq ""
      use.keys("backspace", "hint:#{hint[0]}:main", "hint:#{hint[1]}:main")
      use.state.result.should match(/^\d\d$/)
    end

    it "leaves without a result" do
      use = Use.new(one_line, patterns).keys("exit")
      use.state.exiting.should be_true
      use.state.result.should eq ""
    end
  end

  describe "the help" do
    it "closes on any key, without leaving or picking" do
      {"exit", "hint:x:main", "toggle-help"}.each do |key|
        use = Use.new(one_line, patterns).keys("toggle-help")
        use.state.show_help.should be_true
        use.keys(key)
        use.state.show_help.should be_false
        use.state.exiting.should be_false
        use.screen.text.should contain("z0 y0 xbc")
      end
    end

    it "does not hold up the end" do
      Use.new(one_line, patterns).keys("toggle-help", "quit").state.exiting.should be_true
      Use.new(one_line, patterns).keys("patterns", "quit").state.exiting.should be_true
    end
  end

  describe "several picks" do
    it "tells how many there are" do
      use = Use.new(one_line, patterns).keys("toggle-multi-mode")
      use.screen.text.should contain(" 0 picked ")
      use.keys("hint:x:main").screen.text.should contain(" 1 picked ")
    end

    it "joins them with spaces, in the order they were picked" do
      use = Use.new(one_line, patterns).keys("toggle-multi-mode", "hint:x:main", "hint:z:main")
      use.state.exiting.should be_false
      use.keys("toggle-multi-mode")
      use.state.result.should eq "abc 10"
      use.state.exiting.should be_true
    end

    it "joins them with what the option says" do
      Fingers.config.multi_separator = "\\n"
      Use.new(one_line, patterns).keys("toggle-multi-mode", "hint:x:main", "hint:z:main", "toggle-multi-mode").state.result.should eq "abc\n10"
      Fingers.config.multi_separator = "\\t,"
      Use.new(one_line, patterns).keys("toggle-multi-mode", "hint:x:main", "hint:z:main", "toggle-multi-mode").state.result.should eq "abc\t,10"
    ensure
      Fingers.config.multi_separator = " "
    end

    it "joins them with nothing on Enter" do
      Use.new(one_line, patterns).keys("toggle-multi-mode", "hint:x:main", "hint:z:main", "enter").state.result.should eq "abc10"
    end

    it "takes a pick back" do
      use = Use.new(one_line, patterns).keys("toggle-multi-mode", "hint:x:main", "hint:z:main", "hint:x:main")
      use.state.selected_hints.should eq ["z"]
      use.keys("toggle-multi-mode").state.result.should eq "10"
    end

    it "gives nothing when all are taken back" do
      use = Use.new(one_line, patterns).keys("toggle-multi-mode", "hint:x:main", "hint:x:main", "toggle-multi-mode")
      use.state.result.should eq ""
      use.state.exiting.should be_true
    end

    it "is not for Enter alone, nor for jump mode" do
      Use.new(one_line, patterns).keys("enter").state.exiting.should be_false
      Use.new(one_line, patterns, mode: "jump").keys("toggle-multi-mode").state.multi_mode.should be_false
    end
  end

  it "shows no list that does not fit, nor waits for it to close" do
    set = Fingers::PatternSet.new({"number" => "\\d\\d"}, "=")
    state, tmux = Fingers::State.new, FakeTmux.new
    hinter = Fingers::Hinter.new(input: ["10"], width: 9, patterns: set.active, state: state, alphabet: ["x", "y"], output: FakeScreen.new, exclude: [] of String)
    view = Fingers::View.new(hinter: hinter, output: FakeScreen.new, original_pane: fake_pane(width: 9), state: state, tmux: tmux, mode: "default", patterns: set)
    {"toggle-help", "patterns"}.each { |key| view.process_input(key) }

    state.show_help.should be_false
    state.show_patterns.should be_false
    tmux.commands.last.should contain("too small")
  end

  describe "the patterns" do
    it "turns one off, and tells the session" do
      use = Use.new(one_line, patterns).keys("patterns", "hint:a:main")
      use.screen.contents.should contain("[ ] number")
      use.tmux.commands.should contain("set-option -t '$1' @fingers-off-patterns =number")

      use.keys("exit")
      use.state.exiting.should be_false
      use.screen.text.should contain("10 20 xbc")
    end

    it "goes back to what is saved" do
      use = Use.new(one_line, patterns).keys("patterns", "hint:a:main", "backspace")
      use.screen.contents.split(Fingers::View::CLEAR_SEQ).last.should contain("[x] number")
      use.tmux.commands.last.should contain("set-option -u -t '$1' @fingers-off-patterns")
    end

    it "asks nothing of a session when they are for this time only" do
      use = Use.new(one_line, patterns, session: "").keys("patterns", "hint:a:main", "enter", "backspace")
      use.tmux.commands.should be_empty
      use.state.show_patterns.should be_true
    end

    it "gives what was picked its new hint" do
      use = Use.new(one_line, patterns).keys("toggle-multi-mode", "hint:x:main", "patterns", "hint:a:main", "patterns")
      use.state.multi_matches.should eq ["abc"]
      use.state.selected_hints.should eq ["x"]
      use.keys("toggle-multi-mode").state.result.should eq "abc"
    end
  end

  describe "errors" do
    it "leaves out a pattern PCRE gives up on, and names it" do
      use = Use.new(["x" * 60, "10"], {"hard" => "(x+x+)+y", "number" => "\\d\\d"})
      use.state.exiting.should be_false
      use.screen.text.should contain("x0")
      use.tmux.commands.last.should match(/display-message.*hard/)
    end

    it "ends, and says why, when it cannot draw" do
      use = Use.new(["10 20 30"], {"number" => "\\d\\d"}, alphabet: [] of String)
      use.state.exiting.should be_true
      use.tmux.commands.last.should contain("display-message")
    end
  end
end
