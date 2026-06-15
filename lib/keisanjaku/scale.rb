module Keisanjaku
  class ScaleError < ArgumentError; end

  class Scale
    DEGREE = Math::PI / 180.0
    S_MIN_DEGREES = Math.asin(0.1) / DEGREE
    T_MIN_DEGREES = Math.atan(0.1) / DEGREE

    attr_reader :name, :kind, :decades

    def initialize(name, kind:, decades: 1)
      @name = name.to_s.upcase
      @kind = kind
      @decades = decades
    end

    def position(value)
      numeric = Float(value)
      pos = case kind
            when :log
              require_range(numeric, 1.0, 10.0)
              Math.log10(numeric)
            when :inverse_log
              require_range(numeric, 1.0, 10.0)
              1.0 - Math.log10(numeric)
            when :power
              require_range(numeric, 1.0, 10.0**decades)
              Math.log10(numeric) / decades
            when :linear
              require_range(numeric, 0.0, 1.0)
              numeric
            when :sin
              require_range(numeric, S_MIN_DEGREES, 90.0)
              Math.log10(10.0 * Math.sin(numeric * DEGREE))
            when :tan
              require_range(numeric, T_MIN_DEGREES, 45.0)
              Math.log10(10.0 * Math.tan(numeric * DEGREE))
            else
              raise ScaleError, "unknown scale kind: #{kind}"
            end
      clamp_unit(pos)
    end

    def value_at(pos)
      numeric = clamp_unit(Float(pos))
      case kind
      when :log
        10.0**numeric
      when :inverse_log
        10.0**(1.0 - numeric)
      when :power
        10.0**(decades * numeric)
      when :linear
        numeric
      when :sin
        Math.asin((10.0**numeric) / 10.0) / DEGREE
      when :tan
        Math.atan((10.0**numeric) / 10.0) / DEGREE
      else
        raise ScaleError, "unknown scale kind: #{kind}"
      end
    end

    def ticks(width)
      case kind
      when :log, :inverse_log
        log_ticks(width)
      when :power
        power_ticks(width)
      when :linear
        linear_ticks(width)
      when :sin
        trigonometric_ticks(:sin, width)
      when :tan
        trigonometric_ticks(:tan, width)
      else
        []
      end
    end

    def self.fetch(name)
      key = name.to_s.upcase
      SCALES.fetch(key) { raise ScaleError, "unknown scale: #{name}" }
    end

    def self.names
      SCALES.keys
    end

    private

    def require_range(value, min, max)
      return if value >= min - 1e-12 && value <= max + 1e-12

      raise ScaleError, "#{name} value #{value} is outside #{min}..#{max}"
    end

    def clamp_unit(pos)
      return 0.0 if pos.abs < 1e-12
      return 1.0 if (pos - 1.0).abs < 1e-12
      return pos if pos >= 0.0 && pos <= 1.0

      raise ScaleError, "#{name} position #{pos} is outside 0..1"
    end

    def add_tick(ticks, width, pos, label, level)
      col = (clamp_unit(pos) * (width - 1)).round
      current = ticks[col]
      if current.nil? || level < current[:level]
        ticks[col] = { col: col, label: label, level: level }
      end
    end

    def log_ticks(width)
      ticks = {}
      if width >= 90
        (10..99).each do |n|
          value = n / 10.0
          level = (n % 10).zero? || n == 10 ? 0 : 2
          label = level.zero? ? major_log_label(value) : nil
          add_tick(ticks, width, position(value), label, level)
        end
      else
        (2..18).each do |n|
          value = n / 2.0
          level = value == value.floor ? 0 : 1
          label = level.zero? ? major_log_label(value) : nil
          add_tick(ticks, width, position(value), label, level)
        end
      end
      add_tick(ticks, width, position(10.0), "1", 0)
      ticks.values.sort_by { |tick| tick[:col] }
    end

    def major_log_label(value)
      rounded = value.round
      rounded == 10 ? "1" : rounded.to_s
    end

    def power_ticks(width)
      ticks = {}
      (0...decades).each do |decade|
        base = 10**decade
        (1..9).each do |n|
          value = base * n
          add_tick(ticks, width, position(value), n.to_s, 0)
          next if width < 90 || n == 9

          add_tick(ticks, width, position(value + base * 0.5), nil, 1)
        end
      end
      add_tick(ticks, width, position(10.0**decades), "1", 0)
      ticks.values.sort_by { |tick| tick[:col] }
    end

    def linear_ticks(width)
      ticks = {}
      step = width >= 90 ? 0.05 : 0.1
      count = (1.0 / step).round
      (0..count).each do |n|
        value = n * step
        major = (value * 10).round == value * 10
        label = if major
                  value.zero? ? "0" : (value == 1.0 ? "1" : format(".%d", (value * 10).round))
                end
        add_tick(ticks, width, position(value), label, major ? 0 : 1)
      end
      ticks.values.sort_by { |tick| tick[:col] }
    end

    def trigonometric_ticks(type, width)
      values = if type == :sin
                 [S_MIN_DEGREES, 6, 10, 15, 20, 30, 45, 60, 90]
               else
                 [T_MIN_DEGREES, 6, 10, 15, 20, 30, 45]
               end
      ticks = {}
      values.each do |value|
        label = value == values.first ? "5.7" : value.round.to_s
        add_tick(ticks, width, position(value), label, 0)
      end
      if width >= 90
        max = type == :sin ? 90 : 45
        (6..max).each do |degree|
          next if values.any? { |value| (value - degree).abs < 1e-9 }

          add_tick(ticks, width, position(degree), nil, 2)
        end
      end
      ticks.values.sort_by { |tick| tick[:col] }
    end
  end

  Scale::SCALES = {
    "K" => Scale.new("K", kind: :power, decades: 3),
    "A" => Scale.new("A", kind: :power, decades: 2),
    "B" => Scale.new("B", kind: :power, decades: 2),
    "CI" => Scale.new("CI", kind: :inverse_log),
    "C" => Scale.new("C", kind: :log),
    "S" => Scale.new("S", kind: :sin),
    "T" => Scale.new("T", kind: :tan),
    "D" => Scale.new("D", kind: :log),
    "L" => Scale.new("L", kind: :linear)
  }.freeze
end
