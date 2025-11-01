module QrCodeHelper

  # TODO: you'll need this to work! And it doesn't compile on CentOS,
  #
  #       See https://github.com/middagj/quirc-ruby/issues/2
  #
  # so for now we're not using it

  # -# reader
  # -gem 'quirc', git: 'https://github.com/info-sig/quirc-ruby', branch: 'BN/fix_centos_builds' # until https://github.com/middagj/quirc-ruby/issues/2 is resolved
  def decode qr_image_binary
    qr_image = ChunkyPNG::Image.from_blob(qr_image_binary)
    Quirc.decode(qr_image).first.payload
  end

  extend self
end
