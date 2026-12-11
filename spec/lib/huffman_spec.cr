require "../spec_helper"
require "../../src/huffman"

expected_5 = [ "s", "d", "f", "aa", "as", ]
expected_50 = ["aaa", "aas", "aad", "aaf", "asa", "ass", "asd", "asf", "ada", "ads", "add", "adf", "afa", "afd", "aff", "saa", "sas", "sad", "saf", "ssa", "sss", "ssd", "ssf", "sda", "sds", "sdd", "sdf", "sfa", "afsa", "afss", "afsd", "afsf", "sfsa", "sfss", "sfsd", "sfsf", "sfda", "sfds", "sfdd", "sfdf", "sffa", "sffs", "sffd", "sfffa", "sfffs", "sfffd", "sffffa", "sffffs", "sffffd", "sfffff"]
alphabet_a = ["a", "s", "d", "f"]

describe Huffman do
  it "uses the easiest keys when they are enough" do
    Huffman.new.generate_hints(alphabet: alphabet_a, n: 2).should eq ["a", "s"]
  end

  it "should work for 5" do
    huffman = Huffman.new

    result = huffman.generate_hints(alphabet = alphabet_a, n = 5)
    result.should eq expected_5
  end

  it "should work for 50" do
    huffman = Huffman.new

    result = huffman.generate_hints(alphabet = alphabet_a, n = 50)
    result.should eq expected_50
  end

  it "gives each of any number of matches a hint of its own" do
    {2, 3, 9, 21}.each do |letters|
      alphabet = ("a".."z").first(letters).to_a
      {1, 2, 3, letters, letters + 1, 50, 173}.each do |n|
        hints = Huffman.new.generate_hints(alphabet, n)

        hints.size.should eq n
        hints.uniq.size.should eq n
        # one that starts another could be picked by mistake
        hints.each { |hint| hints.count(&.starts_with?(hint)).should eq 1 }
        hints.should eq hints.sort_by(&.size)
      end
    end
  end

  it "gives the same ones again" do
    2.times.map { Huffman.new.generate_hints(["a", "b", "c"], 20) }.uniq.size.should eq 1
  end
end
