require "./patterns"

module Fingers::Options
  # Text that is never hinted
  class Exclude < Patterns
    DEFAULT = {} of String => String

    def ==(other : String)
      other.match(/^exclude/)
    end

    def write(value : Type, config : Fingers::Config)
      config.exclude.merge!(value.reject { |_, pattern| pattern.empty? })
    end
  end
end
