class Terminal
  class Clone
    include Functional

    def call src_t
      dest_t = nil

      ActiveRecord::Base.transaction do
        dest_t = src_t.dup

        dest_t.status = 'inactive'
        dest_t.name = "Clone of #{src_t.name} (ID #{src_t.id})"
        dest_t.authenticity_token = nil
        dest_t.secret = SecureRandom.base64(36)
        dest_t.last_configure_terminal_at = nil
        dest_t.parameter_version_terminal = nil
        dest_t.application_version = nil
        dest_t.parameter_version_host = 0
        dest_t.batch_id = 1

        dest_t.save!

        src_t.terminal_acquiring_accounts.order(:id).each do |src_tacq|
          dest_tacq = src_tacq.dup

          dest_tacq.terminal_id = dest_t.id
          dest_tacq.status = 'inactive'
          dest_tacq.batch_id = 1

          dest_tacq.save!

          dest_tacq
        end
      end
      dest_t.reload

      {
        status: 'approved',
        terminal: dest_t
      }
    end

  end
end
