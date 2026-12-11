require "../spec_helper"
require "../../src/fingers/config"
require "../../src/fingers/pattern_join"
require "string_scanner"

def matches_for(pattern_name, input)
  pattern = Regex.new(::Fingers::BUILTIN_PATTERNS[pattern_name])
  input.scan(pattern).map { |m| m["match"]? || m[0] }
end

describe "builtin patterns" do
  describe "ip" do
    it "should match ip addresses" do
      input = "
      foo
        192.168.0.1
        127.0.0.1
        foofofo
      "
      matches_for("ip", input).should eq ["192.168.0.1", "127.0.0.1"]
    end
  end

  describe "uuid" do
    it "should match uuids" do
      input = "
      foo
      d6f4b4ac-4b78-4d79-96a1-eb9ab72f2c59
      7a8e24d1-5a81-4f5a-bc6a-9d7f9818a8c4
      e5c3dcf0-9b01-45c2-8327-6d9d4bb8a0c8
      2fa5c6e9-33f9-46b7-ba89-3f17b12e59e5
      b882bfc5-6b24-43a7-ae1e-8f9ea14eeff2
      bar
      "

      expected = ["d6f4b4ac-4b78-4d79-96a1-eb9ab72f2c59",
      "7a8e24d1-5a81-4f5a-bc6a-9d7f9818a8c4",
      "e5c3dcf0-9b01-45c2-8327-6d9d4bb8a0c8",
      "2fa5c6e9-33f9-46b7-ba89-3f17b12e59e5",
      "b882bfc5-6b24-43a7-ae1e-8f9ea14eeff2"]

      matches_for("uuid", input).should eq expected
    end
  end

  describe "sha" do
    it "should match shas" do
      input = "
      foo
      fc4fea27210bc0d85b74f40866e12890e3788134
      fc4fea2
      bar
      "

      expected = ["fc4fea27210bc0d85b74f40866e12890e3788134", "fc4fea2"]

      matches_for("sha", input).should eq expected
    end
  end

  describe "digit" do
    it "should match shas" do
      input = "
      foo
      12345
      67891011
      bar
      "

      expected = ["12345", "67891011"]

      matches_for("digit", input).should eq expected
    end
  end

  describe "url" do
    it "should match urls" do
      input = "
      foo
      https://geocities.com
      bar
      "

      expected = ["https://geocities.com"]

      matches_for("url", input).should eq expected
    end
  end

  describe "path" do
    it "should match paths" do
      input = "
      absolute paths /foo/bar/lol
      relative paths ./foo/bar/lol
      home paths ~/foo/bar/lol
      bar
      "

      expected = ["/foo/bar/lol", "./foo/bar/lol", "~/foo/bar/lol"]

      matches_for("path", input).should eq expected
    end
  end

  describe "hex" do
    it "should match hex numbers" do
      input = "
      hello 0xcafe
      0xcaca
      0xdeadbeef hehehe 0xCACA
      "

      expected = ["0xcafe", "0xcaca", "0xdeadbeef", "0xCACA"]

      matches_for("hex", input).should eq expected
    end
  end

  describe "git status" do
    it "should match relevant stuff in git status output" do
      input = "
Your branch is up to date with 'origin/crystal-rewrite'.

Changes to be committed:
  (use \"git restore --staged <file>...\" to unstage)
        deleted:    CHANGELOG.md
        new file:   wat

Changes not staged for commit:
  (use \"git add <file>...\" to update what will be committed)
  (use \"git restore <file>...\" to discard changes in working directory)
        modified:   Makefile
        modified:   spec/lib/patterns_spec.cr
        modified:   src/fingers/config.cr
      "

      expected = ["CHANGELOG.md", "wat", "Makefile", "spec/lib/patterns_spec.cr", "src/fingers/config.cr"]

      matches_for("git-status", input).should eq expected
    end
  end

  describe "git status branch" do
    it "should match branch in git status output" do
      input = "
Your branch is up to date with 'origin/crystal-rewrite'.

Changes to be committed:
  (use \"git restore --staged <file>...\" to unstage)
        deleted:    CHANGELOG.md
        new file:   wat

Changes not staged for commit:
  (use \"git add <file>...\" to update what will be committed)
  (use \"git restore <file>...\" to discard changes in working directory)
        modified:   Makefile
        modified:   spec/lib/patterns_spec.cr
        modified:   src/fingers/config.cr
      "

      expected = ["origin/crystal-rewrite"]

      matches_for("git-status-branch", input).should eq expected
    end
  end

  describe "git diff" do
    it "should match a/b paths in git diff" do
      input = "
  diff --git a/spec/lib/patterns_spec.cr b/spec/lib/patterns_spec.cr
  index 5281097..6c9c18e 100644
  --- a/spec/lib/patterns_spec.cr
  +++ b/spec/lib/patterns_spec.cr
  "
      expected = ["spec/lib/patterns_spec.cr", "spec/lib/patterns_spec.cr"]
      matches_for("diff", input).should eq expected
    end
  end

  describe "sentence punctuation" do
    it "stays out of paths" do
      matches_for("path", "see /tmp/mockup.png. Next /a/b.").should eq ["/tmp/mockup.png", "/a/b"]
    end

    it "keeps dots that belong to paths" do
      matches_for("path", "cd ../.. && ls ./a/.. /etc/rc.d/ ~/.vimrc").should eq ["../..", "./a/..", "/etc/rc.d/", "~/.vimrc"]
    end

    it "stays out of urls" do
      matches_for("url", "at https://a.com/b?c=d.e, or https://x.org.").should eq ["https://a.com/b?c=d.e", "https://x.org"]
    end
  end

  it "leaves out what surrounds a url" do
    {"<https://a.b/c>", "`https://a.b/c`", "(https://a.b/c)", "[x](https://a.b/c)", "**https://a.b/c**", "[https://a.b/c]"}.each do |text|
      matches_for("url", text).should eq ["https://a.b/c"]
    end
    matches_for("url", "(see https://en.wikipedia.org/wiki/A_(b))").should eq ["https://en.wikipedia.org/wiki/A_(b)"]
    matches_for("url", "http://[::1]:80/x s3://b/k postgres://u:p@h/db").should eq ["http://[::1]:80/x", "s3://b/k", "postgres://u:p@h/db"]
  end

  it "takes whole paths" do
    matches_for("path", "/usr/include/c++/13/new app/[id]/page.tsx [a]/b x%20y/z.txt").should eq ["/usr/include/c++/13/new", "app/[id]/page.tsx", "[a]/b", "x%20y/z.txt"]
    matches_for("path", "[/usr/bin] --prefix=/usr +/a/b a-b/c").should eq ["/usr/bin", "/usr", "/a/b", "a-b/c"]
  end

  it "finds shas only as words with a digit" do
    matches_for("sha", "feedback defaced facade1 abc1234..def5678 sha256:aabbccd1").should eq ["facade1", "abc1234", "def5678", "aabbccd1"]
  end

  it "finds addresses" do
    matches_for("ipv6", "fe80::1ff:fe23:4567:890a%eth0 ::1 2001:db8::/32 1:2:3:4:5:6:7:8").should eq ["fe80::1ff:fe23:4567:890a%eth0", "::1", "2001:db8::/32", "1:2:3:4:5:6:7:8"]
    matches_for("ipv6", "10:30:45 std::add face::bed a:1:2 00:1a:2b:3c:4d:5e :: 1:2").should be_empty
    matches_for("mac", "at 00:1a:2b:3c:4d:5e on").should eq ["00:1a:2b:3c:4d:5e"]
    matches_for("email", "Joe <joe.b+x@a-b.co.uk>, @scope/pkg x@y").should eq ["joe.b+x@a-b.co.uk"]
  end

  it "finds colors and capital uuids" do
    matches_for("color", "#fa8072 #FA8072cc #123 #fa80721").should eq ["#fa8072", "#FA8072cc"]
    matches_for("uuid", "A0EEBC99-9C0B-4EF8-BB6D-6BB9BD380A11").size.should eq 1
  end

  it "finds the new name of a renamed file" do
    matches_for("git-status", "  renamed:    a.cr -> b.cr").should eq ["b.cr"]
    matches_for("git-status", "  both modified:   x.cr").should eq ["x.cr"]
  end

  it "leaves out what follows a submodule" do
    matches_for("git-status", "  modified:   sub (new commits, modified content)").should eq ["sub"]
    matches_for("git-status", "  modified:   a (copy).txt").should eq ["a (copy).txt"]
  end

  it "finds the branch, however it compares" do
    {"is ahead of 'o/x' by 1 commit.", "is behind 'o/x' by 2 commits", "and 'o/x' have diverged,", "is up to date with 'o/x'."}.each do |text|
      matches_for("git-status-branch", "Your branch #{text}").should eq ["o/x"]
    end
  end

  it "finds kubernetes names, not words" do
    matches_for("kubernetes", "pod/nginx-1 deployment.apps/zoo service/a namespaces/b").should eq ["pod/nginx-1", "deployment.apps/zoo", "service/a", "namespaces/b"]
    matches_for("kubernetes", "node_modules eventually podcast secretary services deploymentxapps/a mypod/x").should be_empty
  end

  it "finds hosts with their port" do
    matches_for("host-port", "127.0.0.1:8080 localhost:3000 [::1]:80 a.cr:12 1.2.3.4").should eq ["127.0.0.1:8080", "localhost:3000", "[::1]:80"]
  end

  it "finds tickets, ARNs, versions and quoted paths" do
    matches_for("ticket", "ABC-123 (X1-9) UTF-8 SHA-256 ABC-12-3 aABC-1").should eq ["ABC-123", "X1-9"]
    matches_for("arn", "see arn:aws:s3:::my-bucket/a.txt, arn:aws:iam::12:role/x.").should eq ["arn:aws:s3:::my-bucket/a.txt", "arn:aws:iam::12:role/x"]
    matches_for("package", "foo@1.2.3 @a/b@v2.0.0-rc.1 joe@example.com").should eq ["foo@1.2.3", "@a/b@v2.0.0-rc.1"]
    matches_for("quoted-path", %q(in "/home/me/my file.txt", '~/a b/c' and '/a' or '/b' "no /path here")).should eq ["/home/me/my file.txt", "~/a b/c"]
  end

  it "takes no time for long lines" do
    pattern = Regex.new(Fingers::PatternJoin.join(Fingers::BUILTIN_PATTERNS.values.reject(&.empty?)))
    {"-" * 20_000, "a-" * 10_000, "abcdefgh" * 2_000, "a@" * 10_000, "\"/" * 10_000, "'/a b " * 3_000, "A1" * 10_000, "1.1." * 5_000}.each do |line|
      Time.measure { line.scan(pattern) }.should be < 200.milliseconds
    end
  end
end
