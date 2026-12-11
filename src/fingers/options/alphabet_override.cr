require "./base"

module Fingers::Options
  # The letters of hints, the easiest first, instead of a keyboard layout's
  class AlphabetOverride < Base
    alias Type = String
    DEFAULT = ""

    def valid?(raw_value : String) : Tuple(Bool, String)
      letters = raw_value.chars

      if letters.any? { |letter| !letter.ascii_lowercase? || letter.to_s.matches?(Fingers::DISALLOWED_CHARS) }
        { false, "Only lowercase letters, and not #{("a".."z").select(&.matches?(Fingers::DISALLOWED_CHARS)).join(", ")}" }
      elsif letters.uniq.size != letters.size || letters.size == 1
        { false, "Needs two letters or more, each of them once" }
      else
        { true, "ok" }
      end
    end
  end
end
