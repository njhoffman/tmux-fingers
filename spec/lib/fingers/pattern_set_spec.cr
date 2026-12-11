require "../../spec_helper"
require "../../../src/fingers/pattern_set"
require "../../../src/fingers/pattern_menu"

describe Fingers::PatternSet do
  all = {"ip" => "a", "sha" => "b", "url" => "c"}

  after_each { File.delete?(Fingers::PatternSet::SAVED_PATH) }

  it "has every pattern on to begin with" do
    Fingers::PatternSet.new(all).active.should eq ["a", "b", "c"]
  end

  it "turns patterns off and on, for the session" do
    set = Fingers::PatternSet.new(all)
    set.toggle("sha")
    set.active.should eq ["a", "c"]

    Fingers::PatternSet.new(all, set.option_value).active.should eq ["a", "c"]
    Fingers::PatternSet.new(all).active.should eq ["a", "b", "c"]

    set.toggle("sha")
    set.active.should eq ["a", "b", "c"]
  end

  it "saves, and a session can have all of them on again" do
    set = Fingers::PatternSet.new(all, "=ip,url")
    set.save
    Fingers::PatternSet.new(all).active.should eq ["b"]
    Fingers::PatternSet.new(all, "=").active.should eq ["a", "b", "c"]

    set.toggle("sha")
    set.restore_saved
    set.active.should eq ["b"]
  end

  it "keeps the names of patterns that are not there" do
    Fingers::PatternSet.new(all, "=gone").active.should eq ["a", "b", "c"]
  end
end

describe Fingers::PatternMenu do
  it "gives each pattern a letter that can be typed" do
    names = (1..25).map { |i| {"p#{i}", "x"} }.to_h
    menu = Fingers::PatternMenu.new(Fingers::PatternSet.new(names, "=p2"), false)

    menu.rows.should contain({"a", "[x] p1"})
    menu.rows.should contain({"b", "[ ] p2"})
    menu.rows.should contain({"A", "[x] p22"})
    menu.name_for("a", "shift").should eq "p22"
    menu.name_for("z", "shift").should be_nil
    menu.name_for("a", "ctrl").should be_nil
  end
end
