require_relative "parser"
require_relative "rule_state"

module Keisanjaku
  Step = Struct.new(:primitive, :scale, :value, :side, :description, keyword_init: true) do
    def label
      parts = [primitive]
      parts << scale if scale
      parts << value if value
      parts << side if side
      parts.join(" ")
    end
  end

  Plan = Struct.new(
    :expression,
    :steps,
    :true_value,
    :read_scale,
    :read_value,
    :place_explanation,
    keyword_init: true
  )

  class Planner
    def initialize(ast, expression: nil)
      @ast = ast
      @expression = expression
      @state = RuleState.new
      @steps = []
    end

    def compile
      terms, operations = flatten(@ast)
      current_value = term_value(terms.first)
      emit_initial_term(terms.first, chained: !operations.empty?)
      if operations.any?
        ensure_front if @state.face == :back
        ensure_cursor_on_d(current_value) unless cursor_matches_d?(current_value)
      end

      operations.each do |operator, term|
        factor = term_value(term)
        ensure_front
        if operator == :multiply
          emit_multiply(current_value, factor, term)
          current_value *= factor
        else
          emit_divide(current_value, factor, term)
          current_value /= factor
        end
      end

      emit_final_read(current_value, operations.empty? ? terms.first : nil)
      Plan.new(
        expression: @expression,
        steps: @steps,
        true_value: current_value,
        read_scale: final_read_scale(operations.empty? ? terms.first : nil),
        read_value: current_value,
        place_explanation: place_explanation(current_value)
      )
    end

    def self.compile(ast, expression: nil)
      new(ast, expression: expression).compile
    end

    private

    def flatten(node)
      return [[node], []] unless node.is_a?(BinaryNode)

      terms, operations = flatten(node.left)
      terms << node.right
      operations << [node.operator, node.right]
      [terms, operations]
    end

    def term_value(node)
      case node
      when NumberNode
        node.value
      when PowerNode
        node.base**node.power
      when FunctionNode
        function_value(node)
      else
        raise ArgumentError, "unknown AST node: #{node.inspect}"
      end
    end

    def function_value(node)
      case node.name
      when :sqrt then Math.sqrt(node.argument)
      when :cbrt then node.argument**(1.0 / 3.0)
      when :sin then Math.sin(node.argument * Scale::DEGREE)
      when :tan then Math.tan(node.argument * Scale::DEGREE)
      when :log then Math.log10(node.argument)
      else
        raise ArgumentError, "unknown function: #{node.name}"
      end
    end

    def emit_initial_term(node, chained:)
      case node
      when NumberNode
        add_move_cursor("D", mantissa(node.value), "カーソルを D 尺の #{display_number(node.value)} に合わせます")
      when PowerNode
        add_move_cursor("D", mantissa(node.base), "カーソルを D 尺の #{display_number(node.base)} に合わせます")
        add_read("A", "#{display_number(node.base)}^2 を A 尺で読み取ります") if node.power == 2
        add_read("K", "#{display_number(node.base)}^3 を K 尺で読み取ります") if node.power == 3
      when FunctionNode
        emit_function_term(node)
      end
      ensure_cursor_on_d(term_value(node)) if chained
    end

    def emit_function_term(node)
      case node.name
      when :sqrt
        add_move_cursor("A", normalized_power_value(node.argument, 2), "カーソルを A 尺の #{display_number(node.argument)} に合わせます")
        add_read("D", "D 尺で平方根を読み取ります")
      when :cbrt
        add_move_cursor("K", normalized_power_value(node.argument, 3), "カーソルを K 尺の #{display_number(node.argument)} に合わせます")
        add_read("D", "D 尺で立方根を読み取ります")
      when :sin
        ensure_back
        add_move_cursor("S", node.argument, "#{source_label(node)} を S 尺に合わせます")
        add_read("D", "D 尺で正弦の仮数を読み取ります")
      when :tan
        ensure_back
        add_move_cursor("T", node.argument, "#{source_label(node)} を T 尺に合わせます")
        add_read("D", "D 尺で正接の仮数を読み取ります")
      when :log
        add_move_cursor("D", mantissa(node.argument), "カーソルを D 尺の #{display_number(node.argument)} に合わせます")
        add_read("L", "L 尺で常用対数を読み取ります")
      end
    end

    def emit_multiply(current_value, factor, term)
      current_pos = d_position(current_value)
      factor_mantissa = mantissa(factor)
      factor_pos = Scale.fetch("C").position(factor_mantissa)
      side, target = choose_multiply_side(current_pos, factor_pos)
      add_move_slide_index(side, multiply_index_description(side, current_value))
      add_move_cursor("C", factor_mantissa, "#{term_label(term)} を C 尺でカーソルに合わせます")
      @state.cursor = target
      add_read("D", "D 尺で積の仮数を読み取ります")
    end

    def emit_divide(current_value, factor, term)
      factor_mantissa = mantissa(factor)
      add_move_slide_to("C", factor_mantissa, "#{term_label(term)} を C 尺で現在のカーソルに合わせます")
      side, target = choose_division_side(@state.slide)
      add_move_cursor("C", side == :left ? 1.0 : 10.0, "C 尺の#{side == :left ? '左' : '右'}基線へカーソルを動かします")
      @state.cursor = target
      add_read("D", "D 尺で商の仮数を読み取ります")
    end

    def choose_multiply_side(current_pos, factor_pos)
      left_target = current_pos + factor_pos
      return [:left, left_target] if unit?(left_target)

      right_target = current_pos - 1.0 + factor_pos
      return [:right, right_target] if unit?(right_target)

      raise ScaleError, "no visible slide index can multiply at #{current_pos}"
    end

    def choose_division_side(slide)
      left_target = slide
      return [:left, left_target] if unit?(left_target)

      right_target = slide + 1.0
      return [:right, right_target] if unit?(right_target)

      raise ScaleError, "no visible slide index can divide at slide #{slide}"
    end

    def multiply_index_description(side, current_value)
      if side == :left
        "滑尺の左基線(1)を現在値 #{display_number(current_value)} に合わせます"
      else
        "左基線では枠外に出るため、滑尺の右基線(10)を使って折り返します"
      end
    end

    def emit_final_read(value, single_term)
      scale = final_read_scale(single_term)
      return if @steps.last&.primitive == :read && @steps.last.scale.to_s == scale.to_s

      ensure_cursor_on_d(value) if scale == "D" && !cursor_matches_d?(value)
      add_read(scale, "最終結果を #{scale} 尺で読み取ります")
    end

    def final_read_scale(single_term)
      case single_term
      when PowerNode
        single_term.power == 2 ? "A" : "K"
      when FunctionNode
        single_term.name == :log ? "L" : "D"
      else
        "D"
      end
    end

    def ensure_cursor_on_d(value)
      return if cursor_matches_d?(value)

      add_move_cursor("D", mantissa(value), "中間結果の仮数 #{display_number(mantissa(value))} を D 尺に移します")
    end

    def cursor_matches_d?(value)
      (@state.cursor - d_position(value)).abs < 1e-9
    end

    def ensure_front
      add_flip("滑尺を表面(C/CI/B)に戻します") if @state.face == :back
    end

    def ensure_back
      add_flip("滑尺を裏面(S/T)に切り替えます") if @state.face == :front
    end

    def add_move_cursor(scale, value, description)
      add_step(Step.new(primitive: :move_cursor, scale: scale, value: value, description: description))
      @state.move_cursor_to(scale, value)
    end

    def add_move_slide_index(side, description)
      add_step(Step.new(primitive: :move_slide_index, side: side, description: description))
      @state.align_slide_index(side)
    end

    def add_move_slide_to(scale, value, description)
      add_step(Step.new(primitive: :move_slide_to, scale: scale, value: value, description: description))
      @state.align_slide_value(scale, value)
    end

    def add_flip(description)
      add_step(Step.new(primitive: :flip_slide, description: description))
      @state.flip!
    end

    def add_read(scale, description)
      add_step(Step.new(primitive: :read, scale: scale, description: description))
    end

    def add_step(step)
      @steps << step
    end

    def mantissa(value)
      numeric = Float(value)
      exponent = Math.log10(numeric).floor
      mantissa = numeric / (10.0**exponent)
      return 1.0 if (mantissa - 10.0).abs < 1e-12

      mantissa
    end

    def normalized_power_value(value, power)
      max = 10.0**power
      numeric = Float(value)
      numeric /= max while numeric > max
      numeric *= max while numeric < 1.0
      numeric
    end

    def d_position(value)
      Scale.fetch("D").position(mantissa(value))
    end

    def unit?(value)
      value >= -1e-12 && value <= 1.0 + 1e-12
    end

    def source_label(node)
      if node.source_name == :cos
        "cos(#{display_number(node.source_argument)})=sin(#{display_number(node.argument)})"
      else
        "#{node.source_name}(#{display_number(node.source_argument)})"
      end
    end

    def term_label(node)
      case node
      when NumberNode then display_number(node.value)
      when PowerNode then "#{display_number(node.base)}^#{node.power}"
      when FunctionNode then source_label(node)
      else node.to_s
      end
    end

    def display_number(value)
      format("%.6g", value)
    end

    def place_explanation(value)
      exponent = Math.log10(value).floor
      mant = value / (10.0**exponent)
      "読み取り仮数 #{format('%.4g', mant)} に 10^#{exponent} を掛けて #{format('%.6g', value)} とします"
    end
  end
end
