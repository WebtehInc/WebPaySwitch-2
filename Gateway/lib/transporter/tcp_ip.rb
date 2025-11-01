module Transporter
  class TcpIp

    include Functional

    require 'timeout'
    require 'socket'

    # this send payload over socket to given host
    # it returns raw response or exception object
    # raw_response and time_spent is set for host class
    def call(endpoint, options = {})
      options = options.dup
      start_time = Time.now
      secure_logger = options.delete(:secure_logger)
      options[:timeout] ||= 30
      payload = options.delete(:payload)

      address = endpoint.split(':').first
      port = endpoint.split(':').last

      sock = nil

      Timeout::timeout(options[:timeout]) do

        secure_logger&.log("REQUEST #{self.class.name}: >>#{payload}<<")

        if ::InfoSig.env == :test && !$online_transporter_in_tests
          raw_response = FakerForTests[host: endpoint, body: payload, options: options]

        else
          sock = Socket.tcp(address, port, connect_timeout: options[:timeout]/2)

          # check if communication requires 2ByteMSB Header
          if options[:header].to_s == '2b msb'
            sock.write(set_header_2b_msb(payload))
            header = sock.recv(2)
            header = header.unpack('n')
            raw_response = sock.recv(header[0])
          else
            sock.write(payload)
            raw_response = sock.recv(2000)
          end
        end

        secure_logger&.log("RESPONSE #{self.class.name}: >>#{raw_response}<<")

        # return raw_response
        return raw_response.to_s

      end

    rescue Exception => e # handle exceptions quietly
      raise e

    ensure
      time_spent = Time.now - start_time
      unless sock.nil? or sock.closed?
        sock.flush
        sock.close
      end
    end

    # set 2BMSB payload header
    def set_header_2b_msb(payload)
      # initialize an array that contains payload length
      # array is forced because ruby can pack only arrays
      payload_length_array = []
      payload_length_array[0] = payload.size
      # get the header from pack method
      header = payload_length_array.pack('n')
      # concatenate header and payload and return that
      header + payload
    end

  end
end
