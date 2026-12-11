require "../../fakes"

private def saved(prefix = nil, prefix2 = nil, key_table = nil, start = "100")
  Fingers::SavedState.new(start, "$1", prefix, prefix2, key_table)
end

# No process has this one
private DEAD = 2_i64 ** 30

describe Fingers::SavedState do
  after_each { File.delete?(Fingers::SavedState::PATH) }

  it "keeps the keys it has to put back" do
    saved("C-a").prefix.should eq "C-a"
    saved("C-a").prefix2.should be_nil
  end

  it "reads what tmux 3.1 shows for no key" do
    saved("C-a", "Invalid#1fff00000000").prefix2.should eq "None"
  end

  it "is kept in a file until it is deleted" do
    state = saved("C-a", key_table: "other")
    state.target_pane = "%1"
    state.save

    Fingers::SavedState.load.not_nil!.to_json.should eq state.to_json
    state.delete
    Fingers::SavedState.load.should be_nil
    state.delete
  end

  it "does without a file it cannot read" do
    {"", "{", "{}", %({"pid":1,"server_start":"1"})}.each do |content|
      File.write(Fingers::SavedState::PATH, content)
      Fingers::SavedState.load.should be_nil
    end
  end

  it "knows whether its process runs" do
    state = saved
    state.running?.should be_true
    state.pid = DEAD
    state.running?.should be_false
  end

  describe "putting keys back" do
    it "unsets what the session did not have" do
      tmux = FakeTmux.new
      saved.restore_keys(tmux)
      tmux.commands.should eq [%q(set-option -u -t '$1' key-table \; set-option -u -t '$1' prefix \; set-option -u -t '$1' prefix2 \; switch-client -T root)]
    end

    it "sets what it had" do
      tmux = FakeTmux.new
      saved("C-a", "None", "mine").restore_keys(tmux)
      tmux.commands.should eq [%q(set-option -t '$1' key-table mine \; set-option -t '$1' prefix C-a \; set-option -t '$1' prefix2 None \; switch-client -T mine)]
    end
  end

  describe "putting panes back" do
    it "has nothing to do before there is one" do
      tmux = FakeTmux.new
      saved.restore_panes(tmux)
      tmux.commands.should be_empty
    end

    it "only kills one that was not swapped" do
      tmux = FakeTmux.new
      state = saved
      state.fingers_pane = "%9"
      state.restore_panes(tmux)
      tmux.commands.should eq ["kill-pane -t %9"]
    end

    it "swaps them, and kills it all the same when the other is gone" do
      tmux = FakeTmux.new
      state = saved
      state.fingers_pane = "%9"
      state.target_pane = "%1"
      state.restore_panes(tmux)
      tmux.commands.should eq [%q(swap-pane -d -s %9 -t %1 -Z \; kill-pane -t %9 || tmux kill-pane -t %9)]
    end
  end

  describe "cleaning up after one that was killed" do
    left_behind = ->do
      state = saved
      state.pid = DEAD
      state.fingers_pane = "%9"
      state.save
    end

    it "puts everything back" do
      left_behind.call
      tmux = FakeTmux.new
      tmux.answers[/start_time/] = "100\n"

      Fingers::SavedState.recover(tmux).should be_true
      tmux.commands.join("\n").should match(/kill-pane.*switch-client/m)
      Fingers::SavedState.load.should be_nil
    end

    it "leaves another server's panes alone" do
      left_behind.call
      tmux = FakeTmux.new
      tmux.answers[/start_time/] = "200\n"

      Fingers::SavedState.recover(tmux).should be_false
      tmux.commands.join.should_not contain("kill-pane")
      Fingers::SavedState.load.should be_nil
    end

    it "leaves one that runs alone" do
      saved.save
      tmux = FakeTmux.new

      Fingers::SavedState.recover(tmux).should be_false
      tmux.commands.should be_empty
      Fingers::SavedState.load.should_not be_nil
    end

    it "has nothing to do when there is none" do
      Fingers::SavedState.recover(FakeTmux.new).should be_false
    end
  end
end
