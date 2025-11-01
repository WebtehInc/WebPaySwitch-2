module SequelExtension
  class CustomAttributesAccessor
    extend ClassFunctional

    class AccessorAlreadyDefined < StandardError; end
    class CustomAttributesWrongType < StandardError; end

    def self.call klass, *args
      options = args.last.is_a?(Hash) ? args.pop : {}
      hash_field = options[:custom_attributes_field] ||= :custom_attributes
      ns = options.delete(:namespace)
      prefix_arg = options.delete(:prefix)
      no_predicate = options.delete(:no_predicate)
      default = options.delete(:default)

      share_with_super = options.delete(:share_with_super)

      my_module = Module.new

      prefix = case prefix_arg
                 when true
                   "#{ns}_"
                 when String, Symbol
                   "#{prefix_arg}_"
                 else
                   ''
               end

      args.each do |attr_wo_ns|
        attribute_name = "#{prefix}#{attr_wo_ns}"

        if klass.instance_methods.include?(attribute_name.to_sym)
          if !share_with_super
            existing_method = klass.new.method(attribute_name) rescue nil
            already_defined_message = existing_method ?
              "#{prefix}#{attr_wo_ns} is already defined by #{existing_method.owner} at #{existing_method.source_location}" :
              "#{prefix}#{attr_wo_ns} is already defined!"

            raise AccessorAlreadyDefined.new(already_defined_message)
          end
        else
          # else, define an attribute, it will make things easier with active model attrs
          # klass.attr_accessor attribute_name

        end

        my_module.define_method attribute_name do
          rv = (send(hash_field) || HashWithIndifferentAccess.new).dig(*[ns.try(:to_s), attr_wo_ns.to_s].compact)

          if share_with_super && rv.nil?
            rv = super()
          end

          if default and !rv
            rv = default.call
          end

          rv
        end

        my_module.define_method "#{attribute_name}=" do |arg|
          send("#{hash_field}=", HashWithIndifferentAccess.new) unless send(hash_field)

          if ns
            send(hash_field)[ns.to_s] = HashWithIndifferentAccess.new unless send(hash_field)[ns]
            send(hash_field)[ns.to_s][attr_wo_ns.to_s] = arg
          else
            send(hash_field)[attr_wo_ns.to_s] = arg
          end

          super(arg) if share_with_super

          arg
        end

        unless no_predicate
          my_module.define_method "#{attribute_name}?" do
            !!send(attribute_name)
          end
        end
      end


      klass.prepend my_module
    end

  end
end
