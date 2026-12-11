require "../../fakes"

private def drawn(box)
  box.scan(/\e\[(\d+);(\d+)H([^H]*?)(?=\e\[\d+;\d+H|\z)/).map { |m| {m[1].to_i, m[2].to_i, m[3].gsub(/\e\[[0-9;]*m/, "")} }
end

describe Fingers::Box do
  rows = [{"a", "one"}, {"Shift+b", "two"}]

  it "is in the middle, with lines of one width" do
    lines = drawn(Fingers::Box.draw(rows, 40, 10))

    lines.map(&.[0]).should eq [4, 5, 6, 7]
    lines.map(&.[1]).uniq.size.should eq 1
    lines.map { |line| Fingers::CharWidth.of(line[2]) }.uniq.size.should eq 1
    lines[1][2].should eq "│ a        one │"
  end

  it "keeps its width with wide characters" do
    lines = drawn(Fingers::Box.draw([{"a", "日本"}, {"日", "abcd"}, {"c", "é"}], 40, 10))
    lines.map { |line| Fingers::CharWidth.of(line[2]) }.uniq.size.should eq 1
  end

  it "cuts what does not fit" do
    drawn(Fingers::Box.draw(rows * 20, 40, 6)).size.should eq 6
    drawn(Fingers::Box.draw([{"a", "long " * 20}], 20, 10)).each { |line| (line[1] - 1 + Fingers::CharWidth.of(line[2])).should be <= 20 }
  end

  it "is not drawn where there is no room" do
    Fingers::Box.draw(rows, 8, 10).should eq ""
    Fingers::Box.draw(rows, 40, 2).should eq ""
  end
end
