require "./config"
require "./hyperlinks"
require "./pattern_join"
require "./pattern_set"
require "./screen_position"

module Fingers
  # The matches in the lines of a pane, with where they are and whose they are
  class MatchList
    # up: rows above the bottom of the pane; lines_up: above the last one with
    # text; column: characters before it in its row; size: characters it takes
    record Match, up : Int32, lines_up : Int32, pattern : String, column : Int32, size : Int32, text : String do
      def to_s(io)
        {up, column, size, lines_up, pattern, text.gsub('\t', ' ')}.join(io, '\t')
      end
    end

    @regexes : Array(Tuple(String, Regex))
    @patterns : Hash(String, String)
    @excluded : Array(String)

    # lines: joined, as capture-pane -J prints them; patterns by name
    def initialize(@lines : Array(String), patterns : Hash(String, String), @width : Int32, @links = {} of Int32 => Array(Hyperlinks::Link), exclude = Fingers.config.exclude.values)
      @patterns = patterns
      @excluded = exclude.as(Array(String))
      @exclude = exclude.empty? ? /(?!)/ : Regex.new(PatternJoin.join(exclude))
      @regexes = patterns.map { |name, pattern| {name, Regex.new(pattern)} }
      @pattern = patterns.empty? ? /(?!)/ : Regex.new(PatternJoin.join(patterns.values))
    end

    # The list without the patterns that PCRE gives up on in these lines, and
    # which those are
    def without_failing : Tuple(MatchList, Array(String))
      failing = PatternJoin.failing(@patterns.values + @excluded, @lines)
      {MatchList.new(@lines, @patterns.reject { |_, pattern| failing.includes?(pattern) }, @width, @links, @excluded - failing), failing}
    end

    # The lowest in the pane first
    def matches : Array(Match)
      result = [] of Match
      below = 0
      blank = nil

      (@lines.size - 1).downto(0) do |index|
        line = @lines[index]
        rows = ScreenPosition.rows(line, @width)
        blank ||= below unless line.blank?

        on_line(line, @links[index]? || [] of Hyperlinks::Link).reverse_each do |name, text, start, size|
          row, column = ScreenPosition.locate([line], 0, start, @width)
          up = below + rows - 1 - row
          result << Match.new(up, up - (blank || 0), name, column, size, text)
        end

        below += rows
      end

      result
    end

    # The name of the pattern of the match that starts there
    def pattern_at(line : Int32, column : Int32) : String | Nil
      on_line(@lines[line], @links[line]? || [] of Hyperlinks::Link).find { |_, _, start, _| start == column }.try(&.first)
    end

    # Name, text, place and size of each match
    private def on_line(line, links) : Array(Tuple(String, String, Int32, Int32))
      result = links.map { |link| {PatternSet::HYPERLINK, link.uri, link.start, link.size} }

      excluded = [] of Tuple(Int32, Int32)
      line.scan(@exclude) { |found| excluded << {found.begin, found.end} }

      line.scan(@pattern) do |found|
        next if excluded.any? { |(start, finish)| start < found.end && found.begin < finish }
        next if links.any? { |link| link.start < found.end && found.begin < link.finish }

        @regexes.each do |name, regex|
          match = regex.match(line, found.begin, options: Regex::MatchOptions::ANCHORED)
          next unless match

          group = regex.name_table.find { |index, group_name| group_name == "match" && match[index]? }.try(&.first) || 0
          result << {name, match[group], match.begin(group), match[group].size} unless match[group].empty?
          break
        end
      end

      links.empty? ? result : result.sort_by!(&.[2])
    end
  end
end
