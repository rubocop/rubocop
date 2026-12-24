# frozen_string_literal: true

module RuboCop
  class CLI
    module Command
      # Prints a JSON schema for the configuration files of the current
      # directory.
      # @api private
      class ShowConfigSchema < Base
        self.command_name = :show_config_schema

        def initialize(env)
          super

          # Load the configs, so that the cops of plugins and the custom ones are there.
          @config_store.for(PathUtil.pwd)
        end

        def run
          puts ConfigSchema.new.to_json
        end
      end
    end
  end
end
