require "file_utils"
require "../../spec_helper"
require "../../../src/fingers/file_names"

private def names_in(directory, text)
  pattern = Fingers::FileNames.pattern(directory, text)
  pattern.empty? ? [] of String : text.scan(Regex.new(pattern)).map(&.[0])
end

describe Fingers::FileNames do
  directory = File.tempname
  before_all do
    Dir.mkdir(directory)
    {"README.md", "a.c", "a.cr", ".gitignore", "src", "Makefile", "with space.md"}.each { |name| File.touch(Path[directory] / name) }
  end
  after_all { FileUtils.rm_rf(directory) }

  it "finds the files that are there" do
    names_in(directory, "README.md a.cr, (a.c) .gitignore other.md src Makefile").should eq ["README.md", "a.cr", "a.c", ".gitignore", "Makefile"]
  end

  it "finds no parts of names and paths" do
    names_in(directory, "xREADME.md /tmp/README.md README.md.bak ba.c a.c/d").should be_empty
  end

  it "ends with a sentence" do
    names_in(directory, "See README.md. And a.cr:12").should eq ["README.md", "a.cr"]
  end

  it "finds nothing in no directory" do
    Fingers::FileNames.pattern("/nowhere/at/all", "README.md").should eq ""
  end
end
