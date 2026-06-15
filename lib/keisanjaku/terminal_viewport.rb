require "io/console"
require "rbconfig"
require_relative "renderer"

module Keisanjaku
  class TerminalViewport
    POLL_INTERVAL = 0.25

    attr_reader :width

    def initialize(width: nil, provider: nil, poll_interval: POLL_INTERVAL, platform: nil, right_margin: 0, clamp_fixed_width: false)
      @requested_width = width
      @fixed = !width.nil?
      @provider = provider || -> { IO.console&.winsize&.last || Renderer::DEFAULT_WIDTH }
      @poll_interval = poll_interval
      @platform = platform || RbConfig::CONFIG["host_os"]
      @right_margin = [right_margin.to_i, 0].max
      @clamp_fixed_width = clamp_fixed_width
      @dirty = false
      @last_poll = Time.now
      @previous_winch_handler = nil
      @width = normalize_width(target_width)
    end

    def install
      return self if fixed_width?
      return self unless Signal.list.key?("WINCH")
      return self if windows?

      @previous_winch_handler = Signal.trap("WINCH") { @dirty = true }
      self
    rescue ArgumentError
      self
    end

    def restore
      return unless @previous_winch_handler

      Signal.trap("WINCH", @previous_winch_handler)
      @previous_winch_handler = nil
    rescue ArgumentError
      nil
    end

    def current_width
      return width if fixed_width?

      refresh if @dirty || poll_due?
      width
    end

    def refresh_needed?
      return false if fixed_width?

      signaled = @dirty
      return false unless signaled || poll_due?

      previous_width = @width
      refresh
      signaled || previous_width != @width
    end

    def refresh
      @width = normalize_width(target_width)
      @dirty = false
      @last_poll = Time.now
      width
    end

    def fixed_width?
      @fixed && !@clamp_fixed_width
    end

    private

    def target_width
      return usable_width unless @fixed
      return @requested_width.to_i unless @clamp_fixed_width

      [@requested_width.to_i, usable_width].min
    end

    def usable_width
      read_width.to_i - @right_margin
    end

    def read_width
      @provider.call
    rescue StandardError
      Renderer::DEFAULT_WIDTH
    end

    def normalize_width(value)
      [value.to_i, Renderer::MIN_WIDTH].max
    end

    def poll_due?
      return false unless windows?

      Time.now - @last_poll >= @poll_interval
    end

    def windows?
      @platform.match?(/mswin|mingw|cygwin/i)
    end
  end
end
