require_relative "test_helper"

class PlannerTest < Minitest::Test
  include TestSupport

  CASES = {
    "2×3" => 6.0,
    "2×6" => 12.0,
    "2×3÷4" => 1.5,
    "sin(30)×5" => 2.5,
    "7^2" => 49.0,
    "sqrt(2)" => Math.sqrt(2),
    "sqrt(2)×3" => Math.sqrt(2) * 3.0
  }.freeze

  def test_representative_expressions_have_accurate_internal_results
    CASES.each do |expression, expected|
      plan, _state, engine = compile(expression)

      assert_relative_error expected, plan.true_value, 0.1
      assert_relative_error expected, engine.summary[:read_value], 0.1
    end
  end

  def test_simple_multiplication_primitives
    plan, = compile("2×3")

    assert_equal %i[move_cursor move_slide_index move_cursor read], plan.steps.map(&:primitive)
    assert_equal :left, plan.steps[1].side
  end

  def test_foldover_uses_right_index
    plan, = compile("2×6")

    index_step = plan.steps.find { |step| step.primitive == :move_slide_index }
    assert_equal :right, index_step.side
    assert_match(/折り返/, index_step.description)
  end

  def test_division_keeps_final_cursor_on_d_result
    _plan, state = compile("2×3÷4")

    assert_in_delta 1.5, state.read("D"), EPS
  end

  def test_trigonometric_plan_flips_slide_faces
    plan, state = compile("sin(30)×5")

    assert_operator plan.steps.count { |step| step.primitive == :flip_slide }, :>=, 2
    assert_equal :front, state.face
    assert_in_delta 2.5, state.read("D"), EPS
  end

  def test_square_reads_a_scale
    plan, state = compile("7^2")

    assert_equal "A", plan.read_scale
    assert_in_delta 49.0, state.read("A"), EPS
  end

  def test_engine_generates_intermediate_animation_frames
    plan, = compile("2×3")
    engine = Keisanjaku::Engine.new(plan, animate: true)
    from = engine.state.dup
    step = engine.step_forward
    frames = engine.frames_for(step, from: from, to: engine.state, count: 4)

    assert_equal 4, frames.length
    assert_operator frames.first.cursor, :>, from.cursor
    assert_in_delta engine.state.cursor, frames.last.cursor, EPS
  end

  private

  def compile(expression)
    plan = Keisanjaku::Planner.compile(Keisanjaku::Parser.parse(expression), expression: expression)
    engine = Keisanjaku::Engine.new(plan, animate: false)
    state = engine.run_to_end
    [plan, state, engine]
  end
end
