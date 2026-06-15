require_relative "../drill"
require_relative "../terminal_viewport"
require_relative "demo"
require_relative "sandbox"

module Keisanjaku
  module Modes
    class Drill
      def initialize(width: nil, color: true, tolerance_percent: 1.0, output: $stdout)
        @width = width
        @color = color
        @generator = QuestionGenerator.new
        @judge = Judge.new(tolerance_percent: tolerance_percent)
        @procedure_checker = ProcedureChecker.new
        @output = output
        @score = 0
        @streak = 0
        @started_at = Time.now
      end

      def run(input: $stdin)
        operations = choose_operations(input)
        loop do
          question = @generator.next_question(operation: operations.sample)
          puts_fitted(question.prompt)
          attempt = operate_before_answer(input, question)
          break if attempt == :quit
          next if attempt == :next

          answer = attempt.answer || read_text_answer(input)
          break if answer.nil? || answer == "q"

          if answer == "g"
            show_demo(question)
            next
          end

          judge_answer(answer, question, attempt)
        end
      end

      private

      def choose_operations(input)
        puts_fitted("出題範囲を選択してください。空欄/all で全範囲。")
        OperationSelector.menu_lines(display_width).each { |line| puts_fitted(line) }
        @output.print "range> "
        selection = input.gets
        @output.puts unless input.tty?
        OperationSelector.parse(selection)
      end

      def operate_before_answer(input, question)
        return ProcedureAttempt.new(actions: [], used_model: false) unless input.tty?

        loop do
          puts_fitted("operate: Enter/o 操作+回答  s text answer  g demo  q quit")
          @output.print "> "
          choice = input.gets&.strip
          return :quit if choice.nil? || choice == "q"
          return ProcedureAttempt.new(actions: [], used_model: false) if choice == "s"
          if choice == "g"
            show_demo(question)
            return ProcedureAttempt.new(actions: [], used_model: true)
          end
          return run_operation_workspace(input, question) if choice.empty? || choice == "o"
        end
      end

      def run_operation_workspace(input, question)
        plan = Planner.compile(Parser.parse(question.expression), expression: question.expression)
        sandbox = Modes::Sandbox.new(
          width: @width,
          color: @color,
          output: @output,
          prompt: question.prompt,
          answer_entry: true,
          procedure_plan: plan
        )
        result = sandbox.run(input: input)
        return :quit if result.quit

        ProcedureAttempt.new(actions: result.actions, used_model: false, answer: result.answer)
      end

      def show_demo(question)
        Modes::Demo.new(question.expression, width: @width, color: @color, animate: false, output: @output).run_noninteractive
      end

      def judge_answer(answer, question, attempt)
        if @judge.correct?(answer, question.true_value)
          @score += 1
          @streak += 1
          @output.puts "OK score=#{@score} streak=#{@streak} procedure=#{procedure_result(question, attempt)} elapsed=#{elapsed}s"
        else
          @streak = 0
          error = @judge.relative_error_percent(answer, question.true_value)
          @output.puts "NG true=#{format('%.6g', question.true_value)} error=#{format('%.3f', error)}%"
        end
      rescue ArgumentError
        @output.puts "数値を入力してください"
      end

      def read_text_answer(input)
        @output.print "answer (g demo, q quit)> "
        input.gets&.strip
      end

      def puts_fitted(text)
        @output.puts ANSI.fit(text, display_width)
      end

      def display_width
        @display_width ||= TerminalViewport.new(width: @width, right_margin: 1, clamp_fixed_width: true).current_width
      end

      def elapsed
        (Time.now - @started_at).round(1)
      end

      def procedure_result(question, attempt)
        plan = Planner.compile(Parser.parse(question.expression), expression: question.expression)
        @procedure_checker.matches?(plan, attempt) ? "matched" : "unchecked"
      end
    end
  end
end
