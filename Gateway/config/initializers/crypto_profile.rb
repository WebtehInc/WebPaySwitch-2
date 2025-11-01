module InfoSwitch

  def self.crypto_profile
    @@crypto_profile ||= begin
      crypto_profile_name = ENV['CRYPTO_PROFILE'] || 'default'

      case crypto_profile_name

        # TMK_TEST clear: 75648c4908ce206d513ef2ae5d3bb0c2 + 75648c4908ce206d
        # TMK_TEST KCV:   8a6515
        #
        # FIXED TMK clear: 8ad310f2f1c8256b98f1405ee97ae5e5 + 8ad310f2f1c8256b
        # FIXED TMK KCV:   388603
        #
        # FIXED PIN key clear: 4fea49267ce69ee6d5fb3207618a4354 + 4fea49267ce69ee6
        # FIXED PIN key KCV:   ba623c
        #
        # BDK for DUKPT: 0123456789ABCDEFFEDCBA9876543210 + 0123456789ABCDEF
        # KCV: 08D7B4

        when 'default'
          {
            crypto_interface: 'crypto',
            fixed_tmk_label: 'tmk_test',
            fixed_tmk: 'tmk_test:rjmyFgG6cMMWiSXe+tC2Wq45shYBunDD',
            fixed_their_tmk: 'rjmyFgG6cMMWiSXe+tC2Wq45shYBunDD', # under tmk_test
            fixed_pin_key: 'tmk_test:rjmyFgG6cMMWiSXe+tC2Wq45shYBunDD:x9GcEb2BKo7OtgILgD16OMfRnBG9gSqO',
            fixed_mifare_cmk: 'tmk_test:j32c06KC8lqAyaZV46yL7Q==',
            fixed_mifare_challenge: 'nXh0F2yE6etuR//jPvgGNA==',

            # in testing
            clear_key_operations: true
          }
        when 'luna'
          {
            crypto_interface: 'luna-crypto',
            fixed_tmk_label: 'tmk_test',
            fixed_tmk: ':j4+jbOOaHh7ns8DM6UbOPw==',
            fixed_pin_key: ':7PeDnd0jyxC0d9e+DDo2WA==',
            fixed_mifare_cmk: ':-(',
            fixed_mifare_challenge: 'nXh0F2yE6etuR//jPvgGNA==',

            # in testing
            clear_key_operations: false
          }
        else
          raise "unknown crypto profile #{crypto_profile_name}"

      end
    end
  end


end
