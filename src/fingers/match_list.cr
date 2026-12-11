require "./screen_position"

module Fingers
  # The matches in the lines of a pane, with where they are and whose they are
  class MatchList
    # up: rows above the bottom of the pane; lines_up: above the last one with
    # text; column: characters before it in its row
    record Match, up : Int32, lines_up : Int32, pattern : String, column : Int32, text : String do
      def to_s(io)
        {up, column, text.size, lines_up, pattern, text.gsub('\t', ' ')}.join(io, '\t')
      end
    end

    @regexes : Array(Tuple(String, Regex))

    # lines: joined, as capture-pane -J prints them; patterns by name
    def initialize(@lines : Array(String), patterns : Hash(String, String), @width : Int32)
      @regexes = patterns.map { |name, pattern| {name, Regex.new(pattern)} }
      @pattern = patterns.empty? ? /(?!)/ : Regex.new("(#{patterns.values.join('|')})")
    end

    # The lowest in the pane first
    def matches : Array(Match)
      result = [] of Match
      below = 0
      blank = nil

      @lines.reverse_each do |line|
        rows = ScreenPosition.rows(line, @width)
        blank ||= below unless line.blank?

        on_line(line).reverse_each do |name, text, start|
          row, column = ScreenPosition.locate([line], 0, start, @width)
          up = below + rows - 1 - row
          result << Match.new(up, up - (blank || 0), name, column, text)
        end

        below += rows
      end

      result
    end

    # Name, text and place of each match
    private def on_line(line) : Array(Tuple(String, String, Int32))
      result = [] of Tuple(String, String, Int32)

      line.scan(@pattern) do |found|
        @regexes.each do |name, regex|
          match = regex.match(line, found.begin, options: Regex::MatchOptions::ANCHORED)
          next unless match

          group = regex.name_table.find { |index, group_name| group_name == "match" && match[index]? }.try(&.first) || 0
          result << {name, match[group], match.begin(group)} unless match[group].empty?
          break
        end
      end

      result
    end
  end
end
