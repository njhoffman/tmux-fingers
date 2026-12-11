require "./base"
require "./parsers/style_parser"

module Fingers::Options
  # @fingers-highlight-style-NAME: how matches of one pattern are drawn
  class PatternStyle < Base
    include ::Fingers::Options::Parsers::StyleParser

    alias Type = Hash(String, String)
    DEFAULT = {} of String => String
    PREFIX  = "highlight_style_"

    def parse(raw_value : String, option_name : String)
      {option_name.lchop(PREFIX) => raw_value}
    end

    def ==(other : String)
      other.starts_with?(PREFIX)
    end

    def write(value : Type, config : Fingers::Config)
      value.each { |name, style| config.pattern_style[name] = process(style) unless style.empty? }
    end

    # As in an option's name
    def self.key(pattern_name : String) : String
      pattern_name.tr("-", "_")
    end
  end
end
