require_relative "test_helper"

class ScaleTest < Minitest::Test
  include TestSupport

  def test_c_scale_log_position
    assert_in_delta Math.log10(2), Keisanjaku::Scale.fetch("C").position(2), EPS
  end

  def test_ci_scale_is_reversed
    ci = Keisanjaku::Scale.fetch("CI")

    assert_in_delta 1.0 - Math.log10(2), ci.position(2), EPS
    assert_in_delta 2.0, ci.value_at(ci.position(2)), EPS
  end

  def test_a_and_k_decade_splits
    a = Keisanjaku::Scale.fetch("A")
    k = Keisanjaku::Scale.fetch("K")

    assert_in_delta 0.5, a.position(10), EPS
    assert_in_delta 1.0, a.position(100), EPS
    assert_in_delta 1.0 / 3.0, k.position(10), EPS
    assert_in_delta 1.0, k.position(1000), EPS
  end

  def test_l_scale_is_linear
    l = Keisanjaku::Scale.fetch("L")

    assert_in_delta 0.25, l.position(0.25), EPS
    assert_in_delta 0.75, l.value_at(0.75), EPS
  end

  def test_trigonometric_scale_domain_edges
    s = Keisanjaku::Scale.fetch("S")
    t = Keisanjaku::Scale.fetch("T")

    assert_in_delta 0.0, s.position(Keisanjaku::Scale::S_MIN_DEGREES), EPS
    assert_in_delta 1.0, s.position(90), EPS
    assert_in_delta 0.0, t.position(Keisanjaku::Scale::T_MIN_DEGREES), EPS
    assert_in_delta 1.0, t.position(45), EPS
  end

  def test_position_value_round_trips
    samples = {
      "C" => [1, 2, 9.9, 10],
      "D" => [1, 3, 7.5, 10],
      "CI" => [1, 2, 8, 10],
      "A" => [1, 4, 10, 99],
      "B" => [1, 9, 25, 100],
      "K" => [1, 8, 125, 1000],
      "L" => [0, 0.25, 0.9, 1],
      "S" => [Keisanjaku::Scale::S_MIN_DEGREES, 30, 60, 90],
      "T" => [Keisanjaku::Scale::T_MIN_DEGREES, 10, 30, 45]
    }

    samples.each do |name, values|
      scale = Keisanjaku::Scale.fetch(name)
      values.each do |value|
        assert_in_delta value, scale.value_at(scale.position(value)), EPS, "#{name} #{value}"
      end
    end
  end

  def test_rule_state_reads_slide_scale_under_cursor
    state = Keisanjaku::RuleState.new
    state.move_cursor_to("D", 2)
    state.align_slide_index(:left)
    state.move_cursor_to("C", 3)

    assert_in_delta 6.0, state.read("D"), EPS
    assert_in_delta 3.0, state.read("C"), EPS
  end

  def test_ticks_are_inside_requested_width
    ticks = Keisanjaku::Scale.fetch("C").ticks(80)

    refute_empty ticks
    assert ticks.all? { |tick| tick[:col].between?(0, 79) }
  end
end
