class Acquirer
  class CreateMock
    extend ClassFunctional

    def self.call logid, options = {}
      EnforceType[logid, String]
      rv = Acquirer.find_by_logid logid
      return rv if rv

      attrs = {
        logid: logid,
        issuer_logid_csv: logid,
        business_date: '00000000',
        pin_key_label: 'encdb_test',
        manages_link_uptime: false,
        jsecmodule_node: 'jsecmodule',
        jsecmodule_url: "https://jsecmodule.wii.me/#{logid}",
      }

      if logid =~ /xml-sim/
        gw = "Gw#{logid.underscore.camelcase}"
        attrs.merge!(
          gateway:      gw,
          dcc_provider: gw,
          jsecmodule_url: "http://localhost:8080/#{logid}",
        )
      end
      rv = Acquirer.create(attrs.merge(options))

      rv
    end


  end
end
