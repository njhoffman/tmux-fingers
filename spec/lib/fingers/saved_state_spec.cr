require "spec"
require "../../../src/fingers/saved_state"

describe Fingers::SavedState do
  it "keeps the keys it has to put back" do
    saved = Fingers::SavedState.new("1", "$0", "C-a", nil, nil)

    saved.prefix.should eq "C-a"
    saved.prefix2.should be_nil
  end

  it "reads what tmux 3.1 shows for no key" do
    Fingers::SavedState.new("1", "$0", "C-a", "Invalid#1fff00000000", nil).prefix2.should eq "None"
  end
end
