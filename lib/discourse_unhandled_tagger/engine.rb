# frozen_string_literal: true

module DiscourseUnhandledTagger
  class Engine < ::Rails::Engine
    engine_name PLUGIN_NAME
    isolate_namespace DiscourseUnhandledTagger
    config.autoload_paths << File.join(config.root, "lib")
  end
end
