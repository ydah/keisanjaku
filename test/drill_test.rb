require_relative "test_helper"
require "stringio"

class DrillTest < Minitest::Test
  def test_judge_accepts_exact_tolerance_boundary
    judge = Keisanjaku::Judge.new(tolerance_percent: 1.0)

    assert judge.correct?(101.0, 100.0)
    assert judge.correct?(99.0, 100.0)
    refute judge.correct?(101.01, 100.0)
  end

  def test_generator_keeps_questions_inside_supported_domains
    generator = Keisanjaku::QuestionGenerator.new(random: Random.new(1))

    Keisanjaku::QuestionGenerator::OPERATIONS.each do |operation|
      question = generator.next_question(operation: operation)

      assert_instance_of Keisanjaku::Question, question
      assert question.true_value.positive?, operation
      assert_silent { Keisanjaku::Parser.parse(question.expression) }
    end
  end

  def test_operation_selector_parses_requested_ranges
    assert_equal %i[multiply sin], Keisanjaku::OperationSelector.parse("multiply,sin")
    assert_equal Keisanjaku::QuestionGenerator::OPERATIONS, Keisanjaku::OperationSelector.parse("")
    assert_equal Keisanjaku::QuestionGenerator::OPERATIONS, Keisanjaku::OperationSelector.parse("unknown")
  end

  def test_operation_selector_menu_lines_fit_width
    lines = Keisanjaku::OperationSelector.menu_lines(80)

    assert_operator lines.length, :>, 1
    assert lines.all? { |line| Keisanjaku::ANSI.visible_width(line) <= 80 }
  end

  def test_procedure_checker_matches_exact_step_sequence
    plan = Keisanjaku::Planner.compile(Keisanjaku::Parser.parse("2×3"), expression: "2×3")
    checker = Keisanjaku::ProcedureChecker.new
    exact_events = plan.steps.map { |step| Keisanjaku::ProcedureEvent.from_step(step) }
    out_of_order = exact_events.rotate(1)
    wrong_value = exact_events.map(&:dup)
    wrong_value[0].value = 4.0
    exact_attempt = Keisanjaku::ProcedureAttempt.new(actions: exact_events, used_model: false)
    model_attempt = Keisanjaku::ProcedureAttempt.new(actions: exact_events, used_model: true)

    assert checker.matches?(plan, exact_attempt)
    assert_equal exact_events, checker.observed_events(exact_attempt)
    refute checker.matches?(plan, model_attempt)
    refute checker.matches?(plan, Keisanjaku::ProcedureAttempt.new(actions: out_of_order, used_model: false))
    refute checker.matches?(plan, Keisanjaku::ProcedureAttempt.new(actions: wrong_value, used_model: false))
  end

  def test_procedure_capture_records_exact_events_when_state_matches_plan
    plan = Keisanjaku::Planner.compile(Keisanjaku::Parser.parse("2×3"), expression: "2×3")
    capture = Keisanjaku::ProcedureCapture.new(plan)
    state = Keisanjaku::RuleState.new

    state.move_cursor_to("D", 2)
    capture.record_satisfied!(state)
    state.align_slide_index(:left)
    capture.record_satisfied!(state)
    state.move_cursor_to("C", 3)
    capture.record_satisfied!(state)
    capture.record_satisfied!(state, trigger: :read)

    assert_equal plan.steps.map { |step| Keisanjaku::ProcedureEvent.from_step(step) }, capture.events
  end

  def test_drill_mode_non_tty_reads_text_answer_without_workspace
    input = StringIO.new("multiply\nq\n")
    output = StringIO.new
    mode = Keisanjaku::Modes::Drill.new(width: 80, color: false, output: output)

    mode.run(input: input)

    assert_includes output.string, "出題範囲"
    assert_includes output.string, "求めよ"
    refute output.string.lines.any? { |line| Keisanjaku::ANSI.visible_width(line.chomp) > 80 }
  end
end
