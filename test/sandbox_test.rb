require_relative "test_helper"
require "stringio"

class SandboxTest < Minitest::Test
  FakeInput = Class.new do
    def initialize(keys)
      @keys = keys.dup
    end

    def raw
      yield
    end

    def wait_readable(_timeout)
      !@keys.empty?
    end

    def getch
      @keys.shift
    end
  end

  def test_answer_entry_finishes_inside_sandbox
    output = StringIO.new
    sandbox = Keisanjaku::Modes::Sandbox.new(width: 80, color: false, output: output, answer_entry: true)

    result = sandbox.run(input: FakeInput.new(["1", ".", "5", "\r"]))

    assert_equal "1.5", result.answer
    assert_equal [:read], result.actions
    refute result.quit
  end

  def test_regular_quit_marks_result
    output = StringIO.new
    sandbox = Keisanjaku::Modes::Sandbox.new(width: 80, color: false, output: output)

    result = sandbox.run(input: FakeInput.new(["q"]))

    assert result.quit
  end

  def test_raw_mode_draw_uses_crlf_line_endings
    output = StringIO.new
    sandbox = Keisanjaku::Modes::Sandbox.new(width: 80, color: false, output: output)

    sandbox.run(input: FakeInput.new(["q"]))

    assert_includes output.string, "\r\n"
    refute_match(/(?<!\r)\n/, output.string)
  end
end
