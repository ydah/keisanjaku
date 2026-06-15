require_relative "scale"

module Keisanjaku
  class RuleState
    FRONT_SLIDE_SCALES = %w[B CI C].freeze
    BACK_SLIDE_SCALES = %w[S T].freeze
    FIXED_SCALES = %w[K A D L].freeze
    SLIDE_SCALES = (FRONT_SLIDE_SCALES + BACK_SLIDE_SCALES).freeze

    attr_reader :slide, :cursor, :face

    def initialize(slide: 0.0, cursor: 0.0, face: :front)
      self.slide = slide
      self.cursor = cursor
      self.face = face
    end

    def slide=(value)
      @slide = Float(value).clamp(-1.0, 1.0)
    end

    def cursor=(value)
      @cursor = Float(value).clamp(0.0, 1.0)
    end

    def face=(value)
      symbol = value.to_sym
      raise ArgumentError, "face must be :front or :back" unless %i[front back].include?(symbol)

      @face = symbol
    end

    def dup
      self.class.new(slide: slide, cursor: cursor, face: face)
    end

    def read(scale_name)
      scale = Scale.fetch(scale_name)
      pos = local_position_for(scale.name)
      return nil unless pos && pos >= -1e-12 && pos <= 1.0 + 1e-12

      scale.value_at(pos.clamp(0.0, 1.0))
    rescue ScaleError
      nil
    end

    def visible_scale_names
      face == :front ? %w[K A B CI C D L] : %w[K A S T D L]
    end

    def board_position(scale_name, value)
      scale = Scale.fetch(scale_name)
      local = scale.position(value)
      slide_scale?(scale.name) ? local + slide : local
    end

    def move_cursor_to(scale_name, value)
      self.cursor = board_position(scale_name, value)
    end

    def align_slide_index(side)
      self.slide = cursor - index_position(side)
    end

    def align_slide_value(scale_name, value)
      scale = Scale.fetch(scale_name)
      raise ScaleError, "#{scale.name} is not on the slide" unless slide_scale?(scale.name)

      self.slide = cursor - scale.position(value)
    end

    def flip!
      self.face = face == :front ? :back : :front
    end

    def slide_scale?(scale_name)
      SLIDE_SCALES.include?(scale_name.to_s.upcase)
    end

    def local_position_for(scale_name)
      name = scale_name.to_s.upcase
      slide_scale?(name) ? cursor - slide : cursor
    end

    private

    def index_position(side)
      case side
      when :left, "left", 1, "1"
        0.0
      when :right, "right", 10, "10"
        1.0
      else
        raise ArgumentError, "unknown slide index side: #{side}"
      end
    end
  end
end
