class Terminal
  class GenerateTmk
    extend ClassFunctional

    def self.call terminal_resolvable, options = {}
      t = Terminal.resolve(terminal_resolvable) || raise("couldn't find terminal!")

      their_key = options.delete(:their_key)
      rsa_public_key = options.delete(:rsa_public_key)

      tmk_rv = t.crypto.generate_keys_for_export(
        our_key: t.crypto.default_tmk_key_label, their_key: their_key, rsa_public_key: rsa_public_key
      )

      rv = SafeHash.new(
        tmk_key_pos: tmk_rv[:their],
        tmk_key_kcv: tmk_rv[:kcv]
      )
      t.set_key(:tmk, value: tmk_rv[:our], kcv: tmk_rv[:kcv])

      InfoSwitch.log.info({domain: self.to_s}.merge(rv))

      rv
    end
  end
end
