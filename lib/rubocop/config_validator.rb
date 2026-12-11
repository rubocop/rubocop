# frozen_string_literal: true

module RuboCop
  # Handles validation of configuration, for example cop names, parameter
  # names, and Ruby versions.
  # rubocop:disable-next Metrics/ClassLength
  class ConfigValidator
    extend SimpleForwardable

    # @api private
    COMMON_PARAMS = %w[Exclude Include Severity inherit_mode AutoCorrect StyleGuide Details
                       Enabled Reference References Safe SafeAutoCorrect].freeze
    # @api private
    INTERNAL_PARAMS = %w[Description StyleGuide Preview
                         VersionAdded VersionChanged VersionRemoved
                         Reference References Safe SafeAutoCorrect].freeze
    # @api private
    DEPARTMENT_PARAMS = (COMMON_PARAMS + %w[NewCops StyleGuideBaseURL DocumentationBaseURL
                                            DocumentationExtension]).freeze
    # @api private
    NEW_COPS_VALUES = %w[pending disable enable].freeze
    # @api private
    NEW_COPS_VERSION_PATTERN = /\A\d+(\.\d+)*\z/.freeze

    # @api private
    CONFIG_CHECK_KEYS = %w[Enabled Safe SafeAutoCorrect AutoCorrect References].to_set.freeze
    CONFIG_CHECK_DEPARTMENTS = %w[pending preview override_department].freeze
    CONFIG_CHECK_AUTOCORRECTS = %w[always contextual disabled].freeze
    BOOLEANS = [true, false].freeze
    # The values a parameter takes, and how to describe them in an error message.
    # @api private
    CONFIG_CHECK_VALUES = {
      'Enabled' => [[*BOOLEANS, *CONFIG_CHECK_DEPARTMENTS], 'a boolean'],
      'Safe' => [BOOLEANS, 'a boolean'],
      'SafeAutoCorrect' => [BOOLEANS, 'a boolean'],
      'AutoCorrect' => [[*BOOLEANS, *CONFIG_CHECK_AUTOCORRECTS],
                        '`always`, `contextual`, `disabled`, or a boolean']
    }.freeze
    PATH_PARAMS = %w[Include Exclude].freeze
    # Parameters that take more kinds of values than their default shows, and
    # the ones that have no default to show any.
    PARAMETER_TYPES = {
      'AllCops' => { 'SuggestExtensions' => %i[hash boolean],
                     'CacheRootDirectory' => %i[string],
                     'TargetRubyVersion' => %i[number string],
                     'StringLiteralsFrozenByDefault' => %i[boolean] },
      'Layout/EmptyLineBetweenDefs' => { 'NumberOfEmptyLines' => %i[number array] },
      'Layout/LineLength' => { 'AllowHeredoc' => %i[boolean array] },
      'Lint/Debugger' => { 'DebuggerMethods' => %i[hash array],
                           'DebuggerRequires' => %i[hash array] },
      'Naming/FileName' => { 'Regex' => %i[regexp] },
      'Style/MagicCommentFormat' => { 'ValueCapitalization' => %i[string] }
    }.freeze
    # Parameters that many cops have, with no default in any of them.
    SHARED_PARAMETER_TYPES = { 'IndentationWidth' => %i[number] }.freeze
    TYPE_DESCRIPTIONS = {
      boolean: 'a boolean', number: 'a number', string: 'a string', regexp: 'a regexp',
      array: 'an array', hash: 'a hash'
    }.freeze
    PRISM_PARSER_ENGINES = %i[parser_prism prism].freeze
    PARSER_GEM_ENGINES = %i[parser_whitequark parser_prism].freeze
    private_constant :CONFIG_CHECK_KEYS, :CONFIG_CHECK_DEPARTMENTS, :PATH_PARAMS, :BOOLEANS,
                     :PARAMETER_TYPES, :SHARED_PARAMETER_TYPES, :TYPE_DESCRIPTIONS,
                     :PRISM_PARSER_ENGINES, :PARSER_GEM_ENGINES

    class << self
      # The kinds of values a parameter takes: the ones listed for it, or else
      # the kind its default value is. Empty when nothing says.
      # @api private
      def parameter_types(section, param, default)
        PARAMETER_TYPES.dig(section, param) || SHARED_PARAMETER_TYPES[param] ||
          [type_of(default)].compact
      end

      # @api private
      def type_of(value)
        case value
        when true, false then :boolean
        when Numeric then :number
        when String, Symbol then :string
        when Regexp then :regexp
        when Array then :array
        when Hash then :hash
        end
      end
    end

    def_delegators :@config, :smart_loaded_path, :for_all_cops

    def initialize(config)
      @config = config
      @config_obsoletion = ConfigObsoletion.new(config)
      @target_ruby = TargetRuby.new(config)
    end

    def validate
      check_common_parameters

      # Don't validate RuboCop's own files further. Avoids infinite recursion.
      return if @config.internal?

      valid_cop_names, invalid_cop_names = @config.keys.partition do |key|
        ConfigLoader.default_configuration.key?(key)
      end

      validate_parameter_shape(valid_cop_names)

      check_obsoletions
      alert_about_unrecognized_cops(invalid_cop_names)
      validate_all_cops_parameters
      validate_parameters(valid_cop_names)
      validate_department_parameter_names(invalid_cop_names)
      validate_enforced_styles(valid_cop_names)
      validate_syntax_cop
      reject_mutually_exclusive_defaults
    end

    # Validations that should only be run after all config resolving has
    # taken place:
    # * The target ruby version is only checked once the entire inheritance
    # chain has been loaded so that only the final value is validated, and
    # any obsolete but overridden values are ignored.
    def validate_after_resolution
      check_target_ruby
    end

    # Checks that the parser engine can parse the target Ruby version. This is
    # for the runner to call before it parses a file, because a configuration
    # that no file is inspected with is free to name any engine.
    def validate_parser_engine
      return if @parser_engine_validated

      check_parser_engine
      @parser_engine_validated = true
    end

    def target_ruby_version
      target_ruby.version
    end

    private

    attr_reader :target_ruby

    def check_obsoletions
      @config_obsoletion.reject_obsolete!
      return unless @config_obsoletion.warnings.any?

      warn Rainbow("Warning: #{@config_obsoletion.warnings.join("\n")}").yellow
    end

    def check_target_ruby
      return if target_ruby.supported?

      source = target_ruby.source
      last_version = target_ruby.rubocop_version_with_support

      msg = if last_version
              "RuboCop found unsupported Ruby version #{target_ruby_version} " \
                "in #{source}. #{target_ruby_version}-compatible " \
                "analysis was dropped after version #{last_version}."
            else
              'RuboCop found unknown Ruby version ' \
                "#{target_ruby_version.inspect} in #{source}."
            end

      msg += "\nSupported versions: #{TargetRuby.supported_versions.join(', ')}"

      raise ValidationError, msg
    end

    def check_parser_engine
      parser_engine = @config.parser_engine
      prism = PRISM_PARSER_ENGINES.include?(parser_engine)
      old_ruby = target_ruby_version < Version::MINIMUM_PARSABLE_PRISM_VERSION

      if prism && old_ruby
        raise ValidationError,
              "The `#{parser_engine}` parser engine supports target Ruby versions " \
              "#{Version::MINIMUM_PARSABLE_PRISM_VERSION} and above, but RuboCop found Ruby " \
              "version #{target_ruby_version} in #{target_ruby.source}."
      end
      return if ProcessedSource.parser_gem_available?

      check_parser_gem(parser_engine, old_ruby)
    end

    def check_parser_gem(parser_engine, old_ruby)
      if old_ruby
        raise ValidationError,
              "RuboCop found Ruby version #{target_ruby_version} in #{target_ruby.source}, and " \
              'analyzing code for Ruby versions below ' \
              "#{Version::MINIMUM_PARSABLE_PRISM_VERSION} needs the `parser` gem. " \
              'Add it to your Gemfile.'
      end
      return unless PARSER_GEM_ENGINES.include?(parser_engine)

      raise ValidationError, "The `#{parser_engine}` parser engine needs the `parser` gem. " \
                             'Add it to your Gemfile, or remove `ParserEngine` from your ' \
                             'configuration.'
    end

    def alert_about_unrecognized_cops(invalid_cop_names)
      unknown_cops = list_unknown_cops(invalid_cop_names)

      return if unknown_cops.empty?

      if ConfigLoader.ignore_unrecognized_cops
        warn Rainbow('The following cops or departments are not ' \
                     'recognized and will be ignored:').yellow
        warn unknown_cops.join("\n")

        return
      end

      raise ValidationError, unknown_cops.join("\n")
    end

    def list_unknown_cops(invalid_cop_names)
      unknown_cops = []
      invalid_cop_names.each do |name|
        # There could be a custom cop with this name. If so, don't warn
        next if Cop::Registry.global.contains_cop_matching?([name])
        next if ConfigObsoletion.deprecated_cop_name?(name)

        # Special case for inherit_mode, which is a directive that we keep in
        # the configuration (even though it's not a cop), because it's easier
        # to do so than to pass the value around to various methods.
        next if name == 'inherit_mode'

        message = <<~MESSAGE.rstrip
          unrecognized cop or department #{name} found in #{smart_loaded_path}
          #{suggestion(name)}
        MESSAGE

        unknown_cops << message
      end

      unknown_cops
    end

    def suggestion(name)
      registry = Cop::Registry.global
      departments = registry.departments.map(&:to_s)
      suggestions = NameSimilarity.find_similar_names(name, departments + registry.map(&:cop_name))
      if suggestions.any?
        "Did you mean `#{suggestions.join('`, `')}`?"
      else
        # Department names can contain slashes, e.g. Chef/Correctness, but there's no support for
        # the concept of higher level departments in RuboCop. It's a flat structure. So if the user
        # tries to configure a "top level department", we hint that it's the bottom level
        # departments that should be configured.
        suggestions = departments.select { |department| department.start_with?("#{name}/") }
        "#{name} is not a department. Use `#{suggestions.join('`, `')}`." if suggestions.any?
      end
    end

    def validate_syntax_cop
      syntax_config = @config['Lint/Syntax']
      default_config = ConfigLoader.default_configuration['Lint/Syntax']

      return unless syntax_config && default_config.merge(syntax_config) != default_config

      raise ValidationError,
            "configuration for Lint/Syntax cop found in #{smart_loaded_path}\n" \
            'It\'s not possible to disable this cop.'
    end

    def validate_new_cops_parameter
      validate_all_cops_new_cops_parameter
      validate_department_new_cops_parameters
    end

    def validate_all_cops_parameters
      validate_new_cops_parameter
      validate_fail_level_parameter
      validate_preview_parameter
      validate_boolean_parameters
    end

    def validate_fail_level_parameter
      fail_level = @config.for_all_cops['FailLevel']
      return if fail_level.nil? || Cop::Severity::NAMES.include?(fail_level.to_sym)

      message = "invalid #{fail_level} for `FailLevel` found in #{smart_loaded_path}\n" \
                "Valid choices are: #{Cop::Severity::NAMES.join(', ')}"

      raise ValidationError, message
    end

    def validate_preview_parameter
      preview = @config.for_all_cops['Preview']
      return if [nil, true, false].include?(preview)

      message = "invalid #{preview} for `Preview` found in #{smart_loaded_path}\n" \
                'Valid choices are: true, false'

      raise ValidationError, message
    end

    # A string like "false" in place of a boolean would count as true.
    def validate_boolean_parameters
      defaults = ConfigLoader.default_configuration.for_all_cops

      @config.for_all_cops.each do |name, value|
        next if value.nil? || BOOLEANS.include?(value) || !BOOLEANS.include?(defaults[name])

        raise ValidationError, "invalid #{value} for `#{name}` found in #{smart_loaded_path}\n" \
                               'Valid choices are: true, false'
      end
    end

    def validate_all_cops_new_cops_parameter
      new_cop_parameter = @config.for_all_cops['NewCops']
      return if new_cop_parameter.nil? || NEW_COPS_VALUES.include?(new_cop_parameter)

      message = "invalid #{new_cop_parameter} for `NewCops` found in " \
                "#{smart_loaded_path}\n" \
                "Valid choices are: #{NEW_COPS_VALUES.join(', ')}"

      raise ValidationError, message
    end

    def validate_department_new_cops_parameters
      @config.each do |name, section|
        value = new_cops_value_for_department(name, section)
        if value.is_a?(Float)
          warn_about_unquoted_version(name) if own_section(name)['NewCops'].is_a?(Float)
          next
        end
        next if value.nil? || NEW_COPS_VALUES.include?(value) || new_cops_version_value?(value)

        raise ValidationError,
              "invalid #{value} for `NewCops` found in #{smart_loaded_path}\n" \
              "Valid choices for a department are: #{NEW_COPS_VALUES.join(', ')}, " \
              "or a version string like '1.50'"
      end
    end

    # YAML reads an unquoted `1.50` as the number 1.5, which then covers the
    # cops added up to 1.5 only.
    def warn_about_unquoted_version(department)
      warn Rainbow(<<~MESSAGE).yellow
        Warning: #{department}/NewCops in #{smart_loaded_path} is a number, and a version \
        written as a number loses its trailing zeros. Quote it, as in `NewCops: '1.50'`.
      MESSAGE
    end

    def new_cops_value_for_department(name, section)
      return nil if name == 'AllCops' || !section.is_a?(Hash)
      return nil unless Cop::Registry.global.department?(name)

      section['NewCops']
    end

    def new_cops_version_value?(value)
      case value
      when Integer then true
      when String then NEW_COPS_VERSION_PATTERN.match?(value)
      else false
      end
    end

    def validate_parameter_shape(valid_cop_names)
      valid_cop_names.each do |name|
        if @config[name].nil?
          raise ValidationError, "empty section #{name.inspect} found in #{smart_loaded_path}"
        elsif !@config[name].is_a?(Hash)
          raise ValidationError, <<~MESSAGE
            The configuration for #{name.inspect} in #{smart_loaded_path} is not a Hash.

            Found: #{@config[name].inspect}
          MESSAGE
        end
      end
    end

    def validate_parameters(valid_cop_names)
      validate_parameter_names(valid_cop_names)
      validate_parameter_types(valid_cop_names)
    end

    def validate_parameter_names(valid_cop_names)
      valid_cop_names.each do |name|
        each_invalid_parameter(name) do |param, supported_params|
          warn Rainbow(<<~MESSAGE).yellow
            Warning: #{name} does not support #{param} parameter.

            Supported parameters are:

              - #{supported_params.join("\n  - ")}
          MESSAGE
        end
      end
    end

    # A department that the default configuration has no section for takes only
    # the parameters that are common to its cops. Departments of custom cops
    # are left alone, as nothing says what those cops read.
    def validate_department_parameter_names(names)
      names.each do |name|
        next unless configured_department?(name)

        (own_section(name).keys - DEPARTMENT_PARAMS).each do |param|
          warn Rainbow(<<~MESSAGE).yellow
            Warning: #{name} does not support #{param} parameter.

            Supported parameters are:

              - #{DEPARTMENT_PARAMS.join("\n  - ")}
          MESSAGE
        end
      end
    end

    def configured_department?(name)
      Cop::Registry.global.department?(name) &&
        ConfigLoader.default_configuration.keys.any? { |key| key.start_with?("#{name}/") }
    end

    def each_invalid_parameter(cop_name)
      default_config = ConfigLoader.default_configuration[cop_name]

      @config[cop_name].each_key do |param|
        next if COMMON_PARAMS.include?(param) || default_config.key?(param)
        # Departments shipped as top-level sections in an extension's default configuration accept
        # `NewCops`, like any other department.
        next if param == 'NewCops' && Cop::Registry.global.department?(cop_name)

        supported_params = default_config.keys - INTERNAL_PARAMS

        yield param, supported_params
      end
    end

    # A value of the wrong type either makes the cop fail while it inspects a
    # file, or is quietly read as something else: a string in place of a list
    # matches by substring. The type is taken from the default value.
    def validate_parameter_types(valid_cop_names)
      messages = valid_cop_names.flat_map { |name| mistyped_parameter_messages(name) }
      return if messages.empty?
      # Under `Preview` these are errors, as they will be in the next major release.
      raise ValidationError, messages.join("\n") if @config.preview?(preview: ConfigLoader.preview)

      messages.each { |message| warn Rainbow("Warning: #{message}").yellow }
    end

    def mistyped_parameter_messages(name)
      messages = []
      each_mistyped_parameter(name) do |param, value, types|
        description = types.map { |type| TYPE_DESCRIPTIONS.fetch(type) }.join(' or ')

        messages << "#{name}/#{param} in #{smart_loaded_path} is supposed to be #{description} " \
                    "and #{value.inspect} is not."
      end
      messages
    end

    def each_mistyped_parameter(name)
      defaults = ConfigLoader.default_configuration[name]

      own_section(name).each do |param, value|
        next if value.nil? || untyped_parameter?(param)

        types = self.class.parameter_types(name, param, defaults[param])
        yield param, value, types unless types.empty? || accepted_by?(types, value)
      end
    end

    # What the file sets itself. Inherited values are checked, and reported, with
    # the file they come from.
    def own_section(name)
      section = @config.own_hash[name]

      section.is_a?(Hash) ? section : {}
    end

    # Common parameters have checks of their own, and so do enforced styles,
    # which take a list when the cop allows multiple styles.
    def untyped_parameter?(param)
      COMMON_PARAMS.include?(param) || INTERNAL_PARAMS.include?(param) ||
        param.start_with?('Enforced')
    end

    def accepted_by?(types, value)
      type = self.class.type_of(value)

      types.include?(type) || (type == :string && types.include?(:regexp))
    end

    def validate_enforced_styles(valid_cop_names) # rubocop:todo Metrics/AbcSize
      valid_cop_names.each do |name|
        styles = @config[name].select { |key, _| key.start_with?('Enforced') }

        styles.each do |style_name, style|
          supported_key = RuboCop::Cop::Util.to_supported_styles(style_name)
          valid = ConfigLoader.default_configuration[name][supported_key]

          next unless valid
          next if valid.include?(style)
          next if validate_support_and_has_list(name, style, valid)

          msg = "invalid #{style_name} '#{style}' for #{name} found in " \
                "#{smart_loaded_path}\n" \
                "Valid choices are: #{valid.join(', ')}"
          raise ValidationError, msg
        end
      end
    end

    def validate_support_and_has_list(name, formats, valid)
      ConfigLoader.default_configuration[name]['AllowMultipleStyles'] &&
        formats.is_a?(Array) &&
        formats.all? { |format| valid.include?(format) }
    end

    def reject_mutually_exclusive_defaults
      disabled_by_default = for_all_cops['DisabledByDefault']
      enabled_by_default = for_all_cops['EnabledByDefault']
      return unless disabled_by_default && enabled_by_default

      msg = 'Cops cannot be both enabled by default and disabled by default'
      raise ValidationError, msg
    end

    def reject_conflicting_safe_settings
      @config.each do |name, cop_config|
        next unless cop_config.is_a?(Hash)
        next unless cop_config['Safe'] == false && cop_config['SafeAutoCorrect'] == true

        msg = 'Unsafe cops cannot have a safe autocorrection ' \
              "(section #{name} in #{smart_loaded_path})"
        raise ValidationError, msg
      end
    end

    def check_cop_config_value(hash, parent = nil)
      hash.each do |key, value|
        check_cop_config_value(value, key) if value.is_a?(Hash)

        next if value.nil? || !CONFIG_CHECK_KEYS.include?(key)
        next unless (supposed_values = supposed_values_for(key, value))

        raise ValidationError, param_error_message(parent, key, value, supposed_values)
      end
    end

    def supposed_values_for(key, value)
      return ('an array of strings' if value.is_a?(String)) if key == 'References'

      allowed_values, description = CONFIG_CHECK_VALUES.fetch(key)
      description unless allowed_values.include?(value)
    end

    def check_common_parameters
      check_cop_config_value(@config)
      check_path_parameters
      reject_conflicting_safe_settings
    end

    def check_path_parameters
      @config.each do |name, section|
        next unless section.is_a?(Hash)

        PATH_PARAMS.each do |key|
          value = section[key]
          next if value.nil? || value.is_a?(Array)

          raise ValidationError, "#{name}/#{key} in #{smart_loaded_path} is supposed to be " \
                                 "an array of patterns and #{value.inspect} is not."
        end
      end
    end

    # FIXME: Handling colors in exception messages like this is ugly.
    def param_error_message(parent, key, value, supposed_values)
      "#{Rainbow('').reset}" \
        "Property #{Rainbow(key).yellow} of #{Rainbow(parent).yellow} cop " \
        "is supposed to be #{supposed_values} and #{Rainbow(value).yellow} is not."
    end
  end
end
