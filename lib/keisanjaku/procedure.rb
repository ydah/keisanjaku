require_relative "planner"

module Keisanjaku
  ProcedureAttempt = Struct.new(:actions, :used_model, :answer, keyword_init: true)

  ProcedureEvent = Struct.new(:primitive, :scale, :value, :side, keyword_init: true) do
    def self.from_step(step)
      new(
        primitive: step.primitive,
        scale: step.scale&.to_s,
        value: step.value,
        side: step.side
      )
    end
  end

  class ProcedureCapture
    POSITION_TOLERANCE = 0.002

    attr_reader :events

    def initialize(plan)
      @steps = plan&.steps || []
      @index = 0
      @events = []
    end

    def record_satisfied!(state, trigger: nil)
      loop do
        step = @steps[@index]
        break unless step_satisfied?(step, state, trigger)

        @events << ProcedureEvent.from_step(step)
        @index += 1
        trigger = nil
      end
      events
    end

    private

    def step_satisfied?(step, state, trigger)
      return false unless step

      case step.primitive
      when :move_cursor
        close?(state.cursor, state.board_position(step.scale, step.value))
      when :move_slide_index
        close?(state.slide, state.cursor - index_position(step.side))
      when :move_slide_to
        close?(state.slide, state.cursor - Scale.fetch(step.scale).position(step.value))
      when :flip_slide
        trigger == :flip
      when :read
        trigger == :read
      else
        false
      end
    end

    def index_position(side)
      side == :right ? 1.0 : 0.0
    end

    def close?(actual, expected)
      (actual - expected).abs <= POSITION_TOLERANCE
    rescue ScaleError
      false
    end
  end

  class ProcedureChecker
    VALUE_TOLERANCE = 1e-9

    def matches?(plan, attempt)
      return false if attempt.used_model

      expected = expected_events(plan)
      observed = observed_events(attempt)
      expected.length == observed.length &&
        expected.zip(observed).all? { |expected_event, observed_event| event_matches?(expected_event, observed_event) }
    end

    def expected_events(plan)
      plan.steps.map { |step| ProcedureEvent.from_step(step) }
    end

    def observed_events(attempt)
      attempt.actions.filter { |action| action.is_a?(ProcedureEvent) }
    end

    private

    def event_matches?(expected, observed)
      expected.primitive == observed.primitive &&
        expected.scale == observed.scale &&
        expected.side == observed.side &&
        values_match?(expected.value, observed.value)
    end

    def values_match?(expected, observed)
      return true if expected.nil? && observed.nil?
      return false if expected.nil? || observed.nil?

      (expected.to_f - observed.to_f).abs <= VALUE_TOLERANCE
    end
  end
end
