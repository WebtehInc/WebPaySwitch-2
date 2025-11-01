class Girasol::VidanovaFdms
  class De63TableDefs

    T14_VISA = [
      { id: 'ACI (Authorization Character. Ind.)', format: 'AN1' },
      { id: 'Tran ID (Provided by Issuer)', format: 'AN15' },
      { id: 'Validation Code (Provided by Issuer)', format: 'AN4' },
      { id: 'Market Specific Data Indicator', format: 'AN1' },
      { id: 'RPS', format: 'AN1' },
      { id: 'First Authorized Amount', format: 'AN12' },
      { id: 'Total Authorized Amount', format: 'AN12' }
    ]

    T14_MASTER = [
      { id: "ACI", format: "AN1" },
      { id: "BankNET Date ", format: "AN4" },
      { id: "BankNET Reference", format: "AN9" },
      { id: "Filler", format: "AN2" },
      { id: "CVC Error Code", format: "AN1" },
      { id: "POS Entry Mode Change", format: "AN1" },
      { id: "Transaction Edit Error Code", format: "AN1" },
      { id: "Filler", format: "AN1" },
      { id: "Market Specific Data Indicator", format: "AN1" },
      { id: "Filler", format: "AN13" },
      { id: "Total Authorization Amount", format: "AN12" }
    ]

    # Only for ACI = I
    T14_MASTER_ADJUSTMENT = [
      { id: "ACI", format: "AN1" },
      { id: "BankNET Date ", format: "AN4" },
      { id: "BankNET Reference", format: "AN9" },
      { id: "Filler", format: "AN2" },
      { id: "CVC Error Code", format: "AN1" },
      { id: "POS Entry Mode Change", format: "AN1" },
      { id: "Transaction Edit Error Code", format: "AN1" },
      { id: "Filler", format: "AN1" },
      { id: "Market Specific Data Indicator", format: "AN1" },
      { id: "Filler", format: "AN13" },
      { id: "Total Authorization Amount", format: "AN12" },
      { id: "Additional MC Settlement Date", format: "AN4" },
      { id: "Additional MC BankNet Ref No", format: "AN9" },
    ]

    T14_AMEX = [
      { id: "American Express Indicator", format: "AN1" },
      { id: "Tran ID ", format: "AN15" },
      { id: "Filler", format: "AN6" },
      { id: "POS Data", format: "AN12" },
      { id: "Filler", format: "AN12" },
    ]

    T20_VISA = [
      { id: "Folio Number", format: "AN12" },
      { id: "Room Number", format: "AN6" },
      { id: "Reference Number", format: "AN9" },
      { id: "Program Indicator", format: "AN1" },
      { id: "Arrival Date", format: "AN4" },
      { id: "Departure Date", format: "AN4" },
      { id: "Room Rate (Whole $ amount)", format: "AN12" },
      { id: "Cardholder Name", format: "AN26" },
      { id: "Duration", format: "N2" },
      { id: "Filler", format: "AN1" },
      { id: "Extra Charges", format: "AN6" },
      { id: "Visa No Show", format: "AN1" },
    ]

      T69 = [
      { id: "Version", format: "AN2" },
      { id: "Number of Entries", format: "AN1" },
      { id: "Visa ID (First Occurrence)", format: "B1" },
      { id: "Agent Unique ID (First Occurrence) ", format: "AN5" },
      { id: "Visa AUAR (First Occurrence)", format: "B6" },
      { id: "TPP ID (First Occurrence)", format: "AN6" },
    ]

    T59 = [
        { id: "UCAF", format: "AN1" },
        { id: "UCAF Data", format: "B64" },
    ]

    T60 = [
        { id: "Moto EC Indic", format: "AN2" },
    ]

    T65 = [
        { id: "Version", format: "AN1" },
        { id: "CAVV", format: "B40" },
        { id: "TAVV", format: "B40" },
    ]

    # Version 2 Usage — Additional Account/Amount Information Support
    T68 = [
        { id: "Version", format: "AN1" },
        { id: "Balance Information Capability", format: "AN1" },
        { id: "Partial Authorization Approval Capability", format: "AN1" },
    ]

    # (Table VI) Visa Compliance Field Identifier Table
    # For US domiciled merchant and US issued cards as well as Canadian domiciled merchants and Canadian issued cards.
    # HAVE TO SEND EMPTY TABLE IN REQUEST
    TVI = [
    ]

    # {5.4.40.67. Bit 63 — }"(Table EV) EMV Compliance DataUsage: 0100, 0110, 0200, 0210, 0400, 0410
    # The following table has been developed to return EMV specific response data not defined in other tables.
    # This table follows the Field Identifier Structure (FID) defined above.
    # For 0100 and 0200 authorization request processing, the fixed header portion of the EMV Table is sent in
    # on the request message from the POS Device as a trigger that the device can receive the ‘EV’ table in the
    # 0110 or 0210 response message if applicable.
    # HAVE TO SEND EMPTY TABLE IN REQUEST
    TEV = [
    ]

    T70_CAPTURE = [
      { id: "Version", format: "AN2" },
      { id: "Original Auth Amount", format: "AN12" }
    ]
  end
end
