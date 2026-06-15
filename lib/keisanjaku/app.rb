require "optparse"
require "io/console"
require_relative "version"
require_relative "renderer"
require_relative "parser"
require_relative "planner"
require_relative "engine"
require_relative "terminal_viewport"
require_relative "modes/sandbox"
require_relative "modes/demo"
require_relative "modes/drill"

module Keisanjaku
  class App
    def initialize(argv, input: $stdin, output: $stdout, error: $stderr)
      @argv = argv.dup
      @input = input
      @output = output
      @error = error
      @options = {
        color: ENV["NO_COLOR"].nil?,
        animate: true,
        width: nil,
        tolerance: 1.0,
        slide: 0.0,
        cursor: 0.0,
        face: :front
      }
    end

    def run
      parse_options
      return print_version if @options[:version]
      return render_only if @options[:render_only]
      return key_test if @options[:key_test]
      return run_demo(@options[:demo]) if @options[:demo]
      return run_drill if @options[:drill]
      return run_sandbox if @options[:sandbox]

      expression = @argv.join(" ").strip
      return run_demo(expression) unless expression.empty?

      run_menu
    rescue ParseError, ScaleError, OptionParser::ParseError => e
      @error.puts "keisanjaku: #{e.message}"
      1
    end

    private

    def parse_options
      parser = OptionParser.new do |opts|
        opts.banner = "Usage: keisanjaku [options] [expression]"
        opts.on("--version", "Print version") { @options[:version] = true }
        opts.on("--no-color", "Disable ANSI colors") { @options[:color] = false }
        opts.on("--no-anim", "Disable animation") { @options[:animate] = false }
        opts.on("--width=N", Integer, "Render width") { |value| @options[:width] = value }
        opts.on("--tolerance=X", Float, "Drill tolerance percent") { |value| @options[:tolerance] = value }
        opts.on("--render-only", "Render one frame and exit") { @options[:render_only] = true }
        opts.on("--slide=X", Float, "Initial slide offset") { |value| @options[:slide] = value }
        opts.on("--cursor=X", Float, "Initial cursor position") { |value| @options[:cursor] = value }
        opts.on("--face=FACE", "front or back") { |value| @options[:face] = value.to_sym }
        opts.on("--key-test", "Print decoded key names") { @options[:key_test] = true }
        opts.on("--demo=EXPR", "Run demo for expression") { |value| @options[:demo] = value }
        opts.on("--sandbox", "Start sandbox mode") { @options[:sandbox] = true }
        opts.on("--drill", "Start drill mode") { @options[:drill] = true }
      end
      parser.parse!(@argv)
    end

    def print_version
      @output.puts "keisanjaku #{VERSION}"
      0
    end

    def render_only
      state = RuleState.new(slide: @options[:slide], cursor: @options[:cursor], face: @options[:face])
      Renderer.render(state, width: @options[:width] || terminal_width, color: @options[:color]).each { |line| @output.puts line }
      0
    end

    def key_test
      reader = Input.new(@input)
      Input.with_raw(input: @input, output: @output) do
        loop do
          key = reader.read_key
          Input.raw_puts(@output, key.inspect)
          break if key == "q" || key == :ctrl_c
        end
      end
      0
    end

    def run_demo(expression)
      mode = Modes::Demo.new(expression, width: @options[:width], color: @options[:color], animate: @options[:animate], output: @output)
      if @input.tty? && @options[:animate]
        mode.run_interactive(input: @input)
      else
        mode.run_noninteractive
      end
      0
    end

    def run_sandbox
      Modes::Sandbox.new(width: @options[:width], color: @options[:color], output: @output).run(input: @input)
      0
    end

    def run_drill
      Modes::Drill.new(
        width: @options[:width],
        color: @options[:color],
        tolerance_percent: @options[:tolerance],
        output: @output
      ).run(input: @input)
      0
    end

    def run_menu
      return run_sandbox unless @input.tty?

      @output.puts "keisanjaku"
      @output.puts "1 Sandbox"
      @output.puts "2 Demo"
      @output.puts "3 Drill"
      @output.print "> "
      choice = @input.gets&.strip
      case choice
      when "1" then run_sandbox
      when "2"
        @output.print "expr> "
        run_demo(@input.gets&.strip.to_s)
      when "3" then run_drill
      else 0
      end
    end

    def terminal_width
      IO.console&.winsize&.last || Renderer::DEFAULT_WIDTH
    rescue StandardError
      Renderer::DEFAULT_WIDTH
    end
  end
end
