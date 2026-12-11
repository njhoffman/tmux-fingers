require "file_utils"
require "../../fakes"

private class Runner < Fingers::ActionRunner
  getter tmux = FakeTmux.new
end

private def runner(modifier = "main", match = "some match", mode = "default", pane = fake_pane, main = nil, ctrl = nil, alt = nil, shift = nil, line = nil, place = [] of String)
  Runner.new(
    modifier: modifier, match: match, hint: "xy", original_pane: pane, offset: nil, mode: mode,
    main_action: main, ctrl_action: ctrl, alt_action: alt, shift_action: shift, line: line, place: place
  )
end

# A script, and what it was given
private def with_script(body, &)
  directory = File.tempname("action")
  Dir.mkdir(directory)
  script = Path[directory] / "run me"
  File.write(script, "#!/bin/sh\ncd '#{directory}'\n#{body}\n", 0o755)
  yield Process.quote(script.to_s), Path[directory]
ensure
  FileUtils.rm_rf(directory) if directory
end

describe Fingers::ActionRunner do
  before_each { Fingers.config.use_system_clipboard = false }
  after_each { Fingers.reset_config }

  it "takes the action of the modifier" do
    {"main", "ctrl", "alt", "shift"}.each do |modifier|
      runner(modifier, main: "for main", ctrl: "for ctrl", alt: "for alt", shift: "for shift").final_shell_command.should eq "for #{modifier}"
    end
  end

  it "falls back to the options" do
    Fingers.config.shift_action = "from options"
    runner("shift").final_shell_command.should eq "from options"
    runner("shift", shift: "from arguments").final_shell_command.should eq "from arguments"
  end

  it "pastes, out of copy mode first" do
    runner(main: ":paste:").final_shell_command.should eq "tmux paste-buffer -t %7"
    command = runner(main: ":paste:", pane: fake_pane(in_mode: true)).final_shell_command.not_nil!
    Process.parse_arguments(command).should eq ["tmux", "send-keys", "-t", "%7", "-X", "cancel", ";", "paste-buffer", "-t", "%7"]
  end

  it "copies the match, or its line" do
    copy = runner(main: ":copy:", line: "  all of some match  ")
    copy.run.should be_nil
    copy.tmux.buffers.should eq ["some match"]

    line = runner(main: ":copy-line:", line: "  all of some match  ")
    line.run
    line.tmux.buffers.should eq ["all of some match"]

    without = runner(main: ":copy-line:")
    without.run
    without.tmux.buffers.should eq ["some match"]
  end

  it "copies nothing where nothing should be" do
    jump = runner(mode: "jump", main: ":copy:")
    jump.run
    jump.tmux.buffers.should be_empty
    jump.copies?.should be_false

    select_match = runner(main: ":select:")
    select_match.run
    select_match.tmux.buffers.should be_empty
    select_match.copies?.should be_false

    runner(main: ":jump:").copies?.should be_true
  end

  it "gives a command the match, and what is known of it" do
    with_script(%q(cat > stdin; echo "$MODIFIER|$HINT|$PANE_ID|$MATCH_LINE|$MATCH_COLUMN|$*" > env)) do |script, directory|
      process = runner("ctrl", "it's \"a\" $(match)\nof two", ctrl: "#{script} one 'two three'", place: ["12", "3"]).run.not_nil!
      process.wait.success?.should be_true

      File.read(directory / "stdin").should eq "it's \"a\" $(match)\nof two"
      File.read(directory / "env").should eq "ctrl|xy|%7|12|3|one two three\n"
    end
  end

  it "gives the pattern's name" do
    with_script(%q(echo "${MATCH_PATTERN-none}" > env)) do |script, directory|
      {"url" => "url", nil => "none"}.each do |pattern, expected|
        Runner.new(
          modifier: "main", match: "x", hint: "a", original_pane: fake_pane, offset: nil, mode: "default",
          main_action: script, ctrl_action: nil, alt_action: nil, shift_action: nil, pattern: pattern
        ).run.not_nil!.wait
        File.read(directory / "env").should eq "#{expected}\n"
      end
    end
  end

  it "copies through tmux alone without a display" do
    kept = {"DISPLAY", "WAYLAND_DISPLAY", "XDG_RUNTIME_DIR"}.map { |name| {name, ENV[name]?} }
    kept.each { |name, _| ENV.delete(name) }
    Fingers.config.use_system_clipboard = true
    {nil, "pbcopy", "clip.exe"}.should contain(runner(main: ":copy:").system_copy_command)
  ensure
    kept.try(&.each { |name, value| ENV[name] = value })
  end

  it "gives no line when there is none" do
    with_script(%q(echo "${MATCH_LINE-none}" > env)) do |script, directory|
      runner(main: script).run.not_nil!.wait
      File.read(directory / "env").should eq "none\n"
    end
  end

  it "does not mind a command that reads nothing" do
    with_script("exit 0") do |script, _|
      runner(match: "x" * 1_000_000, main: script).run.not_nil!.wait.success?.should be_true
    end
  end

  it "runs in the pane's directory, when there is one" do
    with_script("") do |_, directory|
      File.write(directory / "here", "#!/bin/sh\npwd > \"$0.pwd\"\n", 0o755)
      runner(main: (directory / "here").to_s, pane: fake_pane(path: directory.to_s)).run.not_nil!.wait
      File.realpath(File.read(directory / "here.pwd").chomp).should eq File.realpath(directory)

      runner(main: (directory / "here").to_s, pane: fake_pane(path: "/nowhere/at/all")).run.not_nil!.wait.success?.should be_true
    end
  end

  it "cannot start what is not there" do
    expect_raises(File::NotFoundError) { runner(main: "/nowhere/at/all").run }
  end

  it "tells how an action failed" do
    with_script("echo fine; echo >&2 went wrong; echo >&2; exit 3") do |script, _|
      status = runner(main: script).run.not_nil!.wait
      Fingers::ActionRunner.failure(status).should eq "3: went wrong"
    end
    with_script("exit 4") do |script, _|
      Fingers::ActionRunner.failure(runner(main: script).run.not_nil!.wait).should eq "4"
    end
    with_script("kill -KILL $$") do |script, _|
      Fingers::ActionRunner.failure(runner(main: script).run.not_nil!.wait).should eq "KILL"
    end
    with_script("echo fine") do |script, _|
      Fingers::ActionRunner.failure(runner(main: script).run.not_nil!.wait).should be_nil
    end
  end

  it "opens paths in the home directory" do
    runner(main: ":open:", match: "~/x").expanded_match.to_s.should eq (Path.home / "x").to_s
    runner(main: ":open:", match: "/a/~x").expanded_match.to_s.should eq "/a/~x"
    runner(main: ":copy:", match: "~/x").expanded_match.to_s.should eq "~/x"
  end
end
