require "file_utils"

def running_in_specs? : Bool
  {{ @type.has_constant?("Spec") }}
end

module Fingers::Dirs
  # When running in specs use current PID, to avoid using existing cached data
  TMUX_PID = running_in_specs? ? Process.pid : (ENV.fetch("TMUX", "").split(",")[1]?.presence || "0000")

  # Specs keep out of the user's own state directory
  STATE_HOME = if running_in_specs?
                 Path[Dir.tempdir] / "tmux-fingers-specs"
               else
                 Path[ENV["XDG_STATE_HOME"]?.presence || Path.home / ".local" / "state"]
               end
  STATE = STATE_HOME / "tmux-fingers"

  ROOT = STATE / "tmux-#{TMUX_PID}"

  {% if env("FINGERS_LOG_PATH") %}
    # used in development to read logs outside container more easily
    LOG_PATH = {{ env("FINGERS_LOG_PATH") }}
  {% else %}
    LOG_PATH = STATE / "fingers.log"
  {% end %}

  CACHE       = ROOT
  CONFIG_PATH = CACHE / "config.json"
  SOCKET_PATH = CACHE / "fingers.sock"

  def self.ensure_folders!
    FileUtils.mkdir_p(ROOT)
  end

  Fingers::Dirs.ensure_folders!
end
