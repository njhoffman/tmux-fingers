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
    property session : String
    # the session's own options, nil where it follows the global ones
    property prefix : String | Nil
    property prefix2 : String | Nil
    property key_table : String | Nil
    property target_pane : String | Nil
    property fingers_pane : String | Nil
    # the window that keeps its name meanwhile, and its own automatic-rename
    property renamed_window : String | Nil
    property automatic_rename : String | Nil

    def initialize(@server_start, @session, prefix, prefix2, @key_table)
      @prefix = SavedState.key(prefix)
      @prefix2 = SavedState.key(prefix2)
      @pid = Process.pid.to_i64
    end

    # A key as tmux takes it: 3.1 shows no key as "Invalid#1fff00000000"
    def self.key(shown : String | Nil) : String | Nil
      shown && shown.starts_with?("Invalid#") ? "None" : shown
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

      kill = ["kill-pane", "-t", fingers_pane]
      rename = restore_rename
      return tmux.exec_all(rename + [kill], otherwise: rename.empty? ? nil : kill) unless target_pane = @target_pane

      # the target may be gone: the pane still has to go
      tmux.exec_all(rename + [["swap-pane", "-d", "-s", fingers_pane, "-t", target_pane] + tmux.zoom_flag, kill], otherwise: kill)
    end

    # The pane that shows the hints would give its window another name
    def keep_name : Array(Array(String))
      window = renamed_window
      window ? [["set-option", "-w", "-t", window, "automatic-rename", "off"]] : [] of Array(String)
    end

    private def restore_rename : Array(Array(String))
      return [] of Array(String) unless window = renamed_window

      own = automatic_rename
      [own ? ["set-option", "-w", "-t", window, "automatic-rename", own] : ["set-option", "-wu", "-t", window, "automatic-rename"]]
    end

    def restore_keys(tmux : Tmux)
      # first: without it every key would stay ours
      commands = {"key-table" => key_table, "prefix" => prefix, "prefix2" => prefix2}.map do |option, value|
        value ? ["set-option", "-t", session, option, value] : ["set-option", "-u", "-t", session, option]
      end

      # last: it fails without a client
      commands << ["switch-client", "-T", key_table || "root"]

      tmux.exec_all(commands)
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
