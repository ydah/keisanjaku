$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))

require "minitest/autorun"
require "keisanjaku"

module TestSupport
  EPS = 1e-9

  def assert_relative_error(expected, actual, max_percent)
    error = ((actual - expected) / expected * 100.0).abs
    assert_operator error, :<=, max_percent
  end
end
