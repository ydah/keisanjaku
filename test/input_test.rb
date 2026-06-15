require_relative "test_helper"

class InputTest < Minitest::Test
  FakeInput = Class.new do
    def raw
      yield
    end
  end

  FakeOutput = Class.new do
    attr_reader :text

    def initialize
      @text = +""
    end

    def print(value)
      @text << value
    end

    def flush; end
  end

  def test_decodes_arrow_sequences
    assert_equal :up, Keisanjaku::Input.decode_sequence("\e[A")
    assert_equal :down, Keisanjaku::Input.decode_sequence("\e[B")
    assert_equal :right, Keisanjaku::Input.decode_sequence("\e[C")
    assert_equal :left, Keisanjaku::Input.decode_sequence("\e[D")
  end

  def test_decodes_control_keys
    assert_equal :enter, Keisanjaku::Input.decode_sequence("\r")
    assert_equal :tab, Keisanjaku::Input.decode_sequence("\t")
    assert_equal :space, Keisanjaku::Input.decode_sequence(" ")
    assert_equal :ctrl_c, Keisanjaku::Input.decode_sequence("\u0003")
  end

  def test_regular_key_passes_through
    assert_equal "h", Keisanjaku::Input.decode_sequence("h")
  end

  def test_with_raw_restores_cursor_and_clears_screen
    output = FakeOutput.new

    Keisanjaku::Input.with_raw(input: FakeInput.new, output: output) { output.print "body" }

    assert_includes output.text, Keisanjaku::ANSI.hide_cursor
    assert_includes output.text, Keisanjaku::ANSI.clear_screen
    assert_includes output.text, Keisanjaku::ANSI.show_cursor
  end

  def test_raw_print_lines_uses_carriage_return_line_feed
    output = FakeOutput.new

    Keisanjaku::Input.raw_print_lines(output, ["a", "b"])

    assert_equal "a\r\nb\r\n", output.text
  end
end
