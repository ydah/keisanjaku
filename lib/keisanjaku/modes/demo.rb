require_relative "../engine"
require_relative "../renderer"
require_relative "../input"
require_relative "../terminal_viewport"

module Keisanjaku
  module Modes
    class Demo
      REDRAW_INTERVAL = 0.1

      def initialize(expression, width: nil, color: true, animate: true, output: $stdout)
        @expression = expression
        @width = width
        @viewport = TerminalViewport.new(width: width)
        @renderer = Renderer.new(color: color)
        @animate = animate
        @output = output
      end

      def plan
        @plan ||= Planner.compile(Parser.parse(@expression), expression: @expression)
      end

      def run_noninteractive
        engine = Engine.new(plan, animate: false)
        @output.puts "Expression: #{@expression}"
        plan.steps.each_with_index do |step, index|
          @output.puts "#{index + 1}. #{step.description}"
          engine.step_forward
        end
        @renderer.render(engine.state, width: @viewport.current_width, highlight_scale: plan.read_scale).each { |line| @output.puts line }
        print_summary(engine.summary)
      end

      def run_interactive(input: $stdin)
        engine = Engine.new(plan, animate: @animate)
        reader = Input.new(input)
        auto = false
        speed = 0.35
        next_auto_at = Time.now + speed
        needs_draw = true
        @viewport = TerminalViewport.new(width: @width, right_margin: 1, clamp_fixed_width: true)
        @viewport.install
        Input.with_raw(input: input, output: @output) do
          loop do
            if needs_draw || @viewport.refresh_needed?
              draw(engine)
              needs_draw = false
            end

            key = reader.read_key(timeout: auto ? [speed, REDRAW_INTERVAL].min : REDRAW_INTERVAL)
            if key.nil?
              if auto && Time.now >= next_auto_at
                auto = false unless advance(engine)
                next_auto_at = Time.now + speed
                needs_draw = true
              end
              next
            end

            case key
            when :enter, :space
              advance(engine)
              needs_draw = true
            when "b"
              engine.step_back
              needs_draw = true
            when "a"
              auto = !auto
              next_auto_at = Time.now + speed
              needs_draw = true
            when "1"
              speed = 0.7
              next_auto_at = Time.now + speed
            when "2"
              speed = 0.35
              next_auto_at = Time.now + speed
            when "3"
              speed = 0.15
              next_auto_at = Time.now + speed
            when "q", :ctrl_c
              break
            end
          end
        end
      ensure
        @viewport.restore if @viewport
      end

      private

      def advance(engine)
        from = engine.state.dup
        step = engine.step_forward
        return nil unless step

        animate_transition(engine, step, from, engine.state)
        step
      end

      def animate_transition(engine, step, from, to)
        return unless @animate

        engine.frames_for(step, from: from, to: to).each do |frame|
          draw_frame(frame, step.description, highlight_scale_for(step))
          sleep 0.04
        end
      end

      def draw(engine)
        step = plan.steps[engine.index]
        message = step ? step.description : summary_text(engine.summary)
        highlight_scale = step ? highlight_scale_for(step) : plan.read_scale
        draw_frame(engine.state, message, highlight_scale)
        Input.raw_puts(@output, "Enter/Space next  b back  a auto  1/2/3 speed  q quit")
      end

      def draw_frame(state, message, highlight_scale)
        @output.print ANSI.clear_screen
        Input.raw_print_lines(@output, @renderer.render(
          state,
          width: @viewport.current_width,
          message: message,
          highlight_scale: highlight_scale
        ))
      end

      def highlight_scale_for(step)
        step&.primitive == :read ? step.scale : nil
      end

      def print_summary(summary)
        @output.puts summary_text(summary)
        @output.puts summary[:place_explanation]
      end

      def summary_text(summary)
        "Read=#{format('%.6g', summary[:read_value])} True=#{format('%.6g', summary[:true_value])} Error=#{format('%.4f', summary[:error_percent])}%"
      end
    end
  end
end
