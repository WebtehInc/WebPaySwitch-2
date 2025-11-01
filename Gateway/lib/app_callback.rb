module AppCallback

  def self.registry
    @registry ||= ModuleRegistry.new
  end

end

# require the implementations
InfoSwitch.require_files "./app/app_callback/*.rb"
