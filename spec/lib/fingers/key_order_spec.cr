require "../../spec_helper"

describe Fingers::KeyOrder do
  it "takes keys in the order they were typed" do
    order = Fingers::KeyOrder.new
    order.add("b\t2").should be_empty
    order.add("d\t4").should be_empty
    order.waiting?.should be_true
    order.add("a\t1").should eq ["a", "b"]
    order.add("c\t3").should eq ["c", "d"]
    order.waiting?.should be_false
  end

  it "takes what has no number at once" do
    order = Fingers::KeyOrder.new
    order.add("b\t2")
    order.add("quit").should eq ["quit"]
  end

  it "goes on without a key that never comes" do
    order = Fingers::KeyOrder.new
    order.add("c\t3")
    order.add("b\t2")
    order.give_up.should eq ["b", "c"]
    order.add("a\t1").should eq ["a"]
    order.add("d\t4").should eq ["d"]
  end
end
