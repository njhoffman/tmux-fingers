require "json"
require "./dirs"
require "../tmux"

module Fingers
  # What has to be put back when fingers mode ends. It is kept in a file too, so
  # that when the start command is killed, the next one to notice can do it.
  class SavedState
    include JSON::Serializable

    PATH = Dirs::ROOT / "running.json"

    property pid : Int64
    # tells tmux servers with the same pid apart
    property server_start : String
    property prefix : String | Nil
    property prefix2 : String | Nil
    property key_table : String | Nil
    property target_pane : String | Nil
    property fingers_pane : String | Nil

    def initialize(@server_start, @prefix, @prefix2, @key_table)
      @pid = Process.pid.to_i64
    end

    def self.load : SavedState | Nil
      from_json(File.read(PATH))
    rescue File::NotFoundError | JSON::ParseException
      nil
    end

    def save
      temporary = "#{PATH}.#{Process.pid}"
      File.write(temporary, to_json)
      File.rename(temporary, PATH.to_s)
    end

    def delete
      File.delete?(PATH)
    end

    def running? : Bool
      SavedState.alive?(pid)
    end

    def self.alive?(pid : Int64) : Bool
      Process.exists?(pid)
    rescue RuntimeError
      # there, but somebody else's
      true
    end

    def restore_panes(tmux : Tmux)
      fingers_pane = @fingers_pane
      return unless fingers_pane

      target_pane = @target_pane
      tmux.swap_panes(fingers_pane, target_pane) if target_pane
      tmux.kill_pane(fingers_pane)
    end

    def restore_keys(tmux : Tmux)
      tmux.restore_key_table(key_table)
      {"prefix" => prefix, "prefix2" => prefix2}.each do |option, value|
        tmux.set_global_option(option, value) if value
      end
    end

    # Cleans up after a run that was killed. True when there was one.
    def self.recover(tmux : Tmux) : Bool
      saved = load
      return false if saved.nil? || saved.running?

      saved.delete
      return false if saved.server_start != tmux.server_start

      saved.restore_panes(tmux)
      saved.restore_keys(tmux)
      true
    end
  end
end
