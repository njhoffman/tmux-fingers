require "./box"
require "./constants"
require "./pattern_set"

module Fingers
  # The patterns with their state, and the letters that toggle them
  class PatternMenu
    LETTERS = ("a".."z").reject(&.match(DISALLOWED_CHARS)).to_a
    KEYS    = LETTERS.map { |letter| {letter, "main"} } + LETTERS.map { |letter| {letter, "shift"} }

    def initialize(@patterns : PatternSet, @temporary : Bool)
    end

    def name_for(letter : String, modifier : String) : String | Nil
      index = KEYS.index({letter, modifier})
      @patterns.all.keys[index]? if index
    end

    # The keys come first: a small pane cuts the list at the bottom
    def rows(note : String | Nil = nil) : Array(Tuple(String, String))
      result = [{"q, Esc", "back to the hints"}]

      if @temporary
        result << {"", "for this time only"}
      else
        result << {"Enter", note || "save for all sessions"}
        result << {"Backspace", "as saved"}
      end

      result + KEYS.zip?(@patterns.all.keys).compact_map do |(letter, modifier), name|
        next unless name
        key = modifier == "shift" ? letter.upcase : letter
        {key, "#{@patterns.on?(name) ? "[x]" : "[ ]"} #{name}"}
      end
    end

    def draw(width : Int32, height : Int32, note : String | Nil = nil) : String
      Box.draw(rows(note), width, height)
    end
  end
end
