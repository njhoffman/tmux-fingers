require "./hyperlinks"

module Fingers
  # The colors and styles of what capture-pane -e prints
  module PaneColors
    # From this character of the line on, text is drawn after this sequence
    record Run, start : Int32, style : String

    # What is in effect, as escape sequences need not repeat it
    private class State
      @attributes = [] of String
      @colors = {} of String => String

      def apply(parameters : String)
        codes = parameters.split(';')

        until codes.empty?
          code = codes.shift
          color = code
          if code == "38" || code == "48" || code == "58"
            color = [code, *codes.shift(codes[0]? == "5" ? 2 : 4)].join(';')
          end

          case code.split(':').first.to_i? || 0
          when 0
            @attributes.clear
            @colors.clear
          when 30..38, 90..97   then @colors["fg"] = color
          when 40..48, 100..107 then @colors["bg"] = color
          when 58               then @colors["line"] = color
          when 39               then @colors.delete("fg")
          when 49               then @colors.delete("bg")
          when 59               then @colors.delete("line")
          else                       @attributes << code unless @attributes.includes?(code)
          end
        end
      end

      def to_s(io)
        codes = @attributes + @colors.values
        io << "\e[" << codes.join(';') << 'm' unless codes.empty?
      end
    end

    # For each line; characters are counted as Hyperlinks.parse leaves them
    def self.parse(captured : String) : Array(Array(Run))
      state = State.new

      captured.split("\n").map do |line|
        runs = [] of Run
        style = state.to_s
        runs << Run.new(0, style) unless style.empty?
        size = last = 0

        line.scan(Hyperlinks::ESCAPE) do |escape|
          size += escape.begin - last
          last = escape.end

          next unless (text = escape[0]).starts_with?("\e[") && text.ends_with?('m')
          state.apply(text[2..-2])
          runs.pop if runs.last?.try(&.start) == size
          runs << Run.new(size, state.to_s)
        end

        runs
      end
    end

    # The part of a line from start to finish in its colors; base: what a style
    # starts from
    def self.paint(line : String, start : Int32, finish : Int32, runs : Array(Run), base : String) : String
      return "" if start >= finish

      String.build do |io|
        io << base << (runs.reverse_each.find { |run| run.start <= start }.try(&.style) || "")
        place = start
        runs.each do |run|
          next unless start < run.start < finish
          io << line[place...run.start] << base << run.style
          place = run.start
        end
        io << line[place...finish] << base
      end
    end
  end
end
