module Fingers
  # Puts keys back in the order they were typed. Each runs a program, and since
  # 3.9 tmux does not wait for one to end before it starts the next.
  class KeyOrder
    # A tmux option that counts the keys
    OPTION = "@fingers-key-count"

    # How long to wait for a key that may never come
    PATIENCE = 300.milliseconds

    def initialize
      @waiting = {} of Int32 => String
      @next = 1
    end

    # Those that can be taken now. Without a number: at once.
    def add(message : String) : Array(String)
      input, _, number = message.partition('\t')
      return [input] unless number = number.to_i?

      # the one before was given up on
      return [input] if number < @next

      @waiting[number] = input
      ready
    end

    def waiting? : Bool
      !@waiting.empty?
    end

    # Goes on without the ones that are missing
    def give_up : Array(String)
      @next = @waiting.keys.min if waiting?
      ready
    end

    private def ready : Array(String)
      result = [] of String
      while input = @waiting.delete(@next)
        result << input
        @next += 1
      end
      result
    end
  end
end
