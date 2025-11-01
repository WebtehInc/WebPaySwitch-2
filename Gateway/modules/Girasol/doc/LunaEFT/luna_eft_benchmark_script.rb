class LunaEftClient
  Thread.abort_on_exception = true

  class ErrorResponse < RuntimeError; end

  include Gateway::Helpers::IsoUtil

  attr_reader :systans, :receiver_thread

  def initialize
    @conn = TCPSocket.new('localhost', 17400)
    @systans = Concurrent::Hash.new
    @conn_write_mutex = Mutex.new

    @receiver_thread = Thread.new do
      while true
        response_header = conn_read(6)
        sleep(0.01) and next if response_header == nil

        response_length = response_header[-2..-1].unpack('n').first
        response_message = conn_read(response_length)

        puts "RESPONSE: " + to_hex(response_header) + " " + to_hex(response_message)

        systan = to_hex(response_header[2...4])
        @systans[systan][:response] = response_message
      end
    end
  end

  def api_call msg = [ "EE0408", "00", "02", "" ]
    systan = transmit msg

    sleep 0.01 until @systans[systan][:response]

    mti = @systans[systan][:mti]
    response_message = @systans[systan][:response]

    response_code = to_hex(response_message[mti.length/2])

    if response_code != '00'
      return ErrorResponse.new("RC #{response_code.upcase}: #{RESP_CODES[response_code.upcase]}")
    else
      return to_hex(response_message)
    end
  end

  def close
    @conn.close
  end

  def conn_read *args
    @conn.read *args
  end

  def conn_write *args
    @conn_write_mutex.synchronize do
      @conn.write *args
    end
  end

  def transmit msg
    # Concurrent::Future.execute do
    systan = SecureRandom.random_bytes(2)
    joined_msg = msg.join
    mti = msg.first
    @systans[to_hex(systan)] = { created_at: Time.now, mti: mti, response: nil }

    raw_msg_with_header =
      from_hex("01" + "01") +                       # STO (0x01) + Version (0x01)
        systan +                                      # Systan
        [joined_msg.length/2].pack("n") +             # 2B MSB header
        from_hex(joined_msg)                          # message

    puts "REQUEST:  #{to_hex(raw_msg_with_header[0...6])} #{to_hex(raw_msg_with_header[6..-1])}"
    conn_write(raw_msg_with_header)

    to_hex(systan)
    # end
  end


  private


  RESP_CODES = {
    '00' => 'No error',
    '01' => 'DES Fault (system disabled)',
    '02' => 'Illegal Function Code.  Either, PIN mailing, or Log archiving is not enabled on console.  Function is disabled in console.',
    '03' => 'Incorrect message length',
    '04' => 'Invalid data in message: Character not in range (0-9, A-F)',
    '05' => 'Invalid key index: Index not defined, key with this Index not stored or incorrect key length',
    '06' => 'Invalid PIN format specifier: only AS/ANSI = 1 & IBM 3624 = 3 specified',
    '07' => 'PIN format error: PIN does not comply with the AS2805.3 1985 specification, is in an invalid IBM 3624 format, or is in an invalid Docutel format',
    '08' => 'Verification failure',
    '09' => 'Contents of key memory destroyed: e.g. the Luna EFT was tampered or all Keys deleted',
    '0A' => 'Uninitiated key accessed. Key or decimalization table (DT) is not stored in the Luna EFT.',
    '0B' => 'Checklength Error. Customer PIN length is less than the minimum PVK length or less than Checklen in function.',
    '0C' => 'Inconsistent Request Fields: inconsistent field size.',
    '0F' => 'Invalid VISA Index. Invalid VISA PIN verification key indicator.',
    '10' => 'Internal Error',
    '11' => 'Errlog file does not exist',
    '12' => 'Errlog internal error',
    '13' => 'Errlog request length invalid',
    '14' => 'Errlog file number invalid',
    '15' => 'Errlog index number invalid',
    '16' => 'Errlog date time invalid',
    '17' => 'Errlog before/after flag invalid',
    '19' => 'Unsupported key type',
    '1A' => 'Duplicate key or record',
    '20' => 'Invalid key specifier length',
    '21' => 'Unsupported key specifier',
    '22' => 'Invalid key specifier content',
    '23' => 'Invalid key specifier format',
    '24' => 'Invalid Function Modifier. Invalid = 00',
    '25' => 'Invalid key attributes',
    '27' => 'Hash process failed',
    '28' => 'Invalid key type',
    '29' => 'Unsupported triple Des index',
    '30' => 'Invalid administrator signature',
    '32' => 'No administration session',
    '33' => 'Invalid file type',
    '34' => 'Invalid signature',
    '35' => 'KKL disabled',
    '36' => 'No PIN pad',
    '37' => 'Pin pad timeout',
    '39' => 'Public key pair not available',
    '3A' => 'Public key pair generating',
    '3B' => 'RSA cipher error',
    '40' => 'Unsupported HSM stored SEED key',
    '50' => 'Invalid variant scheme',
    # '50' => 'Invalid SDF',
    '51' => 'Invalid hash indicator',
    '52' => 'Invalid public key algorithm',
    '53' => 'Public key pair incompatible',
    '54' => 'RSA key length error',
    '60' => 'Software already Loaded',
    '61' => 'Software being loaded from CD ROM',
    '62' => 'Software data segment too large',
    '63' => 'Invalid offset value',
    '64' => 'Software loading not initiated',
    '65' => 'Unsupported file id',
    '66' => 'Unsupported control id',
    '67' => 'Software image is being verified',
    '70' => 'Invalid PIN block flag',
    '71' => 'Invalid PIN block random padding',
    '72' => 'Invalid PIN block delimiter',
    '73' => 'Invalid PIN block RB',
    '74' => 'Invalid PIN block. Random number invalid',
    '75' => 'Invalid PIN block RA',
    '76' => 'Invalid PIN Block PIN',
    '77' => 'Invalid PIN Block PIN length',
    '78' => 'PIN Block format disabled or requested reformatting not allowed',
    '79' => 'Validation data check failed',
    '7F' => 'Invalid print token',
    '80' => 'OAEP decode error',
    '81' => 'OAEP invalid header byte',
    '82' => 'OAEP invalid PIN block',
    '83' => 'OAEP invalid random number',
    '84' => 'OAEP message too long',
    '90' => 'General printer error',
    'F0' => 'Zero length PIN',
    '91' => 'Invalid key block version Id',
    '92' => 'Key block key authentication failure',
    '93' => 'Invalid key usage',
    '94' => 'Invalid algorithms',
    '95' => 'Invalid mode of use',
    '96' => 'Invalid version number',
    '97' => 'Invalid export flag',
    '98' => 'Invalid key length',
    '99' => 'Invalid reserve field',
    '9A' => 'Invalid number of optional block',
    '9B' => 'Invalid optional block header',
    '9C' => 'Repeated optional block',
    '9D' => 'Invalid key block',
    '9E' => 'Invalid padding indicator',
    '9F' => 'PIN generation failure',
    'A0' => 'PIN brute force attack detected',
    'A1' => 'Key translation not permitted',
    'A2' => 'Exportability not permitted',
  }

end
