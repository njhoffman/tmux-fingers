require "./char_width"

module Fingers
  # A list of keys and what they do, drawn over the hints
  module Box
    FRAME = "\e[0m"
    KEY   = "\e[0;1;36m"

    # Escape sequences that draw it in the middle of a pane
    def self.draw(rows : Array(Tuple(String, String)), width : Int32, height : Int32) : String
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

    private def self.fit(text, columns)
      taken = 0
      kept = text.each_char.take_while { |char| (taken += CharWidth.of(char)) <= columns }.join
      kept + " " * (columns - CharWidth.of(kept))
    end
  end
end
