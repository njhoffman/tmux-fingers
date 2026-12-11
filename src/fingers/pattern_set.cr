require "json"
require "./dirs"

module Fingers
  # The patterns and which of them are turned off. Turning one off lasts for the
  # tmux session, in a session option, unless it is saved.
  class PatternSet
    OPTION = "@fingers-off-patterns"

    # Marks the option as set, as tmux shows an empty one like an unset one
    MARK = "="

    SAVED_PATH = Dirs::STATE / (running_in_specs? ? "off-patterns-#{Process.pid}.json" : "off-patterns.json")

    # Not a pattern, but turned on and off like one: the links on the screen
    HYPERLINK = "hyperlink"

    getter all : Hash(String, String)
    getter off : Set(String)

    # value: that of the session's option
    def initialize(@all, value : String = "")
      @off = value.starts_with?(MARK) ? value.lchop(MARK).split(",", remove_empty: true).to_set : PatternSet.saved
    end

    # Those that can be on: the config's, and the links. A pattern of that name wins.
    def self.available(config) : Hash(String, String)
      config.hyperlinks ? {HYPERLINK => ""}.merge(config.patterns) : config.patterns
    end

    def self.saved : Set(String)
      Set(String).from_json(File.read(SAVED_PATH))
    rescue File::NotFoundError | JSON::ParseException
      Set(String).new
    end

    def active : Array(String)
      active_by_name.values.reject(&.empty?)
    end

    def active_by_name : Hash(String, String)
      all.reject { |name, _| off.includes?(name) }
    end

    def on?(name) : Bool
      !off.includes?(name)
    end

    def hyperlinks? : Bool
      all[HYPERLINK]? == "" && on?(HYPERLINK)
    end

    # Some patterns depend on the pane
    def fill(name : String, &)
      all[name] = yield if all[name]? == ""
    end

    def toggle(name)
      on?(name) ? off.add(name) : off.delete(name)
    end

    def option_value : String
      MARK + off.join(",")
    end

    def save
      temporary = "#{SAVED_PATH}.#{Process.pid}"
      File.write(temporary, off.to_json)
      File.rename(temporary, SAVED_PATH.to_s)
    end

    def restore_saved
      @off = PatternSet.saved
    end
  end
end
