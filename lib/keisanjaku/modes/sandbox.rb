require_relative "../input"
require_relative "../procedure"
require_relative "../renderer"
require_relative "../terminal_viewport"

module Keisanjaku
  module Modes
    class Sandbox
      COARSE = 0.01
      FINE = 0.001
      REDRAW_INTERVAL = 0.1

      SandboxResult = Struct.new(:actions, :answer, :quit, keyword_init: true)

      attr_reader :state, :target, :actions

      def initialize(width: nil, color: true, output: $stdout, prompt: nil, answer_entry: false, viewport: nil, procedure_plan: nil)
        @state = RuleState.new(cursor: Scale.fetch("D").position(1.0))
        @target = :slide
        @show_values = true
        @viewport = viewport || TerminalViewport.new(width: width, right_margin: 1, clamp_fixed_width: true)
        @renderer = Renderer.new(color: color)
        @output = output
        @prompt = prompt
        @answer_entry = answer_entry
        @answer = +""
        @actions = []
        @procedure_capture = procedure_plan ? ProcedureCapture.new(procedure_plan) : nil
      end

      def handle_key(key)
        return handle_answer_key(key) if @answer_entry && answer_key?(key)

        result = case key
        when "q", :ctrl_c
          :quit
        when "h"
          record(:slide_move)
          move_slide(-COARSE)
        when "l"
          record(:slide_move)
          move_slide(COARSE)
        when "H", ","
          record(:slide_move)
          move_slide(-FINE)
        when "L", "."
          record(:slide_move)
          move_slide(FINE)
        when "c", "j", "k"
          record(:select_target)
          @target = target == :slide ? :cursor : :slide
        when :left
          record_selected_move
          move_selected(-COARSE)
        when :right
          record_selected_move
          move_selected(COARSE)
        when :tab
          record(:flip)
          state.flip!
        when "?"
          @show_values = !@show_values
        when "r"
          record(:reset)
          @state = RuleState.new
        end
        capture_procedure unless result == :quit
        result
      end

      def run(input: $stdin)
        reader = Input.new(input)
        @viewport.install
        needs_draw = true
        quit = false
        Input.with_raw(input: input, output: @output) do
          loop do
            if needs_draw || @viewport.refresh_needed?
              draw
              needs_draw = false
            end
            key = reader.read_key(timeout: REDRAW_INTERVAL)
            next unless key

            result = handle_key(key)
            quit = result == :quit
            break if quit || result == :done

            needs_draw = true
          end
        end
        SandboxResult.new(actions: actions, answer: @answer.empty? ? nil : @answer, quit: quit)
      ensure
        @viewport.restore if @viewport
      end

      private

      def answer_key?(key)
        key == :enter ||
          key == :backspace ||
          key.is_a?(String) && key.match?(/\A[0-9.eE+-]\z/)
      end

      def handle_answer_key(key)
        case key
        when :enter
          record(:read)
          capture_procedure(trigger: :read)
          :done
        when :backspace
          @answer.chop!
          nil
        else
          @answer << key
          nil
        end
      end

      def record(action)
        @actions << action
      end

      def capture_procedure(trigger: nil)
        return unless @procedure_capture

        before = @procedure_capture.events.length
        @procedure_capture.record_satisfied!(state, trigger: trigger)
        @actions.concat(@procedure_capture.events.drop(before))
      end

      def record_selected_move
        record(target == :slide ? :slide_move : :cursor_move)
      end

      def move_slide(delta)
        state.slide = state.slide + delta
      end

      def move_selected(delta)
        if target == :slide
          move_slide(delta)
        else
          state.cursor = state.cursor + delta
        end
      end

      def draw
        guide = "Sandbox target=#{target} keys: h/l slide H/L fine arrows selected Tab flip ? values r reset q quit"
        answer = @answer_entry ? "answer=#{@answer.empty? ? '_' : @answer} Enter=submit Backspace=edit" : nil
        message = [@prompt, answer, guide].compact.join("  ")
        @output.print ANSI.clear_screen
        @renderer.render(state, width: @viewport.current_width, message: @show_values ? message : "Sandbox values hidden").each do |line|
          Input.raw_puts(@output, line)
        end
      end
    end
  end
end
