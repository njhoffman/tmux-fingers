module Fingers
  # Several patterns as one, in which each still means what it does alone
  module PatternJoin
    BACK_REFERENCE = /\\[1-9]/

    def self.join(patterns : Array(String)) : String
      renumber = patterns.any?(&.matches?(BACK_REFERENCE))
      groups = 0

      # in a group of its own, so that (?i) and the like end with the pattern
      patterns.map { |pattern|
        next "(?:#{pattern})" unless renumber

        count = Regex.new(pattern).capture_count
        own = "(?:#{shift(pattern, count, groups)})"
        groups += count
        own
      }.join('|')
    end

    # \1 counts the groups of the patterns before it too
    private def self.shift(pattern, count, by) : String
      pattern.gsub(/\\Q.*?(?:\\E|$)|\[\^?\]?(?:\\.|\[:\w+:\]|[^\]\\])*\]|\\([1-9]\d?)|\\./m) do |text, match|
        number = match[1]?.try(&.to_i)
        number && number <= count ? "\\g{#{number + by}}" : text
      end
    end
  end
end
