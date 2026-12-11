require "log"
require "../fingers/dirs"

module Fingers
  # Starts anew when it gets long
  LOG_MODE = (File.info?(Dirs::LOG_PATH).try(&.size) || 0) > 1_000_000 ? "w" : "a+"

  Log.setup(:debug, Log::IOBackend.new(File.new(Dirs::LOG_PATH, LOG_MODE)))
end
