require_relative "planner"

module Keisanjaku
  class Engine
    attr_reader :plan, :index

    def initialize(plan, initial_state: RuleState.new, animate: true)
      @plan = plan
      @initial_state = initial_state.dup
      @history = [@initial_state.dup]
      @index = 0
      @animate = animate
    end

    def state
      @history[@index]
    end

    def done?
      @index >= plan.steps.length
    end

    def step_forward
      return nil if done?

      next_state = state.dup
      step = plan.steps[@index]
      self.class.apply_step(next_state, step)
      @history = @history.take(@index + 1)
      @history << next_state
      @index += 1
      step
    end

    def step_back
      return nil if @index.zero?

      @index -= 1
      plan.steps[@index]
    end

    def run_to_end
      step_forward until done?
      state
    end

    def frames_for(step, from:, to:, count: 8)
      return [to] unless @animate && movement_step?(step)

      (1..count).map do |n|
        ratio = n.to_f / count
        RuleState.new(
          slide: from.slide + (to.slide - from.slide) * ratio,
          cursor: from.cursor + (to.cursor - from.cursor) * ratio,
          face: to.face
        )
      end
    end

    def summary
      error = if plan.true_value.zero?
                0.0
              else
                ((plan.read_value - plan.true_value) / plan.true_value * 100.0).abs
              end
      {
        read_value: plan.read_value,
        true_value: plan.true_value,
        error_percent: error,
        place_explanation: plan.place_explanation
      }
    end

    def self.apply_step(state, step)
      case step.primitive
      when :move_cursor
        state.move_cursor_to(step.scale, step.value)
      when :move_slide_index
        state.align_slide_index(step.side)
      when :move_slide_to
        state.align_slide_value(step.scale, step.value)
      when :flip_slide
        state.flip!
      when :read
        state
      else
        raise ArgumentError, "unknown step primitive: #{step.primitive}"
      end
      state
    end

    private

    def movement_step?(step)
      %i[move_cursor move_slide_index move_slide_to flip_slide].include?(step.primitive)
    end
  end
end
