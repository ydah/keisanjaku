require_relative "ansi"
require_relative "parser"
require_relative "planner"
require_relative "procedure"

module Keisanjaku
  Question = Struct.new(:expression, :prompt, :true_value, :operation, keyword_init: true)

  class QuestionGenerator
    OPERATIONS = %i[multiply divide square cube sqrt log sin tan].freeze

    def initialize(random: Random.new)
      @random = random
    end

    def next_question(operation: OPERATIONS.sample(random: @random))
      operation = operation.to_sym
      raise ArgumentError, "unknown operation: #{operation}" unless OPERATIONS.include?(operation)

      case operation
      when :multiply
        a = sample_mantissa
        b = sample_mantissa
        build("#{a}×#{b}", "#{a} × #{b} を求めよ", operation)
      when :divide
        a = sample_mantissa
        b = sample_mantissa
        build("#{a}÷#{b}", "#{a} ÷ #{b} を求めよ", operation)
      when :square
        a = sample_mantissa(max: 9.0)
        build("#{a}^2", "#{a} の二乗を求めよ", operation)
      when :cube
        a = sample_mantissa(max: 9.0)
        build("#{a}^3", "#{a} の三乗を求めよ", operation)
      when :sqrt
        a = sample_mantissa(max: 9.0)
        build("sqrt(#{a})", "#{a} の平方根を求めよ", operation)
      when :log
        a = sample_mantissa
        build("log(#{a})", "#{a} の常用対数を求めよ", operation)
      when :sin
        angle = @random.rand(6..89)
        build("sin(#{angle})", "sin(#{angle}) を求めよ", operation)
      when :tan
        angle = @random.rand(6..45)
        build("tan(#{angle})", "tan(#{angle}) を求めよ", operation)
      else
        raise ArgumentError, "unknown operation: #{operation}"
      end
    end

    private

    def build(expression, prompt, operation)
      ast = Parser.parse(expression)
      plan = Planner.compile(ast, expression: expression)
      Question.new(expression: expression, prompt: prompt, true_value: plan.true_value, operation: operation)
    end

    def sample_mantissa(max: 9.9)
      (@random.rand(10..(max * 10).floor) / 10.0).round(1)
    end
  end

  class Judge
    def initialize(tolerance_percent: 1.0)
      @tolerance_percent = Float(tolerance_percent)
    end

    def correct?(answer, true_value)
      relative_error_percent(answer, true_value).abs <= @tolerance_percent + 1e-12
    end

    def relative_error_percent(answer, true_value)
      ((Float(answer) - Float(true_value)) / Float(true_value)) * 100.0
    end
  end

  class OperationSelector
    LABELS = {
      multiply: "乗算",
      divide: "除算",
      square: "二乗",
      cube: "三乗",
      sqrt: "平方根",
      log: "対数",
      sin: "正弦",
      tan: "正接"
    }.freeze

    def self.parse(selection)
      text = selection.to_s.strip
      return QuestionGenerator::OPERATIONS if text.empty? || text == "all"

      operations = text.split(/[,\s]+/).filter_map do |token|
        operation = token.to_sym
        operation if QuestionGenerator::OPERATIONS.include?(operation)
      end
      operations.empty? ? QuestionGenerator::OPERATIONS : operations.uniq
    end

    def self.menu
      LABELS.map { |key, label| "#{key}=#{label}" }.join("  ")
    end

    def self.menu_lines(width)
      LABELS.map { |key, label| "#{key}=#{label}" }.each_with_object([]) do |item, lines|
        candidate = lines.empty? || lines.last.empty? ? item : "#{lines.last}  #{item}"
        if lines.empty? || ANSI.visible_width(candidate) > width
          lines << item
        else
          lines[-1] = candidate
        end
      end
    end
  end

end
