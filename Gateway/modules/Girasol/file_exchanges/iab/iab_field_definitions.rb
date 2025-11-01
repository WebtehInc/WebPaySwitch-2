module Gateway
  module IabFieldDefinitions

    IAB_FILE_HEADER = [
      { id: 'Tran Code',             format: 'n2' },   # 00
      { id: 'Filler',                format: 'an1' },  #
      { id: 'Bank Identifier',       format: 'an1' },  # +
      { id: 'Bank Number',           format: 'an5' },  #
      { id: 'Bank Name',             format: 'an10' }, #
      { id: 'Filler',                format: 'an1' },  #
      { id: 'File Creation Date',    format: 'n4' },   # MMDD
      { id: 'Filler',                format: 'an46' }, #
      { id: 'Vendor Indicator',      format: 'an1' },  #
      { id: 'Currency Indicator',    format: 'an1' },  #
      { id: 'Test/Prod',             format: 'an4' },  #
      { id: 'File Type',             format: 'an4' },  #
    ]

    IAB_BANKCARD_DETAIL_RECORD = [
      { id: 'Tran Code',                  format: 'n2' },   # 06 Debit, 07 Credit
      { id: 'Card Type Code',             format: 'an1' },  # MVADSJ9
      { id: 'Cardholder Number',          format: 'an16' }, #
      { id: 'Reserved',                   format: 'an1' },  #
      { id: 'Transaction Date',           format: 'n4' },   # MMDD
      { id: 'Marchant Transaction Indic', format: 'an1' },  # 7,9,space
      { id: 'Authorization Code',         format: 'an6' },  #
      { id: 'MOTO Flag',                  format: 'an1' },  #
      { id: 'Transaction Amount',         format: 'n8' },   #
      { id: 'ECI Indicator',              format: 'an1' },  #
      { id: 'Merchant Reference Number',  format: 'an13' }, #
      { id: 'Location Store',             format: 'an3' },  #
      { id: 'Filler',                     format: 'an6' },  #
      { id: 'Authorization Source',       format: 'an1' },  #
      { id: 'POS Term Capability',        format: 'an1' },  #
      { id: 'POS Entry Mode',             format: 'an1' },  #
      { id: 'Cardholder ID',              format: 'an1' },  #
      { id: 'ACI',                        format: 'an1' },  #
      { id: 'Filler',                     format: 'n4' },   #
      { id: 'Filler',                     format: 'an4' },  #
      { id: 'Terminal ID',                format: 'an4' },  #
    ]

    IAB_BANKCARD_DETAIL_ADDENDUM_RECORD_1 = [
      { id: 'Tran Code',                 format: 'n2'   }, #
      { id: 'Record Type',               format: 'ans2' }, # <1
      { id: 'Filler',                    format: 'an6'  }, #
      { id: 'Transaction Amount',        format: 'n12'  }, #
      { id: 'Filler',                    format: 'an3'  }, #
      { id: 'TokenID',                   format: 'an19' }, #
      { id: 'Filler',                    format: 'an22' }, #
      { id: 'Token Type',                format: 'an4'  }, #
      { id: 'Filler',                    format: 'an10' }, #
    ]

    IAB_EMV_ADDENDUM_RECORD_1 = [
      { id: 'Tran Code',                                format: 'n2'  }, #
      { id: 'Record Type',                              format: 'an2' }, # (1
      { id: 'Card Sequence Number',                     format: 'n3'  }, # 5F34
      { id: 'Terminal Transaction Date',                format: 'n6'  }, # 9A
      { id: 'Terminal Capability Profile',              format: 'an6' }, # 9F33
      { id: 'Terminal Country Code',                    format: 'n3'  }, # 9F1A
      { id: 'Transaction Currency Code',                format: 'n3'  }, # 5F2A
      { id: 'Dedicated File (DF) Name',                 format: 'an32'}, # 84
      { id: 'Application Transaction Counter',          format: 'an4' }, # 9F36
      { id: 'Application Interchange Profile',          format: 'an4' }, # 82
      { id: 'Terminal Verification Results',            format: 'an10'}, # 95
      { id: 'Terminal Application Version Number',      format: 'an4' }, # 9F09
      { id: 'Chip Condition Code',                      format: 'an1' }, #
    ]

    IAB_EMV_ADDENDUM_RECORD_2 = [
      { id: 'Tran Code',                                   format: 'n2'   }, #
      { id: 'Record Type',                                 format: 'an2'  }, # (2
      { id: 'Cryptogram Amount',                           format: 'n12'  }, # 9F02
      { id: 'Issuer Script 1 Results',                     format: 'an10' }, # 9F5B
      { id: 'Application Cryptogram',                      format: 'an16' }, # 9F26
      { id: 'Cryptogram Information Data',                 format: 'an2'  }, # 9F27
      { id: 'Transaction Sequence Counter',                format: 'an8'  }, # 9F41
      { id: 'Terminal Serial Number',                      format: 'an8'  }, # 9F1E
      { id: 'Unpredictable Number',                        format: 'an8'  }, # 9F37
      { id: 'Amount Other',                                format: 'n12'  }, # 9F03
    ]

    IAB_EMV_ADDENDUM_RECORD_3 = [
      { id: 'Tran Code',                                   format: 'n2'   }, #
      { id: 'Record Type',                                 format: 'an2'  }, # (3
      { id: 'Issuer Application Data',                     format: 'an64' }, # 9F10
      { id: 'Transaction Type',                            format: 'n2'   }, # 9C
      { id: 'Cardholder Verification Method Results',      format: 'an6'  }, # 9F34
      { id: 'Terminal Type',                               format: 'an2'  }, # 9F35
      { id: 'Transaction Category Code',                   format: 'an1'  }, # 9F53
      { id: 'Filler',                                      format: 'an1'  }, #
    ]

    IAB_EMV_ADDENDUM_RECORD_4 = [
      { id: 'Tran Code',                                   format: 'n2'   }, #
      { id: 'Record Type',                                 format: 'an2'  }, # (4
      { id: 'Issuer Authentication Data',                  format: 'an32' }, # 91
      { id: 'Form Factor Indicator',                       format: 'an8'  }, # 9F6E
      { id: 'Application Expiration Date',                 format: 'n4'   }, # 5F24
      { id: 'Application Identifier',                      format: 'an32' }, # Discover/Diners/US JCB
    ]

    IAB_EMV_ADDENDUM_RECORD_5 = [
      { id: 'Tran Code',                                   format: 'n2'   }, #
      { id: 'Record Type',                                 format: 'an2'  }, # (5
      { id: 'Authorization Response Code',                 format: 'an2'  }, #
      { id: 'POS Terminal Capability',                     format: 'an1'  }, #
      { id: 'POS Entry Mode',                              format: 'an2'  }, #
      { id: 'Application Usage Control',                   format: 'an4'  }, # Discover/Diners/US JCB
      { id: 'Issuer Script Result',                        format: 'an50' }, # Discover/Diners/US JCB
      { id: 'Filler',                                      format: 'an17' }, # Discover/Diners/US JCB
    ]

    IAB_SUMMARY_RECORD = [
      { id: 'Tran Code',             format: 'n2' },   # 70 / 71
      { id: 'Filler',                format: 'an1' },  #
      { id: 'Merchant Number',       format: 'an11' }, # Assigned by FDMS
      { id: 'Filler',                format: 'an14' }, #
      { id: 'Net Sales Amount',      format: 'n12' },  #
      { id: 'Filler',                format: 'an40' }, #
    ]

    IAB_FILE_TRAILER_RECORD = [
      { id: 'Tran Code',             format: 'n2' },   # 80 / 85
      { id: 'Filler',                format: 'an32' }, #
      { id: 'File Total Amount',     format: 'n15' },  #
      { id: 'File Record Count',     format: 'n7' },   #
      { id: 'Filler',                format: 'an24' }, #
    ]

  end
end
