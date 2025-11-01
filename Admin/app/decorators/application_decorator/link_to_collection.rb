class ApplicationDecorator
  class LinkToCollection
    include Functional

    def call model, resource_name, options = {}
      caption = options.delete(:caption) || resource_name.to_s.humanize
      polymorphic = options.delete(:polymorphic).try(:to_s)
      foreign_key = options.delete(:foreign_key) || "#{model.class.to_s.underscore}_id"
      primary_key = options.delete(:primary_key) || 'id'
      count = nil

      primary_key_value = model.send(primary_key)

      controller = options.delete(:controller) || "admin/#{resource_name.to_s.pluralize}"

      action = options.delete(:action) || 'index'
      scope = options.delete(:scope)

      search = options.delete(:search)
      unless search
        if polymorphic
          search = { "#{polymorphic}_id_equals" => primary_key_value, "#{polymorphic}_type_equals" => model.class.to_s }
        else
          raise "can't resolve proper search hash for #{resource_name}" unless resource_name.to_s.classify.constantize.column_names.include?(foreign_key)
          count = options.has_key?(:count) ? options[:count] : true
          search = { "#{foreign_key}_equals" => primary_key_value }
        end
      end

      caption += " (#{model.send(resource_name.to_s.pluralize).count})" if count

      link_to_options = {controller: controller, action: action, :q => search}
      link_to_options.merge!(scope: scope) if scope

      {
        caption: caption,
        link_to_options: link_to_options
      }
    end
  end
end
