require "./char_width"
require "./config"
require "./types"

module Fingers
  class MatchFormatter < Fingers::Formatter
    def initialize(
      hint_style : String = Fingers.config.hint_style,
      highlight_style : String = Fingers.config.highlight_style,
      selected_hint_style : String = Fingers.config.selected_hint_style,
      selected_highlight_style : String = Fingers.config.selected_highlight_style,
      backdrop_style : String = Fingers.config.backdrop_style,
      hint_position : String = Fingers.config.hint_position,
      reset_sequence : String = Fingers::ANSI_RESET
    )
      @hint_style = hint_style
      @highlight_style = highlight_style
      @selected_hint_style = selected_hint_style
      @selected_highlight_style = selected_highlight_style
      @backdrop_style = backdrop_style
      @hint_position = hint_position
      @reset_sequence = reset_sequence
    end

    def format(hint : String, highlight : String, selected : Bool, offset : Tuple(Int32, Int32) | Nil, typed : Int32 = 0, style : String | Nil = nil)
      reset_sequence + before_offset(offset, highlight) +
        format_offset(selected, hint, typed, within_offset(offset, highlight), style) +
        after_offset(offset, highlight) + backdrop_style
    end

    def format_before(hint : String, highlight : String, selected : Bool, offset : Tuple(Int32, Int32), typed : Int32 = 0, style : String | Nil = nil)
      start, length = offset
      hint_pair = styled_hint(selected, hint, typed)
      highlight_pair = (selected ? selected_highlight_style : style || highlight_style) + highlight[start, length]
      # With a captured group, the hint takes the end of the text before it.
      before = start > 0 ? backdrop_style + highlight[0, start - hint.size] : ""
      reset_sequence + before + hint_pair + reset_sequence + highlight_pair + reset_sequence +
        backdrop_style + highlight[(start + length)..] + backdrop_style
    end

    private getter :hint_style, :highlight_style, :selected_hint_style, :selected_highlight_style, :hint_position, :reset_sequence, :backdrop_style

    private def before_offset(offset, highlight)
      return "" if offset.nil? || offset[0] == 0
      start, _ = offset
      backdrop_style + highlight[0..(start - 1)]
    end

    private def within_offset(offset, highlight)
      return highlight if offset.nil?
      start, length = offset
      highlight[start..(start + length - 1)]
    end

    private def after_offset(offset, highlight)
      return "" if offset.nil?
      start, length = offset
      backdrop_style + highlight[(start + length)..]
    end

    # the letters typed so far stand back
    private def styled_hint(selected, hint, typed)
      style = selected ? selected_hint_style : hint_style
      return style + hint if typed == 0

      "\e[2m" + hint[0, typed] + reset_sequence + style + hint[typed..]
    end

    private def format_offset(selected, hint, typed, highlight, style)
      chopped_highlight = chop_highlight(hint, highlight)

      hint_pair = styled_hint(selected, hint, typed)
      highlight_pair = (selected ? selected_highlight_style : style || highlight_style) + chopped_highlight

      if hint_position == "right"
        reset_sequence + highlight_pair + reset_sequence + hint_pair + reset_sequence
      else
        reset_sequence + hint_pair + reset_sequence + highlight_pair + reset_sequence
      end
    end

    private def chop_highlight(hint, highlight)
      if hint_position == "right"
        CharWidth.drop_last(highlight, hint.size)
      else
        CharWidth.drop_first(highlight, hint.size)
      end
    end
  end
end
