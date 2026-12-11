require "cling"
require "./base"
require "../config"
require "../copy_mode"
require "../match_list"
require "../pattern_set"

module Fingers::Commands
  # Every match in a pane and its history, for other programs to list
  class Matches < Cling::Command
    def setup : Nil
      @name = "matches"
      @description = "lists the matches in a pane and its history: rows above the bottom, column, length, lines up, pattern, text"
      add_argument "pane_id", description: "pane id", required: true
    end

    def run(arguments, options) : Nil
      pane_id = arguments.get("pane_id").as_s

      width, off_patterns = "#{tmux("display-message", "-p", "-t", pane_id, "\#{pane_width} \#{#{PatternSet::OPTION}}").chomp} ".split(" ", 2)
      # every row ends in a newline, the empty ones at the bottom too
      lines = tmux("capture-pane", "-J", "-p", "-S", "-", "-t", pane_id).lines
      patterns = PatternSet.new(Fingers.config.patterns, off_patterns.strip).active_by_name

      MatchList.new(lines, patterns, width.to_i).matches.each { |match| puts match }
    end

    private def tmux(*args) : String
      output = IO::Memory.new
      error = IO::Memory.new
      status = Process.run("tmux", args.to_a, output: output, error: error)

      unless status.success?
        STDERR.puts error
        exit 1
      end

      output.to_s
    end
  end

  class ShowMatch < Cling::Command
    def setup : Nil
      @name = "show-match"
      @description = "scrolls a pane to a match that `matches` listed, and selects it"
      add_argument "pane_id", description: "pane id", required: true
      add_argument "up", description: "rows above the bottom", required: true
      add_argument "column", description: "column", required: true
      add_argument "length", description: "length", required: true
    end

    def run(arguments, options) : Nil
      up, column, length = {"up", "column", "length"}.map { |name| arguments.get(name).as_s.to_i }
      CopyMode.show(arguments.get("pane_id").as_s, up, column, length)
    end
  end
end
