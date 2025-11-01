class String
  def color
    ColoredString.new(self)
  end

  # example usage:
  #
  #   pry(main)> "ašbđcčdćežfŠgĐhČiĆjŽk".to_ascii
  #   => "asb?ccdcezfSg?hCiCjZk"
  #
  def to_ascii
    I18n.transliterate(self, locale: 'en').force_encoding('ASCII-8BIT')
  end
end
