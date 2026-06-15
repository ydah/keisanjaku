require_relative "test_helper"

class TerminalViewportTest < Minitest::Test
  def test_fixed_width_does_not_poll_provider
    calls = 0
    viewport = Keisanjaku::TerminalViewport.new(width: 80, provider: -> { calls += 1; 120 })

    assert_equal 80, viewport.current_width
    assert_equal 0, calls
  end

  def test_refresh_reads_provider_and_enforces_minimum
    width = 40
    viewport = Keisanjaku::TerminalViewport.new(provider: -> { width })

    assert_equal Keisanjaku::Renderer::MIN_WIDTH, viewport.current_width
    width = 120
    assert_equal 120, viewport.refresh
  end

  def test_windows_polling_detects_width_change
    width = 80
    viewport = Keisanjaku::TerminalViewport.new(
      provider: -> { width },
      poll_interval: 0.0,
      platform: "mingw"
    )

    refute viewport.refresh_needed?
    width = 100
    assert viewport.refresh_needed?
    assert_equal 100, viewport.current_width
  end

  def test_right_margin_leaves_last_column_free
    viewport = Keisanjaku::TerminalViewport.new(provider: -> { 80 }, right_margin: 1)

    assert_equal 79, viewport.current_width
  end

  def test_clamped_fixed_width_tracks_terminal_limit
    width = 80
    viewport = Keisanjaku::TerminalViewport.new(
      width: 120,
      provider: -> { width },
      right_margin: 1,
      clamp_fixed_width: true,
      poll_interval: 0.0,
      platform: "mingw"
    )

    assert_equal 79, viewport.current_width
    width = 140
    assert viewport.refresh_needed?
    assert_equal 120, viewport.current_width
  end
end
