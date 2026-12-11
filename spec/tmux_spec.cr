require "./fakes"
require "../src/tmux"

describe Tmux do
  it "returns a semantic version for versions without letters" do
    result = Tmux.tmux_version_to_semver("3.1")
    result.major.should eq 3
    result.minor.should eq 1
    result.patch.should eq 0
  end

  it "returns a semantic version for versions with letters" do
    result = Tmux.tmux_version_to_semver("3.1b")
    result.major.should eq 3
    result.minor.should eq 1
    result.patch.should eq 2
  end

  it "returns a semantic version for versions with letters" do
    result = Tmux.tmux_version_to_semver("3.3a")
    result.major.should eq 3
    result.minor.should eq 3
    result.patch.should eq 1
  end

  it "returns comparable semversions" do
    result = Tmux.tmux_version_to_semver("3.0a") >= Tmux.tmux_version_to_semver("3.1")

    result.should eq false
  end

  it "escapes formats and strftime sequences" do
    Tmux.escape_format("\#{pane_id} \#(date) 100%H").should eq "#\#{pane_id} \#\#(date) 100%%H"
  end

  it "shortens the commands of bindings" do
    Tmux.readable_command("run-shell -b \"\#{@fingers-cli} send-input exit; ~/bin/x.sh -a\"").should eq "~/bin/x.sh -a"
    Tmux.readable_command("copy-mode").should eq "copy-mode"
  end

  it "runs several commands in one call, quoted" do
    tmux = FakeTmux.new
    tmux.exec_all([["display-message", "it's"], ["set", "a", "$b;c"]])
    tmux.commands.should eq [%q(display-message 'it'"'"'s' \; set a '$b;c')]
  end

  it "takes the keys of one session" do
    tmux = FakeTmux.new
    tmux.grab_keys("fingers", "$2")
    tmux.commands.first.scan(/set-option -t '\$2' (\S+) (\S+)/).map { |m| {m[1], m[2]} }.should eq [{"prefix", "None"}, {"prefix2", "None"}, {"key-table", "fingers"}]
    tmux.commands.first.should_not contain("-g")
  end

  it "asks no more of old versions than they can do" do
    old, new = FakeTmux.new("3.0a"), FakeTmux.new("3.2")
    {old, new}.each do |tmux|
      tmux.swap_panes("%1", "%2")
      tmux.select_pane("%1")
      tmux.display_message("hi", 500)
    end

    old.commands.should eq ["swap-pane -d -s %1 -t %2", "select-pane -t %1", "display-message hi"]
    new.commands.should eq ["swap-pane -d -s %1 -t %2 -Z", "select-pane -t %1 -Z", "display-message -d 500 hi"]
  end

  it "captures what a pane shows, scrolled back too" do
    tmux = FakeTmux.new
    tmux.capture_pane(fake_pane)
    tmux.capture_pane(fake_pane, join: false, escapes: true)
    scrolled = fake_pane(height: 10, in_mode: true)
    scrolled.scroll_position = 25
    tmux.capture_pane(scrolled)

    tmux.commands.map(&.squeeze(' ')).should eq ["capture-pane -J -p -t '%7'", "capture-pane -e -p -t '%7'", "capture-pane -J -p -t '%7' -S -25 -E -16"]
  end

  it "makes the window in the pane's session" do
    tmux = FakeTmux.new
    tmux.answers[/new-window/] = %({"window_id":"@1","window_width":80,"window_height":24,"pane_id":"%5","pane_tty":"/dev/pts/9"})
    tmux.create_window("[fingers]", "cat", "$3").pane_id.should eq "%5"
    tmux.commands.first.should contain("-t '$3:'")
  end

  it "finds the user's own keys" do
    tmux = FakeTmux.new
    tmux.answers[/list-keys/] = <<-KEYS
      bind-key  -T fingers a     run-shell "/x/tmux-fingers send-input hint:a:main"
      bind-key  -T fingers Space run-shell -b "/x/y send-input exit; ~/bin/z.sh -a"
      bind-key -r -T fingers \; copy-mode
      KEYS
    tmux.other_fingers_keys("/x/tmux-fingers").should eq [{"Space", "~/bin/z.sh -a"}, {";", "copy-mode"}]
  end

  it "reads a pane in a directory of any name" do
    tmux = FakeTmux.new
    tmux.answers[/display-message/] = %({"pane_id":"%1","window_id":"@1","pane_width":80,"pane_height":24,"pane_left":0,"pane_top":0,"window_width":80,"pane_in_mode":false,"pane_mode":"","scroll_position":null,"window_zoomed_flag":false}/a"b}\\c\n)
    tmux.find_pane_by_id("%1").not_nil!.pane_current_path.should eq %(/a"b}\\c)
  end

  it "captures what other modes show, where tmux can" do
    pane = fake_pane(in_mode: true)
    pane.pane_mode = "tree-mode"
    tmux = FakeTmux.new("3.6")
    tmux.capture_pane(pane)
    tmux.commands.last.should contain("capture-pane -M -J")
    expect_raises(Exception, /3.6/) { FakeTmux.new("3.5a").capture_pane(pane) }
  end

  it "takes tmux's master for the newest" do
    Tmux.tmux_version_to_semver("master").should be > Tmux.tmux_version_to_semver("3.9")
  end

  it "does without a pane that is gone" do
    FakeTmux.new.find_pane_by_id("%99").should be_nil
  end
end

describe Tmux::Shell do
  it "gives what commands print, in turn" do
    shell = Tmux::Shell.new
    shell.exec("echo one; echo two").should eq "one\ntwo\n"
    shell.exec("true").should eq ""
    shell.exec("printf 'cmd-end\\n'").should eq "cmd-end\n"
  end

  it "raises when the shell ends" do
    expect_raises(IO::Error) { Tmux::Shell.new.tap { |shell| shell.exec("exit 0") } }
  end
end
