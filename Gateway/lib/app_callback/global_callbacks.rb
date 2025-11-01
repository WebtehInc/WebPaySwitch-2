module AppCallback
  class GlobalCallbacks
    @@callbacks = []

    def self.load
      return @@callbacks unless @@callbacks.empty?

      Dir[InfoSwitch.root + "/modules/*/config/callbacks*.json"].each do |json_callbacks|
        callbacks_file = File.read(json_callbacks)
        unless callbacks_file.empty? && callbacks_file["callbacks"].empty?
          @@callbacks += JSON.parse(File.read(json_callbacks))["callbacks"]
        end
      end

      @@callbacks
    end

    # this is relevant for tests only
    def self.load_from_path path
      return @@callbacks unless @@callbacks.empty?

      Dir[InfoSwitch.root + path].each do |json_callbacks|
        callbacks_file = File.read(json_callbacks)
        unless callbacks_file.empty? && callbacks_file["callbacks"].empty?
          @@callbacks += JSON.parse(File.read(json_callbacks))["callbacks"]
        end
      end

      @@callbacks
    end

    def self.set callbacks = []
      @@callbacks = callbacks
    end

    def self.get_callbacks
      @@callbacks
    end

  end
end
