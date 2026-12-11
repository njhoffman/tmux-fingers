require "json"
require "./constants"
require "./options"
require "./options/*"

module Fingers
  class Config
    include JSON::Serializable

    define_fingers_config_struct_properties

    FORMAT_PRINTER = TmuxStylePrinter.new

    BUILTIN_PATTERNS = ::Fingers::BUILTIN_PATTERNS

    define_fingers_config_struct_initializer

    def self.load_from_cache
      Config.from_json(File.open(::Fingers::Dirs::CONFIG_PATH))
    end

    def save
      to_json(File.open(::Fingers::Dirs::CONFIG_PATH, "w"))
    end

    def members : Array(String)
      JSON.parse(to_json).as_h.keys
    end

    # computed properties

    def alphabet
      letters = alphabet_override.presence || Fingers::ALPHABET_MAP[keyboard_layout]
      letters.split("").reject do |char|
        char.match(Fingers::DISALLOWED_CHARS)
      end
    end
  end

  def self.config
    @@config ||= Config.load_from_cache
  rescue e
    # Not loaded yet is fine, anything else is worth knowing about
    Log.error { "Could not load config, using defaults: #{e.message}" } unless e.is_a?(File::NotFoundError)
    @@config ||= Config.new
  end

  def self.reset_config
    @@config = nil
  end
end
