require "./box"

module Fingers
  # The keys of fingers mode that are not hints, drawn over the hints
  class Help
    DESCRIPTIONS = {
      ":copy:"      => "copy",
      ":copy-line:" => "copy the whole line",
      ":open:"      => "copy and open",
      ":paste:"     => "copy and paste",
      ":jump:"      => "copy and jump to it",
      ":select:"    => "select it in copy mode",
    }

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
        result << {"Enter", "finish those as one, with no spaces"}
      end

      result << {"Backspace", "take back a letter"}
      result << {",", "turn patterns on and off"}
      result.concat(@other_keys)
      result << {"q, Esc, Ctrl+c", "leave"}
      result << {"?", "this list, any key closes it"}
      result
    end

    def draw(width : Int32, height : Int32) : String
      Box.draw(rows, width, height)
    end
  end
end
