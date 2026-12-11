require "./spec_helper"

# Keeps what would be run, and answers with what it is told to
class FakeTmux < Tmux
  getter commands = [] of String
  getter buffers = [] of String
  property answers = {} of Regex => String

  def initialize(version = "3.6a")
    super(version)
  end

  def exec(cmd)
    commands << cmd
    answers.each { |pattern, answer| return answer if cmd.matches?(pattern) }
    ""
  end

  def set_buffer(value, use_system_clipboard = true)
    buffers << value if value
    nil
  end
end

class FakeScreen < Fingers::Printer
  getter contents = ""

  def print(msg)
    @contents += msg
  end

  def flush
  end

  # What was drawn last, without colors
  def text
    contents.split(Fingers::View::CLEAR_SEQ).last.gsub(/\e\[[0-9;?]*[a-zA-Z]/, "")
  end
end

def fake_pane(width = 40, height = 10, in_mode = false, path = Dir.tempdir) : Tmux::Pane
  Tmux::Pane.from_json({
    pane_id: "%7", window_id: "@3", pane_width: width, pane_height: height, pane_left: 0, pane_top: 0,
    window_width: width, pane_current_path: path, pane_in_mode: in_mode, pane_mode: in_mode ? "copy-mode" : "", scroll_position: nil, window_zoomed_flag: false,
  }.to_json)
end
