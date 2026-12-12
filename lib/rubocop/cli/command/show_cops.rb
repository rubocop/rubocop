# frozen_string_literal: true

module RuboCop
  class CLI
    module Command
      # Shows the given cops, or all cops by default, and their configurations
      # for the current directory.
      # @api private
      class ShowCops < Base
        include CopNames

        self.command_name = :show_cops

        ExactMatcher = Struct.new(:pattern) do
          def match?(name)
            name == pattern
          end
        end

        WildcardMatcher = Struct.new(:pattern) do
          def match?(name)
            File.fnmatch(pattern, name, File::FNM_PATHNAME)
          end
        end

        def initialize(env)
          super

          # Load the configs so the require()s are done for custom cops
          @config = @config_store.for(PathUtil.pwd)

          @cop_matchers = @options[:show_cops].map do |pattern|
            if pattern.include?('*')
              WildcardMatcher.new(pattern)
            else
              ExactMatcher.new(pattern)
            end
          end
        end

        def run
          print_available_cops
          # Checked after printing, so a typo alongside good names still shows
          # what was asked for. Wildcards are patterns, not names, so a pattern
          # that matches nothing is not an error.
          validate_cop_names!(@options[:show_cops].grep_v(/\*/))
        end

        private

        def print_available_cops
          registry = Cop::Registry.global
          show_all = @cop_matchers.empty?

          puts "# Available cops (#{registry.length}) + config for #{PathUtil.pwd}: " if show_all

          registry.departments.sort!.each do |department|
            print_cops_of_department(registry, department, show_all)
          end
        end

        def print_cops_of_department(registry, department, show_all)
          selected_cops = if show_all
                            cops_of_department(registry, department)
                          else
                            selected_cops_of_department(registry, department)
                          end

          puts "# Department '#{department}' (#{selected_cops.length}):" if show_all

          print_cop_details(selected_cops)
        end

        def print_cop_details(cops)
          cops.each do |cop|
            puts '# Supports --autocorrect' if cop.support_autocorrect?
            puts "#{cop.cop_name}:"
            puts config_lines(cop)
            puts
          end
        end

        def selected_cops_of_department(cops, department)
          cops_of_department(cops, department).select do |cop|
            @cop_matchers.any? do |matcher|
              matcher.match?(cop.cop_name)
            end
          end
        end

        def cops_of_department(cops, department)
          cops.with_department(department).sort!
        end

        def config_lines(cop)
          sources = @config.sources.fetch(cop.cop_name, {})

          @config.for_cop(cop).flat_map do |param, value|
            lines = { param => value }.to_yaml.lines.drop(1)
            with_source(lines, value, sources[param])
          end
        end

        # The file that sets a parameter goes after its value, and above the
        # parameter when the value is a scalar that runs on to the next line.
        def with_source(lines, value, source)
          lines = lines.map { |line| "  #{line}" }
          return lines unless source

          source = PathUtil.smart_path(source)
          if lines.one? || value.is_a?(Hash) || value.is_a?(Array)
            lines[0] = "#{lines[0].chomp} # #{source}\n"
            lines
          else
            ["  # #{source}\n", *lines]
          end
        end
      end
    end
  end
end
