module Keisanjaku
  class ParseError < StandardError
    attr_reader :position

    def initialize(message, position)
      @position = position
      super("#{message} at #{position}")
    end
  end

  NumberNode = Struct.new(:value, keyword_init: true)
  PowerNode = Struct.new(:base, :power, keyword_init: true)
  FunctionNode = Struct.new(:name, :argument, :source_name, :source_argument, keyword_init: true)
  BinaryNode = Struct.new(:left, :operator, :right, keyword_init: true)

  class Parser
    FUNCTIONS = %w[sqrt cbrt sin cos tan log].freeze

    def initialize(input)
      @chars = input.to_s.each_char.to_a
      @index = 0
    end

    def parse
      skip_space
      node = parse_expr
      skip_space
      raise_error("unexpected token '#{peek}'") unless eof?

      node
    end

    def self.parse(input)
      new(input).parse
    end

    private

    def parse_expr
      node = parse_term
      loop do
        skip_space
        operator = parse_operator
        break unless operator

        node = BinaryNode.new(left: node, operator: operator, right: parse_term)
      end
      node
    end

    def parse_term
      skip_space
      if letter?(peek)
        return parse_function
      end

      number = parse_number
      skip_space
      return number unless consume("^")

      power_char = consume_any(%w[2 3])
      raise_error("expected power 2 or 3") unless power_char

      PowerNode.new(base: number.value, power: power_char.to_i)
    end

    def parse_function
      start = @index
      name = parse_identifier
      raise_error("unknown function '#{name}'", start) unless FUNCTIONS.include?(name)
      skip_space
      raise_error("expected '('") unless consume("(")

      argument = parse_number.value
      skip_space
      raise_error("expected ')'") unless consume(")")

      build_function(name, argument, start)
    end

    def build_function(name, argument, position)
      case name
      when "sqrt", "cbrt", "log"
        raise ParseError.new("#{name} expects a positive number", position) unless argument.positive?
        FunctionNode.new(name: name.to_sym, argument: argument, source_name: name.to_sym, source_argument: argument)
      when "sin"
        require_angle(argument, Scale::S_MIN_DEGREES, 90.0, "sin", position)
        FunctionNode.new(name: :sin, argument: argument, source_name: :sin, source_argument: argument)
      when "tan"
        require_angle(argument, Scale::T_MIN_DEGREES, 45.0, "tan", position)
        FunctionNode.new(name: :tan, argument: argument, source_name: :tan, source_argument: argument)
      when "cos"
        converted = 90.0 - argument
        require_angle(converted, Scale::S_MIN_DEGREES, 90.0, "cos", position)
        FunctionNode.new(name: :sin, argument: converted, source_name: :cos, source_argument: argument)
      else
        raise_error("unknown function '#{name}'", position)
      end
    end

    def require_angle(value, min, max, name, position)
      return if value >= min - 1e-12 && value <= max + 1e-12

      raise ParseError.new("#{name} angle is outside #{format('%.3f', min)}..#{format('%.3f', max)}", position)
    end

    def parse_operator
      char = peek
      case char
      when "*", "×"
        advance
        :multiply
      when "/", "÷"
        advance
        :divide
      end
    end

    def parse_number
      skip_space
      start = @index
      digits = +""
      digits << advance while digit?(peek)
      if peek == "."
        digits << advance
        digits << advance while digit?(peek)
      end
      raise_error("expected number", start) if digits.empty? || digits == "."

      value = Float(digits)
      raise_error("number must be positive", start) unless value.positive?

      NumberNode.new(value: value)
    end

    def parse_identifier
      ident = +""
      ident << advance while letter?(peek)
      ident
    end

    def consume(expected)
      return false unless peek == expected

      advance
      true
    end

    def consume_any(expected)
      return nil unless expected.include?(peek)

      advance
    end

    def skip_space
      advance while peek&.match?(/\s/)
    end

    def eof?
      @index >= @chars.length
    end

    def peek
      @chars[@index]
    end

    def advance
      char = @chars[@index]
      @index += 1
      char
    end

    def digit?(char)
      char&.match?(/[0-9]/)
    end

    def letter?(char)
      char&.match?(/[A-Za-z]/)
    end

    def raise_error(message, position = @index)
      raise ParseError.new(message, position)
    end
  end
end
