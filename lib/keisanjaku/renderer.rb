require_relative "ansi"
require_relative "rule_state"

module Keisanjaku
  class Renderer
    MIN_WIDTH = 60
    DEFAULT_WIDTH = 100
    LABEL_WIDTH = 6

    def initialize(color: true)
      @color = color
    end

    def render(state, width: DEFAULT_WIDTH, message: nil, highlight_scale: nil)
      width = [width.to_i, MIN_WIDTH].max
      rail_width = width - LABEL_WIDTH - 2
      cursor_col = column_for(state.cursor, rail_width)
      highlight_name = highlight_scale&.to_s&.upcase
      lines = []
      lines << border_line(rail_width, :top)
      lines.concat(render_scale("K", state, rail_width, cursor_col, highlight_name))
      lines.concat(render_scale("A", state, rail_width, cursor_col, highlight_name))
      lines << border_line(rail_width, :divider)
      slide_names = state.face == :front ? %w[B CI C] : %w[S T]
      slide_names.each { |name| lines.concat(render_scale(name, state, rail_width, cursor_col, highlight_name)) }
      lines << border_line(rail_width, :divider)
      lines.concat(render_scale("D", state, rail_width, cursor_col, highlight_name))
      lines.concat(render_scale("L", state, rail_width, cursor_col, highlight_name))
      lines << border_line(rail_width, :bottom)
      lines << status_line(state, width, highlight_name)
      lines << ANSI.fit(message.to_s, width) if message
      lines.map { |line| ANSI.fit(line, width) }
    end

    def self.render(state, width: DEFAULT_WIDTH, color: true, message: nil, highlight_scale: nil)
      new(color: color).render(state, width: width, message: message, highlight_scale: highlight_scale)
    end

    private

    def border_line(rail_width, kind)
      left = kind == :top || kind == :bottom ? "+" : "+"
      right = "+"
      label = " " * LABEL_WIDTH
      "#{label}#{left}#{'-' * rail_width}#{right}"
    end

    def render_scale(name, state, rail_width, cursor_col, highlight_name)
      scale = Scale.fetch(name)
      slide_scale = state.slide_scale?(name)
      tick_row = base_row(rail_width, slide_scale, state.slide)
      label_row = base_row(rail_width, slide_scale, state.slide)
      highlight_col = highlight_name == name ? cursor_col : nil

      scale.ticks(rail_width).each do |tick|
        board_pos = slide_scale ? tick[:col].to_f / (rail_width - 1) + state.slide : tick[:col].to_f / (rail_width - 1)
        next unless board_pos >= 0.0 && board_pos <= 1.0

        col = column_for(board_pos, rail_width)
        tick_row[col] = tick_mark(tick[:level])
        write_label(label_row, col, tick[:label]) if tick[:label]
      end

      draw_cursor(tick_row, cursor_col)
      draw_cursor(label_row, cursor_col)
      label = name.rjust(LABEL_WIDTH)
      [
        "#{label}|#{join_row(tick_row, slide_scale, state.slide, rail_width, highlight_col)}|",
        "#{' ' * LABEL_WIDTH}|#{join_row(label_row, slide_scale, state.slide, rail_width, highlight_col)}|"
      ]
    end

    def base_row(rail_width, slide_scale, slide)
      return Array.new(rail_width, " ") unless slide_scale

      Array.new(rail_width) do |index|
        board_pos = index.to_f / (rail_width - 1)
        board_pos >= slide && board_pos <= slide + 1.0 ? "." : " "
      end
    end

    def tick_mark(level)
      case level
      when 0 then "|"
      when 1 then ":"
      else "'"
      end
    end

    def write_label(row, col, label)
      start = [[col - (label.length / 2), 0].max, row.length - label.length].min
      label.each_char.with_index { |char, index| row[start + index] = char }
    end

    def draw_cursor(row, cursor_col)
      row[cursor_col] = ANSI.paint("|", :red, color: @color)
    end

    def join_row(row, slide_scale, slide, rail_width, highlight_col)
      row.each_with_index.map do |cell, index|
        highlighted = highlight_col == index
        inside_slide = slide_scale && inside_slide?(index, slide, rail_width)
        decorate_cell(cell, inside_slide, highlighted)
      end.join
    end

    def decorate_cell(cell, inside_slide, highlighted)
      return ANSI.paint(cell, :yellow, :bold, color: @color) if highlighted
      return cell unless inside_slide
      return cell unless @color

      display = cell == "." ? " " : cell
      ANSI.paint(display, :cyan_bg, color: @color)
    end

    def inside_slide?(index, slide, rail_width)
      board_pos = index.to_f / (rail_width - 1)
      board_pos >= slide && board_pos <= slide + 1.0
    end

    def column_for(pos, rail_width)
      (pos.clamp(0.0, 1.0) * (rail_width - 1)).round
    end

    def status_line(state, width, highlight_name)
      values = state.visible_scale_names.filter_map do |name|
        value = state.read(name)
        next unless value

        text = "#{name}=#{format_value(value)}"
        name == highlight_name ? ANSI.paint(text, :yellow, :bold, color: @color) : text
      end
      ANSI.fit("cursor=#{format('%.4f', state.cursor)} slide=#{format('%+.4f', state.slide)} face=#{state.face} #{values.join(' ')}", width)
    end

    def format_value(value)
      return "--" unless value

      format("%.5g", value)
    end
  end
end
