require "socket"
require "./dirs"
require "./key_order"

module Fingers
  class InputSocket
    @path : String

    def initialize(path = Fingers::Dirs::SOCKET_PATH.to_s)
      @path = path
    end

    # Starts accepting connections: messages sent before #on_input is called
    # wait in the backlog.
    def listen
      server
    end

    def on_input(&)
      messages = Channel(String | Exception).new(100)
      spawn { receive(messages) }
      order = KeyOrder.new

      loop do
        message = order.waiting? ? next_message(messages, KeyOrder::PATIENCE) : messages.receive
        raise message if message.is_a?(Exception)

        (message ? order.add(message) : order.give_up).each { |input| yield input }
      end
    end

    private def receive(messages)
      loop do
        socket = server.accept
        message = socket.gets
        socket.close
        messages.send(message || "")
      end
    rescue e
      messages.send(e)
    end

    private def next_message(messages, patience)
      select
      when message = messages.receive
        message
      when timeout(patience)
        nil
      end
    end

    def send_message(cmd)
      socket = UNIXSocket.new(path)
      socket.puts(cmd)
      socket.close
    end

    def close
      server.close
      remove_socket_file
    end

    private getter :path

    def server
      @server ||= begin
        remove_socket_file
        UNIXServer.new(path)
      end
    end

    def remove_socket_file
      File.delete?(path)
    end
  end
end
