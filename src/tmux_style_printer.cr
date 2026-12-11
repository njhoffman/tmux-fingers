class TmuxStylePrinter

  class InvalidFormat < Exception
  end

  STYLE_SEPARATOR = /[ ,]+/

  COLOR_MAP = {
    black:   0,
    red:     1,
    green:   2,
    yellow:  3,
    blue:    4,
    magenta: 5,
    cyan:    6,
    white:   7,
    brightblack:   8,
    brightred:     9,
    brightgreen:   10,
    brightyellow:  11,
    brightblue:    12,
    brightmagenta: 13,
    brightcyan:    14,
    brightwhite:   15,
  }

  LAYER_CODE = {
    "bg" => 48,
    "fg" => 38,
    "us" => 58,
  }

  STYLE_MAP = {
    "bright"     => "\e[1m",
    "bold"       => "\e[1m",
    "dim"        => "\e[2m",
    "underscore" => "\e[4m",
    "reverse"    => "\e[7m",
    "italics"    => "\e[3m",
    "blink"         => "\e[5m",
    "hidden"        => "\e[8m",
    "strikethrough" => "\e[9m",
    "overline"      => "\e[53m",
    "double-underscore" => "\e[4:2m",
    "curly-underscore"  => "\e[4:3m",
    "dotted-underscore" => "\e[4:4m",
    "dashed-underscore" => "\e[4:5m",
  }

  @applied_styles : Hash(String, String)

  def initialize
    @applied_styles = {} of String => String
  end

  def print(input, reset_styles_after = false)
    @applied_styles = {} of String => String

    output = ""

    input.split(STYLE_SEPARATOR).each do |style|
      output += parse_style_definition(style)
    end

    output += Fingers::ANSI_RESET if reset_styles_after && !@applied_styles.empty?

    output
  end

  private def parse_style_definition(style)
    if style.match(/^(bg|fg|us)=/)
      parse_color(style)
    else
      parse_style(style)
    end
  end

  private def parse_color(style)
    match = style.match(/(?<layer>bg|fg|us)=(?<color>(colou?r(?<color_code>[0-9]+)|.*))/)

    raise InvalidFormat.new("Invalid color definition: #{style}") unless match

    layer = match["layer"]
    color = match["color"]
    color_code = match["color_code"] if match["color_code"]?

    if match["color"] == "default" || match["color"] == "terminal"
      @applied_styles.delete(layer)
      return reset_to_applied_styles!
    end

    if color.matches?(/\A#[0-9a-fA-F]{6}\z/)
      color_to_apply = "2;#{color[1..].scan(/../).map(&.[0].to_i(16)).join(';')}"
    elsif number = color_code || COLOR_MAP[color]?.try(&.to_s)
      color_to_apply = "5;#{number}" if number.to_i?.try(&.<=(255))
    end

    raise InvalidFormat.new("Invalid color definition: #{style}") if color_to_apply.nil?

    result = "\e[#{LAYER_CODE[layer]};#{color_to_apply}m"

    @applied_styles[layer] = result

    result
  end

  private def parse_style(style)
    if style == "none"
      @applied_styles.clear
      return reset_to_applied_styles!
    end

    match = style.match(/(?<remove>no)?(?<style>.*)/)

    raise InvalidFormat.new("Invalid style definition: #{style}") unless match

    should_remove_style = match["remove"]? && match["remove"] == "no"
    style = match["style"]

    style_to_apply = STYLE_MAP[style]?

    raise InvalidFormat.new("Invalid style definition: #{style}") if style_to_apply.nil?

    result = style_to_apply

    if should_remove_style
      @applied_styles.delete(style)
      return reset_to_applied_styles!
    end

    @applied_styles[style] = result

    result
  end

  private def reset_to_applied_styles!
    Fingers::ANSI_RESET + @applied_styles.values.join
  end
end
