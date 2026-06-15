require "digest"
require_relative "test_helper"

class RendererTest < Minitest::Test
  def test_render_lines_have_consistent_visible_width
    lines = Keisanjaku::Renderer.render(Keisanjaku::RuleState.new(slide: 0.3, cursor: 0.477), width: 80, color: false)

    assert_equal [80], lines.map { |line| Keisanjaku::ANSI.visible_width(line) }.uniq
  end

  def test_front_shift_snapshot
    state = Keisanjaku::RuleState.new(slide: 0.3, cursor: 0.477, face: :front)

    assert_equal "cd603143d8e10feaf037c034be7eb172e0f3e9401c5d46eff0c8f90956056112", snapshot_hash(state)
  end

  def test_back_face_snapshot
    state = Keisanjaku::RuleState.new(slide: 0.0, cursor: 0.5, face: :back)

    assert_equal "4202734cef33c7c20a4a73e90b684abaff5901f3c790a2398b3251f9d4499a65", snapshot_hash(state)
  end

  def test_cursor_shift_snapshot
    state = Keisanjaku::RuleState.new(slide: -0.25, cursor: 0.8, face: :front)

    assert_equal "8b9618955beb39660fd42343b4ca0b344af6af7211527d241dd2cfc9c23341fb", snapshot_hash(state)
  end

  def test_color_render_includes_slide_background_and_highlight
    state = Keisanjaku::RuleState.new(slide: 0.0, cursor: 0.5, face: :front)
    output = without_no_color do
      Keisanjaku::Renderer.render(state, width: 80, color: true, highlight_scale: "D").join("\n")
    end

    assert_includes output, "\e[46m"
    assert_includes output, "\e[33;1m"
  end

  def test_ambiguous_math_symbols_are_counted_conservatively
    assert_equal 2, Keisanjaku::ANSI.visible_width("×")
    assert_equal 2, Keisanjaku::ANSI.visible_width("÷")
  end

  private

  def without_no_color
    previous = ENV.delete("NO_COLOR")
    yield
  ensure
    ENV["NO_COLOR"] = previous if previous
  end

  def snapshot_hash(state)
    lines = Keisanjaku::Renderer.render(state, width: 80, color: false)
    Digest::SHA256.hexdigest(lines.join("\n"))
  end
end
