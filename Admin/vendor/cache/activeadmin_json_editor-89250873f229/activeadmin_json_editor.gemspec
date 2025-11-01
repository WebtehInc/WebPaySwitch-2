# -*- encoding: utf-8 -*-
# stub: activeadmin_json_editor 0.0.9 ruby lib

Gem::Specification.new do |s|
  s.name = "activeadmin_json_editor".freeze
  s.version = "0.0.9"

  s.required_rubygems_version = Gem::Requirement.new(">= 1.3.6".freeze) if s.respond_to? :required_rubygems_version=
  s.require_paths = ["lib".freeze]
  s.authors = ["allanbreyes".freeze]
  s.date = "2020-01-16"
  s.description = "\"json_input\" field allow to edit json value as json array with using jsoneditor.js from http://jsoneditoronline.org".freeze
  s.email = ["allan@udacity.com".freeze]
  s.files = ["Gemfile".freeze, "Gemfile.lock".freeze, "LICENSE.txt".freeze, "README.md".freeze, "Rakefile".freeze, "activeadmin_json_editor.gemspec".freeze, "app/assets/javascripts/active_admin/json_editor.js".freeze, "app/assets/stylesheets/active_admin/json_editor.css".freeze, "app/inputs/json_input.rb".freeze, "app/inputs/jsonb_input.rb".freeze, "lib/activeadmin/json_editor.rb".freeze, "lib/activeadmin/json_editor/version.rb".freeze, "lib/activeadmin/resource_dsl.rb".freeze, "lib/activeadmin_json_editor.rb".freeze, "vendor/assets/images/img/jsoneditor-icons.png".freeze, "vendor/assets/images/jsoneditor/img/jsoneditor-icons.png".freeze, "vendor/assets/javascripts/.gitkeep".freeze, "vendor/assets/javascripts/jsoneditor/asset/ace/ace.js".freeze, "vendor/assets/javascripts/jsoneditor/asset/ace/ext-searchbox.js".freeze, "vendor/assets/javascripts/jsoneditor/asset/ace/mode-json.js".freeze, "vendor/assets/javascripts/jsoneditor/asset/ace/theme-jsoneditor.js".freeze, "vendor/assets/javascripts/jsoneditor/asset/ace/theme-textmate.js".freeze, "vendor/assets/javascripts/jsoneditor/asset/ace/worker-json.js".freeze, "vendor/assets/javascripts/jsoneditor/asset/jsonlint/jsonlint.js".freeze, "vendor/assets/javascripts/jsoneditor/jsoneditor.js".freeze, "vendor/assets/javascripts/jsoneditor/jsoneditor.map".freeze, "vendor/assets/javascripts/jsoneditor/jsoneditor.min.js".freeze, "vendor/assets/stylesheets/.gitkeep".freeze, "vendor/assets/stylesheets/jsoneditor/jsoneditor.min.css".freeze, "vendor/assets/stylesheets/jsoneditor/jsoneditor.scss".freeze]
  s.homepage = "https://github.com/wild-r/activeadmin_json_editor".freeze
  s.licenses = ["MIT".freeze]
  s.rubygems_version = "3.0.3".freeze
  s.summary = "add \"json_input\" and \"jsonb_input\" field type to active_admin that allow to edit Postgresql json and jsonb values".freeze

  s.installed_by_version = "3.0.3" if s.respond_to? :installed_by_version

  if s.respond_to? :specification_version then
    s.specification_version = 4

    if Gem::Version.new(Gem::VERSION) >= Gem::Version.new('1.2.0') then
      s.add_development_dependency(%q<bundler>.freeze, ["~> 1.5"])
      s.add_runtime_dependency(%q<railties>.freeze, [">= 3.0"])
      s.add_runtime_dependency(%q<ace-rails-ap>.freeze, [">= 0"])
    else
      s.add_dependency(%q<bundler>.freeze, ["~> 1.5"])
      s.add_dependency(%q<railties>.freeze, [">= 3.0"])
      s.add_dependency(%q<ace-rails-ap>.freeze, [">= 0"])
    end
  else
    s.add_dependency(%q<bundler>.freeze, ["~> 1.5"])
    s.add_dependency(%q<railties>.freeze, [">= 3.0"])
    s.add_dependency(%q<ace-rails-ap>.freeze, [">= 0"])
  end
end
