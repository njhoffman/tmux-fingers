module Fingers
  # Moving around a pane in copy mode
  module CopyMode
    # line: row of the pane, column: characters before the place in that row
    def self.move(pane_id : String, line : Int32, column : Int32)
      send(pane_id, "top-line")
      send(pane_id, "-N", line.to_s, "cursor-down") if line > 0

      # cursor-down sticks to the end of the line when it starts at one, as on
      # an empty top line, so move from wherever it landed. copy_cursor_x counts
      # cells, while cursor-left and cursor-right move by characters.
      # (from davidsierradz/tmux-fingers 5aa85f65)
      current = query(pane_id, "\#{copy_cursor_x}").to_i? || 0
      current = query(pane_id, "\#{=#{current}:copy_cursor_line}").size if current > 0

      if column > current
        send(pane_id, "-N", (column - current).to_s, "cursor-right")
      elsif column < current
        send(pane_id, "-N", (current - column).to_s, "cursor-left")
      end
    end

    # Scrolls to a match and selects it. up: rows above the bottom of the pane.
    def self.show(pane_id : String, up : Int32, column : Int32, length : Int32)
      tmux("copy-mode", "-t", pane_id)
      height, history = query(pane_id, "\#{pane_height} \#{history_size}").split(" ").map(&.to_i)

      # in the middle when it is not on the last screen
      scroll = up < height ? 0 : {up - height // 2, history}.min

      send(pane_id, "clear-selection")
      send(pane_id, "goto-line", scroll.to_s)
      select_text(pane_id, height - 1 - (up - scroll), column, length)
    end

    # A pane in copy mode; length: characters
    def self.select_text(pane_id : String, line : Int32, column : Int32, length : Int32)
      move(pane_id, line, column)
      send(pane_id, "begin-selection")

      steps = query(pane_id, "\#{mode-keys}") == "vi" ? length - 1 : length
      send(pane_id, "-N", steps.to_s, "cursor-right") if steps > 0
    end

    private def self.send(pane_id, *args)
      # -N goes before -X
      count = args[0] == "-N" ? args.to_a.first(2) : [] of String
      tmux(*{"send-keys", "-t", pane_id}, args: count + ["-X"] + args.to_a.skip(count.size))
    end

    private def self.query(pane_id, format) : String
      output = IO::Memory.new
      Process.run("tmux", ["display-message", "-p", "-t", pane_id, format], output: output)
      output.to_s.chomp
    end

    private def self.tmux(*command, args = [] of String)
      Process.run("tmux", command.to_a + args)
    end
  end
end
