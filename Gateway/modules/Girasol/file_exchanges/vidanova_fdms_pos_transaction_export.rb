module Girasol
  class VidanovaFdmsPosTransactionExport
    include Functional

    attr_reader :trx_count

    LINE_LENGTH = 80
    EOL = "\r\n"

    # NO PGP KEY ON VIDANOVA_FDMS_POS
    # VIDANOVA_PGP_KEY = TransactionExport::KeySpec.from_env 'VIDANOVA_PGP_KEY', "#{InfoSwitch.root}/modules/WebtehHR/doc/PBZ/PGP/ispcard_webteh_test.asc:filetransfer@intesasanpaolocard.com"

    TransactionExport::SftpUploader.register_upload_target 'vidanova-fdms-pos', URI.parse(InfoSwitch.get_env('VIDANOVA_SFTP', "ssh://test-scp@test/VIDANOVA/", warn: true))

    class Worker < TransactionExport::Worker
      def call *args
        rv = VidanovaFdmsPosTransactionExport[*args]
        TransactionExport::SftpUploader.perform_async rv[:archive_file_path],   'girasol-encrypted'
        TransactionExport::SftpUploader.perform_async rv[:decrypted_file_path], 'girasol-decrypted' if InfoSwitch.development_system?
        TransactionExport::SftpUploader.perform_async rv[:out_file_path],       'vidanova-fdms-pos'
        rv
      end
    end


    include TransactionExport::Helpers

    alias_method :fl, :force_length
    alias_method :fl!, :force_length!


    def call arg_options = {}
      @acquirer = Acquirer.find_by_logid('vidanova-fdms-pos')
      @options = {time_zone: "Europe/Zagreb"}.merge(arg_options.symbolize_keys)
      @start_time = Time.now.in_time_zone("Europe/Zagreb")

      @time_now = Time.now

      @root = options[:root] || "./tmp"
      FileExchange.get_file_path do |n|
        @nnn = n
        @file_id = "#{Time.now.strftime("%Y%m%d")}#{fl(n, 3)}" # ggggmmddnnn
        @file_name_base = "vidanova_fdms_pos.#{@file_id}"
        path
      end

      @file = File.open(path('trn', permanent: true), 'w')

      @acq_batch_id = options.delete(:acq_batch_id)

      # TRANSACTION SCOPE
      trx_scope_for_admin = Girasol::ScopeBuilderCommonExports.build_scope_for_admin @acquirer, @acq_batch_id

      @scope = TerminalAcquirerSettlement.where(:acquirer_id => @acquirer.id, :acq_batch_id => @acq_batch_id).order(:id)

      @fe_decrypted = FileExchange.register :export, 'Girasol: VidanovaFdmsPos IAB (decrypted)', path('Girasol.decrypted'), trx_scope_for_admin.sql, 'pending' if InfoSwitch.development_system?
      @fe_archive = FileExchange.register :export, 'Girasol: SgsbPos IAB (pgp)', path('Girasol.pgp'), trx_scope_for_admin, 'pending'
      @fe_out = FileExchange.register :export, 'VIDANOVA POS: SgsbPos IAB', path('trn'), trx_scope_for_admin, 'pending', acquirer_id: @acquirer.id

      D "Starting export to file #{File.basename(@file.to_path)}"
      D "  SQL scope: #{@scope.sql}"

      @trx_count = 0
      @sum_amount = 0
      @rec_count = 0
      write_header
      export_result = TransactionExport::IterateBatches[@scope, method(:enqueue_batch), method(:process_batch)]
      write_file_trailer_record

      time_spent = Time.now - @start_time
      @file.try(:close)
      D "Finished, time spent: #{time_spent}, trx count: #{trx_count}, trx/second: #{((trx_count/time_spent).to_f rescue 'NaN')}"

      # ======================= BEGIN: Girasol copy =======================
      infoswitch_encryption_result = encrypt_file Girasol::PGP_KEY, path('trn'), path('Girasol.pgp', permanent: true)

      infoswitch_decryption_result = nil
      if InfoSwitch.development_system?
        infoswitch_decryption_result = decrypt_file WebtehHR::PGP_KEY, path('Girasol.pgp'), path('Girasol.decrypted', permanent: true)
        @fe_decrypted.update_status 'exported', record_count: trx_count, time_spent: time_spent
      end

      @fe_archive.update_status 'exported', record_count: trx_count, time_spent: time_spent
      # ======================= END:   Girasol copy =======================

      # ======================= BEGIN: Vidanova copy ======================
      # NO ENCRYPTION :doublecripes:
      # bank_encryption_result = encrypt_file VIDANOVA_PGP_KEY, path('trn'), path('bth.pgp', permanent: true)
      @fe_out.update_status 'exported', record_count: trx_count, time_spent: time_spent
      # ======================= END:   Vidanova copy ======================

      rv = {
        exporter_class: self.class.name,

        out_file_path: path('trn', permanent: true),
        archive_file_path: path('Girasol.pgp', permanent: true),

        out_file_attributes: @fe_out.try(:values),
        archive_file_attributes: @fe_archive.try(:values),

        time_spent: time_spent,
        trx_count: @trx_count,

        sql: @scope.sql,
        options: options,

        # bank_encryption_result: bank_encryption_result,
        infoswitch_encryption_result: infoswitch_encryption_result,
        infoswitch_decryption_result: infoswitch_decryption_result
      }

      if InfoSwitch.development_system?
        rv.merge!(
          decrypted_file_path: path('Girasol.decrypted', permanent: true),
          decrypted_file_attributes: @fe_decrypted.try(:values),
        )
      end

      if exception
        rv.merge!(
          status: 'error'
        )
      else
        rv.merge!(
          status: 'success'
        )
      end

      D rv.except(:infoswitch_encryption_result, :bank_encryption_result, :infoswitch_decryption_result)

      rv
    rescue Exception => e
      [@fe_decrypted, @fe_archive, @fe_out].compact.each{ |fe| fe.update(status: 'error') }
      raise e
    ensure
      log_and_go{ @file.try(:close) if @file.try(:open?) }
      (all_files.uniq - permanent_files.uniq).each do |fpath|
        D "Wipe #{File.basename fpath}"
        log_and_go{ File.delete(fpath) } if File.exist?(fpath)
      end
    end


    private

    def enqueue_batch batch_ctxs, batch
      scope = Girasol::ScopeBuilderCommonExports.build_scope_for_batch batch

      D "  * batch id #{batch.id} terminal id #{batch.terminal_id} tacq id #{batch.terminal_acquiring_account_id} BATCHID: #{batch.batch_id}"
      D "    SQL scope: #{scope.sql}"

      scope.use_cursor(cursor_name: "batch_export_#{batch.id}", :rows_per_fetch=>1000).each do |t|
        @trx_count += 1
        batch_ctxs << [
          t,
          Concurrent::Future.execute{t.decrypted_sensitive_data}
        ]
      end
    end

    def process_batch batch_ctxs, batch
      return unless batch_ctxs.count > 0

      # TODO: http://stackoverflow.com/questions/39375806/iterating-through-a-lot-of-records-using-sequel-with-an-eager-loaded-associatio
      # eager loading should *just work* with the scopes, yet it doesn't
      tacq = TerminalAcquiringAccount[batch.terminal_acquiring_account_id]

      record_count = 0
      net_batch_amount = 0

      batch_ctxs.each do |ctx|
        record_count += 1
        t = ctx[0]

        if ['refund', 'purchase_rev'].include?(t.acq_transaction_type)
          net_batch_amount -= t.acq_amount.to_i
        else
          net_batch_amount += t.acq_amount.to_i
        end

        decrypted_sensitive_data = ctx[1].value! # Yao: https://github.com/info-sig/InfoSwitch/issues/192
        D "   * #{t.transaction_type.upcase.ljust(8)} (#{t.with_client_tz(t.created_at).strftime("%Y-%m-%d %H:%M:%S")})\t t_id: #{t.id}\t t_PRRN: #{t.reference_number}\t t_ARRN: #{t.acq_reference_number}\t t_amount: #{t.amount} (#{t.currency})\t  #{t.card_data_entry.upcase}\t "

        write_detail_record t, tacq, decrypted_sensitive_data

        write_detail_addendum_record_1(t) if t.acq_amount.to_i > 999999.99

        if t.card_data_entry =~ /emv/
          write_emv_addendum_1 t, tacq, decrypted_sensitive_data
          write_emv_addendum_2 t, tacq, decrypted_sensitive_data
          write_emv_addendum_3 t, tacq, decrypted_sensitive_data
          write_emv_addendum_4 t, tacq, decrypted_sensitive_data
          write_emv_addendum_5 t, tacq, decrypted_sensitive_data
        end
      end

      write_summary_record batch, tacq, net_batch_amount
      @sum_amount += net_batch_amount
    end

    def write_header
      @rec_count += 1

      # { id: 'Tran Code',             format: 'n2' },   # 00
      d = ['00']
      # { id: 'Filler',                format: 'an1' },  #
      d << fl("", 1)
      # { id: 'Bank Identifier',       format: 'an1' },  # +
      d << "+"
      # { id: 'Bank Number',           format: 'an5' },  #
      d << fl("BNUMB", 5)
      # { id: 'Bank Name',             format: 'an10' }, #
      d << fl("BANKNAME", 10)
      # { id: 'Filler',                format: 'an1' },  #
      d << fl("", 1)
      # { id: 'File Creation Date',    format: 'n4' },   # MMDD
      d << "#{@time_now.strftime("%m%d")}"
      # { id: 'Filler',                format: 'an46' }, #
      d << fl("", 46)
      # { id: 'Vendor Indicator',      format: 'an1' },  #
      d << fl("", 1)
      # { id: 'Currency Indicator',    format: 'an1' },  #
      d << fl("", 1)
      # { id: 'Test/Prod',             format: 'an4' },  #
      d << fl("", 4)
      # { id: 'File Type',             format: 'an4' },  #
      d << "C025"

      rv = Gateway::IabGenerator.new(@line_no, Gateway::IabFieldDefinitions::IAB_FILE_HEADER).call(d)
      write_line rv, LINE_LENGTH
    end

    def write_detail_record t, tacq, decrypted_sensitive_data
      @rec_count += 1

      decrypted_sensitive_data ||= {}
      tacq ||= TerminalAcquiringAccount.new

      pan = decrypted_sensitive_data[:pan].to_s
      emv_data = decrypted_sensitive_data[:emv_data]

      t.created_at = t.created_at.in_time_zone("Europe/Zagreb") if t.created_at

      d = []
      #   { id: 'Tran Code',                  format: 'n2' },   # 06 Debit, 07 Credit
      d << build_tran_code(t)
      #   { id: 'Card Type Code',             format: 'an1' },  # MVADSJ9
      d << build_card_type_code(t)
      #   { id: 'Cardholder Number',          format: 'an16' }, #
      d << fl(pan.to_s, 16)
      #   { id: 'Reserved',                   format: 'an1' },  #
      d << fl("", 1)
      #   { id: 'Transaction Date',           format: 'n4' },   # MMDD
      d << t.with_client_tz(t.created_at).strftime("%m%d")
      #   { id: 'Marchant Transaction Indic', format: 'an1' },  # 7,9,space
      d << fl("", 1)
      #   { id: 'Authorization Code',         format: 'an6' },  #
      d << fl(t.approval_code.to_s, 6)
      #   { id: 'MOTO Flag',                  format: 'an1' },  #
      d << fl("", 1)
      #   { id: 'Transaction Amount',         format: 'n8' },   #
      d << fl(t.acq_amount.to_i > 999999.99 ? 0 : t.acq_amount.to_i, 8)
      #   { id: 'ECI Indicator',              format: 'an1' },  #
      d << fl("", 1)
      #   { id: 'Merchant Reference Number',  format: 'an13' }, #
      d << fl(t.acq_reference_number.to_i, 13)
      #   { id: 'Location Store',             format: 'an3' },  #
      d << fl("", 3)
      #   { id: 'Filler',                     format: 'an6' },  #
      d << fl("", 6)
      #   { id: 'Authorization Source',       format: 'an1' },  #
      d << build_authorization_source_code(t)
      #   { id: 'POS Term Capability',        format: 'an1' },  #
      d << build_pos_term_capability(t)
      #   { id: 'POS Entry Mode',             format: 'an1' },  #
      d << build_pos_entry_mode(t)
      #   { id: 'Cardholder ID',              format: 'an1' },  #
      d << build_cardholder_auth_method(t)
      #   { id: 'ACI',                        format: 'an1' },  #
      d << fl("", 1)
      #   { id: 'Filler',                     format: 'n4' },   #
      d << fl(0, 4)
      #   { id: 'Filler',                     format: 'an4' },  #
      d << fl("", 4)
      #   { id: 'Terminal ID',                format: 'an4' },  #
      d << fl("", 4)

      rv = Gateway::IabGenerator.new(@line_no, Gateway::IabFieldDefinitions::IAB_BANKCARD_DETAIL_RECORD).call(d)
      write_line rv, LINE_LENGTH
    end

    def write_detail_addendum_record_1 t
      @rec_count += 1

      d = []
      #   { id: 'Tran Code',                  format: 'n2' },   # 06 Debit, 07 Credit
      d << build_tran_code(t)
      # { id: 'Record Type',               format: 'ans2' }, # <1
      d << '<1'
      # { id: 'Filler',                    format: 'an6'  }, #
      d << fl("", 6)
      # { id: 'Transaction Amount',        format: 'n12'  }, #
      d << fl(t.acq_amount.to_i, 12)
      # { id: 'Filler',                    format: 'an3'  }, #
      d << fl("", 3)
      # { id: 'TokenID',                   format: 'an19' }, #
      d << fl("", 19)
      # { id: 'Filler',                    format: 'an22' }, #
      d << fl("", 22)
      # { id: 'Token Type',                format: 'an4'  }, #
      d << fl("", 4)
      # { id: 'Filler',                    format: 'an10' }, #
      d << fl("", 10)

      rv = Gateway::IabGenerator.new(@line_no, Gateway::IabFieldDefinitions::IAB_BANKCARD_DETAIL_ADDENDUM_RECORD_1).call(d)
      write_line rv, LINE_LENGTH
    end

    def write_emv_addendum_1 t, tacq, decrypted_sensitive_data
      decrypted_sensitive_data ||= {}
      emv_data = decrypted_sensitive_data[:emv_data]

      d = []
      # { id: 'Tran Code',                                format: 'n2'  }, #
      d << build_tran_code(t)
      # { id: 'Record Type',                              format: 'an2' }, # (1
      d << '(1'
      # { id: 'Card Sequence Number',                     format: 'n3'  }, # 5F34
      d <<  fl(emv_data['5F34'].to_i, 3)
      # { id: 'Terminal Transaction Date',                format: 'n6'  }, # 9A
      d <<  fl(emv_data['9A'].to_i, 6)
      # { id: 'Terminal Capability Profile',              format: 'an6' }, # 9F33
      d <<  fl(emv_data['9F33'].to_s, 6)
      # { id: 'Terminal Country Code',                    format: 'n3'  }, # 9F1A
      d <<  fl(emv_data['9F1A'].to_i, 3)
      # { id: 'Transaction Currency Code',                format: 'n3'  }, # 5F2A
      d <<  fl(emv_data['5F2A'].to_i, 3)
      # { id: 'Dedicated File (DF) Name',                 format: 'an32'}, # 84
      d <<  fl(emv_data['84'].to_s, 32)
      # { id: 'Application Transaction Counter',          format: 'an4' }, # 9F36
      d <<  fl(emv_data['9F36'].to_s, 4)
      # { id: 'Application Interchange Profile',          format: 'an4' }, # 82
      d <<  fl(emv_data['82'].to_s, 4)
      # { id: 'Terminal Verification Results',            format: 'an10'}, # 95
      d <<  fl(emv_data['95'].to_s, 10)
      # { id: 'Terminal Application Version Number',      format: 'an4' }, # 9F09
      d <<  fl(emv_data['9F09'].to_s, 4)
      # { id: 'Chip Condition Code',                      format: 'an1' }, #
      d <<  fl('', 1)

      rv = Gateway::IabGenerator.new(@line_no, Gateway::IabFieldDefinitions::IAB_EMV_ADDENDUM_RECORD_1).call(d)
      write_line rv, LINE_LENGTH
    end

    def write_emv_addendum_2 t, tacq, decrypted_sensitive_data
      decrypted_sensitive_data ||= {}
      emv_data = decrypted_sensitive_data[:emv_data]

      d = []
      # { id: 'Tran Code',                                format: 'n2'  }, #
      d << build_tran_code(t)
      # { id: 'Record Type',                              format: 'an2' }, # (2
      d << '(2'
      # { id: 'Cryptogram Amount',                           format: 'n12'  }, # 9F02
      d <<  fl(emv_data['9F02'].to_i, 12)
      # { id: 'Issuer Script 1 Results',                     format: 'an10' }, # 9F5B
      d <<  fl(emv_data['9F5B'].to_s, 10)
      # { id: 'Application Cryptogram',                      format: 'an16' }, # 9F26
      d <<  fl(emv_data['9F26'].to_s, 16)
      # { id: 'Cryptogram Information Data',                 format: 'an2'  }, # 9F27
      d <<  fl(emv_data['9F27'].to_s, 2)
      # { id: 'Transaction Sequence Counter',                format: 'an8'  }, # 9F41
      d <<  fl(emv_data['9F41'].to_s, 8)
      # { id: 'Terminal Serial Number',                      format: 'an8'  }, # 9F1E
      d <<  fl(emv_data['9F1E'].to_s, 8)
      # { id: 'Unpredictable Number',                        format: 'an8'  }, # 9F37
      d <<  fl(emv_data['9F37'].to_s, 8)
      # { id: 'Amount Other',                                format: 'n12'  }, # 9F03
      d <<  fl(emv_data['9F03'].to_i, 12)

      rv = Gateway::IabGenerator.new(@line_no, Gateway::IabFieldDefinitions::IAB_EMV_ADDENDUM_RECORD_2).call(d)
      write_line rv, LINE_LENGTH
    end

    def write_emv_addendum_3 t, tacq, decrypted_sensitive_data
      decrypted_sensitive_data ||= {}
      emv_data = decrypted_sensitive_data[:emv_data]

      d = []
      # { id: 'Tran Code',                                format: 'n2'  }, #
      d << build_tran_code(t)
      # { id: 'Record Type',                              format: 'an2' }, # (3
      d << '(3'
      # { id: 'Issuer Application Data',                     format: 'an64' }, # 9F10
      d <<  fl(emv_data['9F10'].to_s, 64)
      # { id: 'Transaction Type',                            format: 'n2'   }, # 9C
      d <<  fl(emv_data['9C'].to_i, 2)
      # { id: 'Cardholder Verification Method Results',      format: 'an6'  }, # 9F34
      d <<  fl(emv_data['9F34'].to_s, 6)
      # { id: 'Terminal Type',                               format: 'an2'  }, # 9F35
      d <<  fl(emv_data['9F35'].to_s, 2)
      # { id: 'Transaction Category Code',                   format: 'an1'  }, # 9F53
      d <<  fl(emv_data['9F53'].to_s, 1)
      # { id: 'Filler',                                      format: 'an1'  }, #
      d <<  fl('', 1)

      rv = Gateway::IabGenerator.new(@line_no, Gateway::IabFieldDefinitions::IAB_EMV_ADDENDUM_RECORD_3).call(d)
      write_line rv, LINE_LENGTH
    end

    def write_emv_addendum_4 t, tacq, decrypted_sensitive_data
      decrypted_sensitive_data ||= {}
      emv_data = decrypted_sensitive_data[:emv_data]

      d = []
      # { id: 'Tran Code',                                format: 'n2'  }, #
      d << build_tran_code(t)
      # { id: 'Record Type',                              format: 'an2' }, # (4
      d << '(4'
      # { id: 'Issuer Authentication Data',                  format: 'an32' }, # 91
      d <<  fl(emv_data['91'].to_s, 32)
      # { id: 'Form Factor Indicator',                       format: 'an8'  }, # 9F6E
      d <<  fl(emv_data['9F6E'].to_s, 8)
      # { id: 'Application Expiration Date',                 format: 'n4'   }, # 5F24
      d <<  fl(emv_data['5F24'].to_i, 4)
      # { id: 'Application Identifier',                      format: 'an32' }, # Discover/Diners/US JCB
      d <<  fl('', 32)

      rv = Gateway::IabGenerator.new(@line_no, Gateway::IabFieldDefinitions::IAB_EMV_ADDENDUM_RECORD_4).call(d)
      write_line rv, LINE_LENGTH
    end

    def write_emv_addendum_5 t, tacq, decrypted_sensitive_data
      decrypted_sensitive_data ||= {}
      emv_data = decrypted_sensitive_data[:emv_data]

      d = []
      # { id: 'Tran Code',                                format: 'n2'  }, #
      d << build_tran_code(t)
      # { id: 'Record Type',                              format: 'an2' }, # (5
      d << '(5'
      # { id: 'Authorization Response Code',                 format: 'an2'  }, #
      d <<  fl(t.acq_response_code, 2)
      # { id: 'POS Terminal Capability',                     format: 'an1'  }, #
      d <<  fl('5', 1) # Terminal supports Contact Chip, Contactless  Chip, and Magnetic Stripe.
      # { id: 'POS Entry Mode',                              format: 'an2'  }, #
      d <<  fl(build_pos_entry_mode(t).to_i, 2)
      # { id: 'Application Usage Control',                   format: 'an4'  }, # Discover/Diners/US JCB
      d <<  fl('', 4)
      # { id: 'Issuer Script Result',                        format: 'an50' }, # Discover/Diners/US JCB
      d <<  fl('', 50)
      # { id: 'Filler',                                      format: 'an17' }, # Discover/Diners/US JCB
      d <<  fl('', 17)

      rv = Gateway::IabGenerator.new(@line_no, Gateway::IabFieldDefinitions::IAB_EMV_ADDENDUM_RECORD_5).call(d)
      write_line rv, LINE_LENGTH
    end

    def write_summary_record b, tacq, net_batch_amount
      @rec_count += 1

      tc = net_batch_amount >= 0 ? '70' : '71'

      # { id: 'Tran Code',             format: 'n2' },   # 70 / 71
      d = [tc]
      # { id: 'Filler',                format: 'an1' },  #
      d << fl("", 1)
      # { id: 'Merchant Number',       format: 'an11' }, # Assigned by FDMS
      d << fl(tacq.mid.to_i, 11)
      # { id: 'Filler',                format: 'an14' }, #
      d << fl("", 14)
      # { id: 'Net Sales Amount',      format: 'n12' },  #
      d << fl(net_batch_amount.abs, 12)
      # { id: 'Filler',                format: 'an40' }, #
      d << fl("", 40)

      rv = Gateway::IabGenerator.new(@line_no, Gateway::IabFieldDefinitions::IAB_SUMMARY_RECORD).call(d)
      write_line rv, LINE_LENGTH
    end

    def write_file_trailer_record
      @rec_count += 1

      tc = @sum_amount >= 0 ? '80' : '85'

      # { id: 'Tran Code',             format: 'n2' },   # 80 / 85
      d = [tc]
      # { id: 'Filler',                format: 'an32' }, #
      d << fl("", 32)
      # { id: 'File Total Amount',     format: 'n15' },  #
      d << fl(@sum_amount.abs, 15)
      # { id: 'File Record Count',     format: 'n7' },   #
      d << fl(@rec_count, 7)
      # { id: 'Filler',                format: 'an24' }, #
      d << fl("", 24)

      rv = Gateway::IabGenerator.new(@line_no, Gateway::IabFieldDefinitions::IAB_FILE_TRAILER_RECORD).call(d)
      write_line rv, LINE_LENGTH
    end

    def write_line s, len = nil
      write_to_file s, len
      write_to_file EOL, nil
    end

    def build_tran_code t
      # 06 Debit, 07 Credit
      if ['refund', 'purchase_rev'].include?(t.acq_transaction_type)
        '06'
      else
        '07'
      end
    end

    def build_card_type_code t
      case t.cc_brand
      when 'visa'
        'V'
      when 'master'
        'M'
      when 'maestro'
        'M'
      when 'amex'
        'A'
      when 'diners'
        'D'
      when 'discover'
        'Q'
      when 'fallback_cless'
        'S'
      when 'JCB'
        'J'
      else
        raise "unhandled card brand #{t.cc_brand}"
      end
    end

    def visa?
      ctx.cc_helper.brand == 'visa'
    end

    def master?
      ctx.cc_helper.brand == 'master' || ctx.cc_helper.brand == 'maestro'
    end

    def amex?
      ctx.cc_helper.brand == 'amex'
    end

    def jcb?
      ctx.cc_helper.brand == 'jcb'
    end

    def diners?
      ctx.cc_helper.brand == 'diners'
    end

    def discover?
      ctx.cc_helper.brand == 'discover'
    end

    def build_authorization_source_code t
      if t.voice_referral_rrn
        'D'
      elsif t.offline
        'E'
      else
        '5'
      end
    end

    def build_pos_term_capability t
      case t.card_data_entry
      when 'emv'
        '5'
      else
        ' '
      end
    end

    def build_pos_entry_mode t
      case t.card_data_entry
      when 'magstripe'
        '6'
      when 'emv'
        '5'
      when 'emv_cless'
        '7'
      else
        '1'
      end
    end

    def build_cardholder_auth_method(t)
      if t.cardholder_authentication =~ /pin/
        ' '
      elsif t.cardholder_authentication =~ /signature/
        '1'
      else
        ' '
      end
    end

  end
end
