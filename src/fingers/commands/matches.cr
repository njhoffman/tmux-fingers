require "cling"
require "./base"
require "../config"
require "../copy_mode"
require "../file_names"
require "../hyperlinks"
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

      width, off_patterns, directory = tmux("display-message", "-p", "-t", pane_id, "\#{pane_width}|\#{#{PatternSet::OPTION}}|\#{pane_current_path}").chomp.split("|", 3)
      # every row ends in a newline, the empty ones at the bottom too
      captured = tmux("capture-pane", "-J", Fingers.config.hyperlinks ? "-ep" : "-p", "-S", "-", "-t", pane_id).rchop("\n")
      lines, links = Hyperlinks.parse(captured)
      patterns = PatternSet.new(PatternSet.available(Fingers.config), off_patterns.strip)
      patterns.fill("file") { FileNames.pattern(directory, captured) }
      links.clear unless patterns.hyperlinks?

      found(MatchList.new(lines, patterns.active_by_name.reject { |_, pattern| pattern.empty? }, width.to_i, links)).each { |match| puts match }
    end

    private def found(list : MatchList) : Array(MatchList::Match)
      list.matches
    rescue e : Regex::Error
      list, failing = list.without_failing
      raise e if failing.empty?

      STDERR.puts "left out, too slow or complex for this text: #{failing.join(", ")}"
      list.matches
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
