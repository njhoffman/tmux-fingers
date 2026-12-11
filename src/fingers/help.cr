require "./char_width"

module Fingers
  # The keys of fingers mode that are not hints, drawn over the hints
  class Help
    DESCRIPTIONS = {
      ":copy:"      => "copy",
      ":copy-line:" => "copy the whole line",
      ":open:"      => "copy and open",
      ":paste:"     => "copy and paste",
      ":jump:"      => "copy and jump to it",
    }

    FRAME = "\e[0m"
    KEY   = "\e[0;1;36m"

    # actions: what main, shift, ctrl and alt do with a hint; other_keys: the
    # user's own bindings in the fingers table
    def initialize(@mode : String, @actions : Hash(String, String), @other_keys : Array(Tuple(String, String)))
    end

    def rows : Array(Tuple(String, String))
      result = [] of Tuple(String, String)

      if @mode == "jump"
        result << {"hint", "jump to the match"}
      else
        {"hint" => "main", "Shift+hint" => "shift", "Ctrl+hint" => "ctrl", "Alt+hint" => "alt"}.each do |key, modifier|
          action = @actions[modifier]?
          next if action.nil? || action.empty?
          result << {key, DESCRIPTIONS[action]? || "copy, then #{Path[action.split.first].basename}"}
        end
        result << {"Tab", "pick several, Tab again to finish"}
      end

      result << {"Backspace", "take back a letter"}
      result.concat(@other_keys)
      result << {"q, Esc, Ctrl+c", "leave"}
      result << {"?", "this list, any key closes it"}
      result
    end

    # Escape sequences that draw the box in the middle of a pane
    def draw(width : Int32, height : Int32) : String
      keys = rows.max_of { |key, _| CharWidth.of(key) }
      lines = rows.map { |key, text| {key + " " * (keys - CharWidth.of(key)), text} }
      inner = {lines.max_of { |key, text| CharWidth.of(key) + 2 + CharWidth.of(text) } + 2, width - 2}.min
      return "" if inner < keys + 4 || height < 3

      lines = lines.first(height - 2)
      left = (width - inner - 2) // 2 + 1
      top = (height - lines.size - 2) // 2 + 1

      String.build do |io|
        io << "\e[#{top};#{left}H" << FRAME << "┌" << "─" * inner << "┐"
        lines.each_with_index do |(key, text), index|
          text = fit(text, inner - keys - 4)
          io << "\e[#{top + index + 1};#{left}H" << FRAME << "│ " << KEY << key << FRAME << "  " << text << " │"
        end
        io << "\e[#{top + lines.size + 1};#{left}H" << "└" << "─" * inner << "┘"
      end
    end

    private def fit(text, columns)
      taken = 0
      kept = text.each_char.take_while { |char| (taken += CharWidth.of(char)) <= columns }.join
      kept + " " * (columns - CharWidth.of(kept))
    end
  end
end
