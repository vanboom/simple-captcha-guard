require "vips"
require "securerandom"
require "base64"
require "stringio"

module SimpleCaptchaGuard
  class Captcha
    WIDTH = 180
    HEIGHT = 60
    BG_COLOR = Array.new(3, 245).freeze
    FG_COLOR = Array.new(3, 30).freeze
    LINE_COLOR = Array.new(3, 110).freeze
  
    BASE_INDEX = Vips::Image.xyz(WIDTH, HEIGHT).freeze
    BASE_X = BASE_INDEX.extract_band(0).freeze
    BASE_Y = BASE_INDEX.extract_band(1).freeze
    CHARSET = %w[A C D E F G H J K M N P Q R T U V W X Y].freeze

    attr_reader :code

    def initialize(length = 5)
      @code = Array.new(length) { CHARSET[SecureRandom.random_number(CHARSET.length)]}.join
    end

    def generate_image
      markup = code.to_s.chars.map { |c| "<span rise='#{rand(-4500..4500)}'>#{c}</span>" }.join(" ")
      text_mask = Vips::Image.text(markup, font: "Sans Bold 24", dpi: 96)
  
      if text_mask.width > WIDTH - 8
        text_mask = text_mask.resize((WIDTH - 8).to_f / text_mask.width)
      end
  
      x_off = ((WIDTH - text_mask.width) / 2).clamp(4, WIDTH - 10)
      y_off = ((HEIGHT - text_mask.height) / 2).clamp(4, HEIGHT - 10)
      padded_mask = text_mask.embed(x_off, y_off, WIDTH, HEIGHT)
  
      bg = Vips::Image.black(WIDTH, HEIGHT, bands: 3) + BG_COLOR
      fg = Vips::Image.black(WIDTH, HEIGHT, bands: 3) + FG_COLOR
      img = padded_mask.ifthenelse(fg, bg, blend: true)
  
      4.times do
        img = img.draw_line(
          LINE_COLOR,
          rand(0..40), rand(0...HEIGHT),
          rand(140...WIDTH), rand(0...HEIGHT)
        )
      end
      freq = rand(12.0..18.0)
      amp = rand(2.5..4.0)
      x_map = BASE_X + (BASE_Y / freq).sin * amp
      y_map = BASE_Y + (BASE_X / (freq * 1.5)).cos * (amp * 0.8)
      img = img.mapim(x_map.bandjoin(y_map), background: BG_COLOR)
  
      noise = Vips::Image.gaussnoise(WIDTH, HEIGHT, sigma: 44)
      img = (img + noise).cast(:uchar).gaussblur(0.6)
  
      # Return raw PNG binary blob to match what captcha_tag expects
      img.write_to_buffer(".png[compression=1]")
    end
  end
end
