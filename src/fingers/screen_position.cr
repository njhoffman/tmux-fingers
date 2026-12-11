require "./char_width"

module Fingers
  # Where a place in a pane's joined lines (capture-pane -J) is on the screen
  module ScreenPosition
    # line and column are indices into lines; the result is a screen row and the
    # number of characters before the place in that row
    def self.locate(lines : Array(String), line : Int32, column : Int32, width : Int32) : Tuple(Int32, Int32)
      rows = lines[0...line].sum { |text| walk(text, width)[0] + 1 }
      row, characters, cells = walk(lines[line][0...column], width)

      # the row is full: what comes next is on the following one
      return {rows + row + 1, 0} if cells >= width && column < lines[line].size

      {rows + row, characters}
    end

    # How many rows of the screen a joined line takes
    def self.rows(line : String, width : Int32) : Int32
      walk(line, width)[0] + 1
    end

    # Row, characters and cells taken in that row after printing text
    private def self.walk(text : String, width : Int32) : Tuple(Int32, Int32, Int32)
      row = characters = cells = 0

      text.each_char do |char|
        taken = char == '\t' ? 8 - cells % 8 : CharWidth.of(char)
        if cells + taken > width
          row += 1
          characters = cells = 0
        end
        cells += taken
        characters += 1
      end

      {row, characters, cells}
    end
  end
end
