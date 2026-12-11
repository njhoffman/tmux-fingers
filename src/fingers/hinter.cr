require "../huffman"
require "./config"
require "./match_formatter"
require "./types"
require "./char_width"
require "./hyperlinks"
require "./pane_colors"
require "./pattern_join"

module Fingers
  struct Target
    property text : String
    property hint : String
    property offset : Tuple(Int32, Int32)
    # line and column in a file, from the text after the match
    property place : Array(String)
    # characters it takes on the screen
    property size : Int32

    def initialize(@text, @hint, @offset, @place = [] of String, @size = 0)
    end
  end

  class Hinter
    @formatter : Formatter
    @patterns : Array(String)
    @alphabet : Array(String)
    @pattern : Regex | Nil
    @hints : Array(String) | Nil
    @n_matches : Int32 | Nil
    @reuse_hints : Bool
    @hint_position : String
    @exclude : Regex | Nil

    # "file:12:3", "file(12,3)" and Python's "file", line 12
    PLACE = /\A(?::(\d+)(?::(\d+))?|\((\d+)(?:,\s*(\d+))?\)|", line (\d+))/

    ERASE_TO_END = "\e[K"

    def initialize(
      input : Array(String),
      width : Int32,
      state : Fingers::State,
      output : Printer,
      patterns = Fingers.config.patterns,
      alphabet = Fingers.config.alphabet,
      huffman = Huffman.new,
      formatter = ::Fingers::MatchFormatter.new,
      reuse_hints = false,
      hint_position = Fingers.config.hint_position,
      @hyperlinks = {} of Int32 => Array(Hyperlinks::Link),
      exclude = Fingers.config.exclude.values,
      @colors : Array(Array(PaneColors::Run)) | Nil = nil,
      @styles = [] of Tuple(Regex, String),
    )
      @exclude = exclude.empty? ? nil : Regex.new(PatternJoin.join(exclude))
      @lines = input
      @width = width
      @target_by_hint = {} of String => Target
      @target_by_text = {} of String => Target
      @state = state
      @output = output
      @formatter = formatter
      @huffman = huffman
      @patterns = patterns.reject(&.empty?)
      @alphabet = alphabet
      @reuse_hints = reuse_hints
      @hint_position = hint_position
    end

    def run
      regenerate_hints!
      lines[0..-2].each_with_index { |line, index| process_line(line, index, "\n") }
      process_line(lines[-1], lines.size - 1, "")

      output.flush
    end

    def lookup(hint) : Target | Nil
      target_by_hint.fetch(hint) { nil }
    end

    def hint_starting_with?(letters) : Bool
      target_by_hint.each_key.any?(&.starts_with?(letters))
    end

    def change(@patterns : Array(String), @hyperlinks : Hash(Int32, Array(Hyperlinks::Link)))
      @patterns = @patterns.reject(&.empty?)
      @candidates = nil
      @pattern = nil
      @n_matches = nil
      @capture_indices = nil
    end

    def hint_for(text) : String | Nil
      target_by_hint.each_value.find { |target| target.text == text }.try(&.hint)
    end

    # private

    private getter :hints,
      :hints_by_text,
      :offsets_by_hint,
      :input,
      :lookup_table,
      :width,
      :state,
      :formatter,
      :huffman,
      :output,
      :patterns,
      :alphabet,
      :reuse_hints,
      :target_by_hint,
      :target_by_text

    def process_line(line, line_index, ending)
      result = expand_tabs(hint_line(line, line_index), tab_sizes_for(line))

      # The rest of the row is erased, not filled: how wide tmux draws some
      # emoji depends on its version, and a column too many scrolls the screen
      output.print(Fingers.config.backdrop_style + result + ERASE_TO_END + ending)
    end

    def pattern : Regex
      # with every pattern off, one that matches nothing
      @pattern ||= Regex.new(patterns.empty? ? "(?!)" : PatternJoin.join(patterns))
    end

    # Takes out the patterns that cannot cope with these lines (PCRE gives up on
    # some), and tells which
    def drop_failing_patterns : Array(String)
      failing = patterns.reject do |pattern|
        # with another, as alone PCRE knows sooner that some cannot match
        regex = Regex.new(PatternJoin.join([pattern, "\\b\\B"]))
        lines.each { |line| line.scan(regex) { } }
        true
      rescue Regex::Error
        false
      end

      change(patterns - failing, @hyperlinks)
      failing
    end

    def hints : Array(String)
      return @hints.as(Array(String)) if !@hints.nil?

      regenerate_hints!

      @hints.as(Array(String))
    end

    def regenerate_hints!
      @hints = huffman.generate_hints(alphabet: alphabet.clone, n: n_matches)
      @target_by_hint.clear
      @target_by_text.clear
    end

    # Something to hint: text is what is highlighted, or with an offset, the
    # part of it there; payload is what is copied
    record Candidate, start : Int32, text : String, payload : String, offset : Tuple(Int32, Int32) | Nil, place : Array(String) = [] of String do
      # Matches with the same one share a hint
      def key
        place.empty? ? payload : "#{payload}:#{place.join(':')}"
      end

      def finish
        start + text.size
      end

      # Only the part that is copied
      def captured
        return self unless o = offset

        Candidate.new(start + o[0], text[o[0], o[1]], payload, nil, place)
      end

      # columns there are for the hint
      def size
        (o = offset) ? o[1] : text.size
      end
    end

    # By line
    getter candidates : Array(Array(Candidate)) do
      lines.map_with_index { |line, index| candidates_in(line, index) }
    end

    def candidates_in(line, line_index) : Array(Candidate)
      links = @hyperlinks[line_index]? || [] of Hyperlinks::Link
      result = links.map { |link| Candidate.new(link.start, line[link.start, link.size], link.uri, nil) }

      line.scan(pattern) do |match|
        next if links.any? { |link| link.start < match.end(0) && match.begin(0) < link.finish }

        payload = captured_text_for_match(match)
        result << Candidate.new(match.begin(0), match[0], payload, relative_capture_offset_for_match(match, payload), place_after(line, match.end(0), payload))
      end

      result.sort_by!(&.start) unless links.empty?
      # what is around a captured group keeps its colors
      result.map!(&.captured) if @colors
      without_excluded(result, line)
    end

    # Where in the file a match is, when it looks like one
    private def place_after(line, finish, payload) : Array(String)
      return [] of String unless {':', '(', '"'}.includes?(line[finish]?)
      return [] of String unless payload.matches?(/\A[^:]*[[:alpha:]][^:]*\z/)

      line[finish..].match(PLACE).try(&.captures.compact) || [] of String
    end

    private def without_excluded(candidates, line)
      exclude = @exclude
      return candidates if exclude.nil? || candidates.empty?

      excluded = [] of Tuple(Int32, Int32)
      line.scan(exclude) { |match| excluded << {match.begin(0), match.end(0)} }
      candidates.reject { |candidate| excluded.any? { |(start, finish)| start < candidate.finish && candidate.start < finish } }
    end

    def hint_line(line, line_index) : String
      String.build do |io|
        last = 0
        candidates[line_index].each do |candidate|
          gap = line[last...candidate.start]
          formatted, steal = replace(candidate, line_index, gap)
          io << paint(line, line_index, last, candidate.start - steal) << formatted
          last = candidate.finish
        end
        io << paint(line, line_index, last, line.size)
      end
    end

    # Text that is not a match
    private def paint(line, line_index, start, finish) : String
      runs = @colors.try(&.[line_index]?)
      return line[start...finish] if runs.nil? || runs.empty?

      PaneColors.paint(line, start, finish, runs, ANSI_RESET + Fingers.config.backdrop_style)
    end

    # What to draw in the place of a candidate, and how many columns of the gap
    # before it that takes too.
    #
    # hint_position "before": the hint takes the columns just before the
    # captured text instead of covering its start, when those columns are free
    # (not part of an earlier match, no tab or wide character); otherwise it is
    # drawn over the start as with "left".
    def replace(candidate, line_index, gap) : Tuple(String, Int32)
      text = candidate.text
      offset = candidate.offset
      rel = offset ? offset[0] : 0
      hint = hint_for_text(candidate.key, candidate.size)

      # every hint left is longer than the highlighted text
      return {text, 0} if hint.nil?

      build_target(candidate, hint, {line_index, candidate.start + rel})

      if !state.input.empty? && !hint.starts_with?(state.input)
        return {@colors ? paint(lines[line_index], line_index, candidate.start, candidate.finish) : text, 0}
      end

      selected = state.selected_hints.includes?(hint)

      if @hint_position == "before"
        # Room inside the match, before its captured group, or else in the gap
        # before the match.
        room = rel > 0 ? text[0...rel] : gap
        if room.size >= hint.size && room[-hint.size..].each_char.all? { |c| c != '\t' && c.bytesize < 3 }
          formatted = formatter.format_before(hint: hint, highlight: text, selected: selected, offset: offset || {0, text.size}, typed: state.input.size, style: style_of(candidate, line_index))
          return {formatted, rel > 0 ? 0 : hint.size}
        end
      end

      {formatter.format(hint: hint, highlight: text, selected: selected, offset: offset, typed: state.input.size, style: style_of(candidate, line_index)), 0}
    end

    # A pattern can have its own highlight
    private def style_of(candidate, line_index) : String | Nil
      return if @styles.empty?

      line = lines[line_index]
      @styles.each do |regex, style|
        found = regex.match(line, candidate.start, options: Regex::MatchOptions::ANCHORED)
        return style if found && found.end == candidate.finish
      end

      nil
    end

    def captured_text_for_match(match)
      match["match"]? || match[0]
    end

    def hint_for_text(text, size) : String | Nil
      return pop_hint!(size) unless reuse_hints

      target = target_by_text[text]?

      if target.nil?
        return pop_hint!(size)
      end

      target.hint if target.hint.size <= size
    end

    # The longest hint left that fits in size columns
    def pop_hint!(size) : String | Nil
      raise "Too many matches" if hints.empty?

      index = hints.rindex { |hint| hint.size <= size }
      hints.delete_at(index) if index
    end

    def relative_capture_offset_for_match(match, captured_text)
      return nil unless match["match"]?

      match_start, match_end = {match.begin(0), match.end(0)}
      capture_start, capture_end = find_capture_offset(match).not_nil!
      {capture_start - match_start, captured_text.size}
    end

    def build_target(candidate, hint, offset)
      target = Target.new(candidate.payload, hint, offset, candidate.place, candidate.size)

      target_by_hint[hint] = target
      target_by_text[candidate.key] = target

      target
    end

    def find_capture_offset(match : Regex::MatchData) : Tuple(Int32, Int32) | Nil
      index = capture_indices.find { |i| match[i]? }

      return nil unless index

      {match.begin(index), match.end(index)}
    end

    getter capture_indices : Array(Int32) do
      pattern.name_table.compact_map { |k, v| v == "match" ? k : nil }
    end

    def n_matches : Int32
      return @n_matches.as(Int32) if !@n_matches.nil?

      if reuse_hints
        @n_matches = count_unique_matches
      else
        @n_matches = count_matches
      end
    end

    def count_unique_matches
      candidates.flat_map(&.map(&.key)).to_set.size
    end

    def count_matches
      candidates.sum(&.size)
    end

    # How many columns each tab takes
    def tab_sizes_for(line) : Array(Int32)
      sizes = [] of Int32
      return sizes unless line.includes?('\t')

      cells = 0
      CharWidth.each(line) do |char, taken|
        if char == '\t'
          # it stops at the end of the row
          taken = {8 - cells % 8, {width - 1 - cells, 0}.max}.min
          sizes << taken
        end
        cells = 0 if cells + taken > width
        cells += taken
      end

      sizes
    end

    def expand_tabs(line, sizes)
      return line if sizes.empty?

      line.gsub(/\t/) { (size = sizes.shift?) ? " " * size : "\t" }
    end

    private property lines : Array(String)
  end
end
