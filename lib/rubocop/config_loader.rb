# frozen_string_literal: true

require 'erb'
require 'yaml'
require_relative 'cache_config'
require_relative 'config_finder'

module RuboCop
  # Raised when a RuboCop configuration file is not found.
  class ConfigNotFoundError < Error
  end

  # This class represents the configuration of the RuboCop application
  # and all its cops. A Config is associated with a YAML configuration
  # file from which it was read. Several different Configs can be used
  # during a run of the rubocop program, if files in several
  # directories are inspected.
  class ConfigLoader
    DOTFILE = ConfigFinder::DOTFILE
    RUBOCOP_HOME = File.realpath(File.join(File.dirname(__FILE__), '..', '..'))
    DEFAULT_FILE = File.join(RUBOCOP_HOME, 'config', 'default.yml')

    class << self
      include FileFinder

      attr_accessor :debug, :ignore_parent_exclusion, :disable_pending_cops, :enable_pending_cops,
                    :enabled_by_default, :disabled_by_default, :ignore_unrecognized_cops,
                    :preview
      attr_writer :default_configuration, :cache_root
      attr_reader :loaded_plugins, :loaded_features

      alias debug? debug
      alias ignore_parent_exclusion? ignore_parent_exclusion

      def cache_root(cache_root_override = nil)
        @cache_root ||= CacheConfig.root_dir_from_toplevel_config(cache_root_override)
      end

      def clear_options
        @debug = nil
        @loaded_plugins = Set.new
        @loaded_features = Set.new
        @disable_pending_cops = nil
        @enable_pending_cops = nil
        @preview = nil
        @enabled_by_default = nil
        @disabled_by_default = nil
        @ignore_parent_exclusion = nil
        @ignore_unrecognized_cops = nil
        @cache_root = nil
        FileFinder.root_level = nil
      end

      def load_file(file, check: true)
        path = file_path(file)

        hash = load_yaml_configuration(path)
        root = resolver.resolve_root(path, hash)
        own_hash = hash.transform_values(&:dup)
        base_configs = resolve_directives(path, hash, file)

        config = Config.create(hash, path, check: check,
                                           own_hash: qualify_cop_names(path, own_hash))
        config.root = root
        config.base_configs = base_configs
        config
      end

      # Loads what the file asks for, merges what it inherits into `hash`, and
      # returns the configurations it inherits from.
      def resolve_directives(path, hash, file)
        rubocop_config = Config.create(hash, path, check: false)
        plugins = hash.delete('plugins')
        loaded_plugins = resolver.resolve_plugins(rubocop_config, plugins)
        add_loaded_plugins(loaded_plugins)

        loaded_features = resolver.resolve_requires(path, hash)
        add_loaded_features(loaded_features)

        resolver.resolve_inheritance_from_gems(hash)
        base_configs = resolver.resolve_inheritance(path, hash, file, debug?)
        hash.delete('inherit_from')

        # Adding missing namespaces only after resolving requires & inheritance,
        # since both can introduce new cops that need to be considered here.
        add_missing_namespaces(path, hash)

        base_configs
      end

      def load_yaml_configuration(absolute_path)
        file_contents = read_file(absolute_path)
        yaml_code = Dir.chdir(File.dirname(absolute_path)) { ERB.new(file_contents).result }
        yaml_tree = check_duplication(yaml_code, absolute_path)
        hash = yaml_tree_to_hash(yaml_tree) || {}

        puts "configuration from #{absolute_path}" if debug?

        unless hash.is_a?(Hash)
          raise(ValidationError, "Malformed configuration in #{absolute_path}")
        end

        hash
      end

      def add_missing_namespaces(path, hash)
        # Using `hash.each_key` will cause the
        # `can't add a new key into hash during iteration` error
        obsoletion = ConfigObsoletion.new(hash)

        hash_keys = hash.keys
        hash_keys.each do |key|
          next if obsoletion.deprecated_cop_name?(key)

          q = Cop::Registry.qualified_cop_name(key, path)
          next if q == key

          hash[q] = hash.delete(key)
        end
      end

      # What the file itself sets, under the names `add_missing_namespaces` gave
      # its sections, and without the directives that are resolved on loading.
      def qualify_cop_names(path, own_hash)
        obsoletion = ConfigObsoletion.new(own_hash)

        directives = %w[plugins require inherit_gem inherit_from root]

        own_hash.reject { |key, _| directives.include?(key) }.transform_keys do |key|
          next key if obsoletion.deprecated_cop_name?(key)

          Cop::Registry.qualified_cop_name(key, path, warn: false)
        end
      end

      # Return a recursive merge of two hashes. That is, a normal hash merge,
      # with the addition that any value that is a hash, and occurs in both
      # arguments, will also be merged. And so on.
      def merge(base_hash, derived_hash)
        resolver.merge(base_hash, derived_hash)
      end

      # Returns the path of .rubocop.yml searching upwards in the
      # directory structure starting at the given directory where the
      # inspected file is. If no .rubocop.yml is found there, the
      # user's home directory is checked. If there's no .rubocop.yml
      # there either, the path to the default file is returned.
      def configuration_file_for(target_dir)
        ConfigFinder.find_config_path(target_dir)
      end

      def configuration_from_file(config_file, check: true)
        return apply_default_overrides(default_configuration) if config_file == DEFAULT_FILE

        config = load_file(config_file, check: check)
        config.validate_after_resolution if check
        config.warn_about_parent_file if check

        if ignore_parent_exclusion? || config.root?
          print 'Ignoring AllCops/Exclude from parent folders' if debug?
        else
          add_excludes_from_files(config, config_file)
        end

        merge_with_default(config, config_file)
      end

      def add_excludes_from_files(config, config_file)
        root = ConfigFinder.root_for(config_file)
        exclusion_file = find_last_file_upwards(DOTFILE, config_file, root)

        return unless exclusion_file
        return if PathUtil.relative_path(exclusion_file) == PathUtil.relative_path(config_file)

        print 'AllCops/Exclude ' if debug?
        config.add_excludes_from_higher_level(load_file(exclusion_file))
      end

      def default_configuration
        @default_configuration ||= begin
          print 'Default ' if debug?
          load_file(DEFAULT_FILE)
        end
      end

      # This API is primarily intended for testing and documenting plugins.
      # When testing a plugin using `rubocop/rspec/support`, the plugin is loaded automatically,
      # so this API is usually not needed. It is intended to be used only when implementing tests
      # that do not use `rubocop/rspec/support`.
      def inject_defaults!(config_yml_path)
        if Pathname(config_yml_path).directory?
          warn Rainbow(<<~MESSAGE).yellow, uplevel: 1
            Use config YAML file path instead of project root directory.
            e.g., `path/to/config/default.yml`
          MESSAGE
          raise ArgumentError,
                'Passing a project root directory to `inject_defaults!` is no longer supported.'
        end

        path = config_yml_path.to_s
        hash = ConfigLoader.load_yaml_configuration(path)
        config = Config.new(hash, path).tap(&:make_excludes_absolute)

        @default_configuration =
          ConfigLoader.merge_with_default(config, path, resolve_preview: false)
      end

      # Returns the path RuboCop inferred as the root of the project. No file
      # searches will go past this directory.
      # @deprecated Use `RuboCop::ConfigFinder.project_root` instead.
      def project_root
        warn Rainbow(<<~WARNING).yellow, uplevel: 1
          `RuboCop::ConfigLoader.project_root` is deprecated and will be removed in RuboCop 2.0. \
          Use `RuboCop::ConfigFinder.project_root` instead.
        WARNING

        ConfigFinder.project_root
      end

      # Merges the given configuration with the default one.
      def merge_with_default(config, config_file, unset_nil: true, resolve_preview: true)
        merged = resolver.merge_with_default(
          config, config_file, unset_nil: unset_nil, resolve_preview: resolve_preview
        )
        merged.sources = config.sources
        merged
      end

      # Applies CLI overrides for `AllCops/EnabledByDefault` and
      # `AllCops/DisabledByDefault` to the given configuration. Used when the
      # configuration would otherwise be returned without going through
      # `merge_with_default` (e.g. there is no user-supplied `.rubocop.yml`).
      # Used when there is no configuration file, so the defaults are the whole
      # configuration and still need the same treatment `merge_with_default`
      # would have given them.
      def apply_default_overrides(config)
        hash = resolver.apply_preview_defaults(config, preview == true)

        unless @enabled_by_default.nil? && @disabled_by_default.nil?
          hash = hash.transform_values do |params|
            params.is_a?(Hash) ? params.merge('Enabled' => !@disabled_by_default) : params
          end
        end

        Config.new(hash, config.loaded_path)
      end

      # @api private
      # Used to add plugins that were required inside a config or from
      # the CLI using `--plugin`.
      def add_loaded_plugins(loaded_plugins)
        @loaded_plugins.merge(Array(loaded_plugins))
      end

      # @api private
      # Used to add features that were required inside a config or from
      # the CLI using `--require`.
      def add_loaded_features(loaded_features)
        @loaded_features.merge(Array(loaded_features))
      end

      private

      def file_path(file)
        File.absolute_path(file.is_a?(RemoteConfig) ? file.file : file)
      end

      def resolver
        @resolver ||= ConfigLoaderResolver.new
      end

      def check_duplication(yaml_code, absolute_path)
        smart_path = PathUtil.smart_path(absolute_path)
        YAMLDuplicationChecker.check(yaml_code, absolute_path) do |key1, key2|
          value = key1.value
          # .start_line is only available since ruby 2.5 / psych 3.0
          message = if key1.respond_to? :start_line
                      line1 = key1.start_line + 1
                      line2 = key2.start_line + 1
                      "#{smart_path}:#{line1}: " \
                        "`#{value}` is concealed by line #{line2}"
                    else
                      "#{smart_path}: `#{value}` is concealed by duplicate"
                    end
          warn Rainbow(message).yellow
        end
      end

      # Read the specified file, or exit with a friendly, concise message on
      # stderr. Care is taken to use the standard OS exit code for a "file not
      # found" error.
      def read_file(absolute_path)
        File.read(absolute_path, encoding: Encoding::UTF_8)
      rescue Errno::ENOENT
        raise ConfigNotFoundError, "Configuration file not found: #{absolute_path}"
      end

      def yaml_tree_to_hash(yaml_tree)
        yaml_tree_to_hash!(yaml_tree)
      rescue ::StandardError
        if defined?(::SafeYAML)
          raise 'SafeYAML is unmaintained, no longer needed and should be removed'
        end

        raise
      end

      def yaml_tree_to_hash!(yaml_tree)
        return nil unless yaml_tree

        # Optimization: Because we checked for duplicate keys, we already have the
        # yaml tree and don't need to parse it again.
        # Also see https://github.com/ruby/psych/blob/v5.1.2/lib/psych.rb#L322-L336
        class_loader = YAML::ClassLoader::Restricted.new(%w[Regexp Symbol], [])
        scanner = YAML::ScalarScanner.new(class_loader)
        visitor = YAML::Visitors::ToRuby.new(scanner, class_loader)
        visitor.accept(yaml_tree)
      end
    end

    # Initializing class ivars
    clear_options
  end
end
