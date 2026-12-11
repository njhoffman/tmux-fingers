module Fingers
  # The built-in pattern "file": names of files in the pane's directory, which
  # have no slash to be known by
  module FileNames
    # A name without a dot would hint many a plain word
    NAME = /\A[^\/\s]+\.[^.\/\s]+\z|\A\.[\w.-]+\z|\A(?:(?:GNU)?[Mm]akefile|[Jj]ustfile|Dockerfile|Containerfile|LICENSE|README|CHANGELOG|CODEOWNERS|Gemfile|Rakefile|Brewfile|Procfile|Vagrantfile|Jenkinsfile|PKGBUILD|VERSION)\z/

    # Of a huge directory, as many as take no time to look at
    MOST = 5000

    # Empty when none is in the text
    def self.pattern(directory : String, text : String) : String
      names = [] of String

      Dir.open(directory) do |dir|
        dir.each_child.first(MOST).each do |name|
          names << name if text.includes?(name) && name.valid_encoding? && name.matches?(NAME)
        end
      end

      return "" if names.empty?

      # the longest first, as a name can start with another
      alternatives = names.sort_by! { |name| -name.size }.map { |name| Regex.escape(name) }
      "(?<![\\w.\\/~-])(?:#{alternatives.join('|')})(?![\\w\\/~-]|\\.\\w)"
    rescue File::Error
      ""
    end
  end
end
