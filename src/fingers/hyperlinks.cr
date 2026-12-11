module Fingers
  # The links (OSC 8) in what capture-pane -e prints: text that has a URL which
  # is not on the screen
  module Hyperlinks
    # start and size: of the text, in characters
    record Link, start : Int32, size : Int32, uri : String do
      def finish
        start + size
      end
    end

    ESCAPE = /\e\](?<osc>[^\a\e]*)(?:\a|\e\\)|\e\[[0-9;:?]*[ -\/]*[@-~]|[\x0e\x0f]/

    # What the alternate character set draws for letters
    LETTERS = "`afgjklmnopqrstuvwxyz{|}~"
    SYMBOLS = "◆▒°±┘┐┌└┼⎺⎻─⎼⎽├┤┴┬│≤≥π≠£·"

    # The line as plain text, and its links by the number of their line. A link
    # that tmux wraps over rows is only known by its part in the first one.
    def self.parse(captured : String) : Tuple(Array(String), Hash(Int32, Array(Link)))
      links = {} of Int32 => Array(Link)
      uri = ""
      drawing = false

      lines = captured.split("\n").map_with_index do |line, index|
        next line unless drawing || line.includes?('\e') || line.includes?('\u000e') || line.includes?('\u000f')

        text = String::Builder.new
        size = last = start = 0
        uri = ""

        line.scan(ESCAPE) do |escape|
          piece = line[last...escape.begin]
          piece = piece.tr(LETTERS, SYMBOLS) if drawing
          drawing = escape[0] == "\u000e" if escape[0] == "\u000e" || escape[0] == "\u000f"
          text << piece
          size += piece.size
          last = escape.end

          next unless (osc = escape["osc"]?) && osc.starts_with?("8;")
          add(links, index, start, size, uri)
          uri = osc.split(';', 3)[2]? || ""
          start = size
        end

        piece = line[last..]
        piece = piece.tr(LETTERS, SYMBOLS) if drawing
        text << piece
        add(links, index, start, size + piece.size, uri)

        text.to_s
      end

      {lines, links}
    end

    private def self.add(links, index, start, finish, uri)
      return if uri.empty? || finish <= start
      return if uri.each_char.any? { |char| char.whitespace? || char.control? }

      on_line = (links[index] ||= [] of Link)

      if (previous = on_line.last?) && previous.uri == uri && previous.finish == start
        on_line[-1] = Link.new(previous.start, finish - previous.start, uri)
      else
        on_line << Link.new(start, finish - start, uri)
      end
    end
  end
end
