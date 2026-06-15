require "io/console"
require_relative "ansi"

module Keisanjaku
  class Input
    CRLF = "\r\n"

    CSI_MAP = {
      "\e[A" => :up,
      "\e[B" => :down,
      "\e[C" => :right,
      "\e[D" => :left,
      "\e[H" => :home,
      "\e[F" => :end,
      "\e[3~" => :delete
    }.freeze

    SIMPLE_MAP = {
      "\r" => :enter,
      "\n" => :enter,
      "\t" => :tab,
      "\u007F" => :backspace,
      "\e" => :escape,
      " " => :space
    }.freeze

    def initialize(io = $stdin)
      @io = io
    end

    def read_key(timeout: nil)
      return nil if timeout && !@io.wait_readable(timeout)

      first = @io.getch
      return nil unless first
      return decode_sequence(first) unless first == "\e"

      sequence = first.dup
      while @io.wait_readable(0.01)
        sequence << @io.getch
        break if CSI_MAP.key?(sequence) || sequence.match?(/\A\e\[[0-9;]*[~A-Za-z]\z/)
      end
      decode_sequence(sequence)
    end

    def self.decode_sequence(sequence)
      return CSI_MAP[sequence] if CSI_MAP.key?(sequence)
      return SIMPLE_MAP[sequence] if SIMPLE_MAP.key?(sequence)
      return :ctrl_c if sequence == "\u0003"

      sequence
    end

    def decode_sequence(sequence)
      self.class.decode_sequence(sequence)
    end

    def self.with_raw(input: $stdin, output: $stdout, clear_on_exit: true)
      output.print ANSI.hide_cursor
      input.raw do
        yield
      ensure
        output.print ANSI.clear_screen if clear_on_exit
        output.print ANSI.show_cursor
        output.flush
      end
    end

    def self.raw_puts(output, value = "")
      output.print value.to_s
      output.print CRLF
    end

    def self.raw_print_lines(output, lines)
      lines.each { |line| raw_puts(output, line) }
    end
  end
end
