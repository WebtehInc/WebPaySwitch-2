module ActiveRecord
  # hook registry runner enables us to inject hooks (validations, etc) into the ActiveRecord model
  # But we can define those hooks outside of the class itself (in modules)
  class HookRegistryRunner
    extend ClassFunctional

    def self.call object, hook_method
      # object is usually ActiveRecord model, which must provide class method :hook_registry
      # that method returns instance of ModuleRegistry
      hook_registry = object.class.hook_registry
      object_class = object.class
      # puts "Running hook_registry :validate on #{object_class} #{object.inspect}"

      hook_registry.each do |hook_name, hook_class|
        # Rails.logger.debug("  * #{hook_name}")
        # TODO: Merchant.validate merchant ???
        hook_class.send(hook_method, object) if hook_class.respond_to?(hook_method)
      end
    end
  end
end
