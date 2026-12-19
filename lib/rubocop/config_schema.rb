# frozen_string_literal: true

module RuboCop
  # Builds a JSON schema for configuration files, for editors to complete and
  # check `.rubocop.yml` with. It describes the configuration that is loaded,
  # so it covers the cops of the plugins in use, and it is made from what
  # `ConfigValidator` goes by: a parameter takes the kind of value that its
  # default is.
  #
  # A strict schema accepts only the sections that RuboCop knows at the time,
  # which is right for the project it is made in. One that isn't strict is for
  # everybody, so it lets through the cops, departments and `AllCops`
  # parameters of extensions it hasn't seen.
  # @api private
  class ConfigSchema
    DRAFT = 'http://json-schema.org/draft-07/schema#'
    JSON_TYPES = {
      boolean: 'boolean', number: 'number', string: 'string', regexp: 'string',
      array: 'array', hash: 'object'
    }.freeze
    STRINGS = { 'type' => 'array', 'items' => { 'type' => 'string' } }.freeze
    STRING_OR_STRINGS = { 'anyOf' => [{ 'type' => 'string' }, STRINGS] }.freeze
    JSON_SCALARS = [String, Integer, TrueClass, FalseClass, NilClass].freeze
    DIRECTIVES = %w[inherit_from inherit_gem inherit_mode require plugins].freeze
    UNKNOWN_SECTION_PATTERN = '^[A-Z]'
    VERSION_PATTERN = '^\d+(\.\d+)*$'
    # What a section that has no defaults takes: the common parameters, and
    # any other.
    OPEN_SECTION = { '$ref' => '#/definitions/section' }.freeze

    def initialize(config = ConfigLoader.default_configuration, registry = Cop::Registry.global,
                   strict: true)
      @config = config
      @registry = registry
      @strict = strict
    end

    def to_json(*)
      JSON.pretty_generate(to_h)
    end

    def to_h
      {
        '$schema' => DRAFT,
        'title' => 'RuboCop configuration',
        'description' => "The configuration of RuboCop #{Version::STRING}.",
        'type' => 'object',
        'definitions' => definitions,
        'properties' => directives.merge(sections),
        'patternProperties' => unknown_sections,
        'additionalProperties' => false
      }
    end

    private

    def unknown_sections
      @strict ? {} : { UNKNOWN_SECTION_PATTERN => OPEN_SECTION }
    end

    def definitions
      {
        'section' => { 'type' => 'object', 'properties' => refs(ConfigValidator::COMMON_PARAMS) },
        'department' => closed(refs(ConfigValidator::DEPARTMENT_PARAMS))
      }.merge(common_parameters)
    end

    def common_parameters
      @common_parameters ||= common_parameter_values.transform_values { |schema| nullable(schema) }
    end

    def common_parameter_values # rubocop:disable Metrics/MethodLength -- one line for each parameter
      list = { 'type' => 'array' }
      values = ConfigValidator::CONFIG_CHECK_VALUES.transform_values(&:first)
      {
        'Enabled' => { 'enum' => values['Enabled'] - ['override_department'] },
        'Safe' => { 'type' => 'boolean' },
        'SafeAutoCorrect' => { 'type' => 'boolean' },
        'AutoCorrect' => { 'enum' => values['AutoCorrect'] },
        'Severity' => { 'enum' => severities },
        'Include' => list,
        'Exclude' => list,
        'StyleGuide' => { 'type' => 'string' },
        'Details' => { 'type' => 'string' },
        'Reference' => { 'type' => %w[string array] },
        'References' => list,
        'inherit_mode' => inherit_mode,
        'NewCops' => department_new_cops,
        'StyleGuideBaseURL' => { 'type' => 'string' },
        'DocumentationBaseURL' => { 'type' => 'string' },
        'DocumentationExtension' => { 'type' => 'string' }
      }
    end

    def severities
      Cop::Severity::NAMES.map(&:to_s)
    end

    def inherit_mode
      closed('merge' => STRINGS, 'override' => STRINGS)
    end

    def department_new_cops
      {
        'anyOf' => [
          { 'enum' => ConfigValidator::NEW_COPS_VALUES },
          { 'type' => 'string', 'pattern' => VERSION_PATTERN },
          { 'type' => 'integer' }
        ]
      }
    end

    def directives
      {
        'inherit_from' => STRING_OR_STRINGS,
        'inherit_gem' => { 'type' => 'object', 'additionalProperties' => STRING_OR_STRINGS },
        'inherit_mode' => { '$ref' => '#/definitions/inherit_mode' },
        'require' => STRING_OR_STRINGS,
        'plugins' => {
          'anyOf' => [
            { 'type' => 'string' },
            { 'type' => 'array', 'items' => { 'type' => %w[string object] } }
          ]
        }
      }
    end

    def sections
      result = { 'AllCops' => all_cops }
      departments.each { |name| result[name] = { '$ref' => '#/definitions/department' } }
      section_names.each { |name| result[name] = section(name) }
      custom_sections.each { |name| result[name] ||= OPEN_SECTION }
      result
    end

    def section_names
      @config.keys.select do |name|
        name != 'AllCops' && !DIRECTIVES.include?(name) && @config[name].is_a?(Hash)
      end
    end

    # The departments that have no section of their own in the configuration.
    def departments
      names = section_names.select { |name| name.include?('/') && !department?(name) }
      names.map { |name| name.rpartition('/').first }.uniq - section_names
    end

    def department?(name)
      !name.include?('/') || @registry.department?(name)
    end

    # Custom cops come with no defaults, so nothing says what they take.
    def custom_sections
      @registry.flat_map { |cop| [cop.department.to_s, cop.cop_name] }.uniq
    end

    def all_cops
      properties = refs(ConfigValidator::COMMON_PARAMS).merge(parameters('AllCops')).merge(
        'NewCops' => nullable('enum' => ConfigValidator::NEW_COPS_VALUES),
        'FailLevel' => nullable('enum' => severities),
        'Preview' => nullable('type' => 'boolean')
      )

      schema = closed(properties)
      @strict ? schema : schema.merge('additionalProperties' => true)
    end

    def section(name)
      names = ConfigValidator::COMMON_PARAMS
      names += ['NewCops'] if department?(name)
      schema = closed(refs(names).merge(parameters(name)))
      description = description_of(name)

      description ? { 'description' => description }.merge(schema) : schema
    end

    def description_of(name)
      cop_class = @registry.find_by_cop_name(name)
      url = Cop::Documentation.url_for(cop_class, @config) if cop_class
      lines = [@config[name]['Description'], url].compact

      lines.join("\n") unless lines.empty?
    end

    def parameters(section)
      defaults = @config[section]
      names = defaults.keys - ConfigValidator::COMMON_PARAMS

      names.to_h { |name| [name, parameter(section, name, defaults)] }
    end

    def parameter(section, name, defaults)
      schema = enforced_style(name, defaults) || typed(section, name, defaults[name])
      default = default_value(defaults[name]) unless ConfigValidator::INTERNAL_PARAMS.include?(name)

      schema = nullable(schema)

      default.nil? ? schema : schema.merge('default' => default)
    end

    # The styles are checked against the list of supported ones, and a cop
    # that allows multiple styles takes a list of them too.
    def enforced_style(name, defaults)
      return unless name.start_with?('Enforced')

      supported = defaults[Cop::Util.to_supported_styles(name)]
      return {} unless supported.is_a?(Array)

      style = { 'enum' => supported }
      return style unless defaults['AllowMultipleStyles']

      { 'anyOf' => [style, { 'type' => 'array', 'items' => style }] }
    end

    def typed(section, name, default)
      types = ConfigValidator.parameter_types(section, name, default)
      types = types.map { |type| JSON_TYPES.fetch(type) }.uniq

      types.empty? ? {} : { 'type' => types }
    end

    def default_value(value)
      return value.to_s if value.is_a?(Symbol)

      value if json?(value)
    end

    def json?(value)
      case value
      when Array then value.all? { |element| json?(element) }
      when Hash then value.all? { |key, element| key.is_a?(String) && json?(element) }
      when Float then value.finite?
      else JSON_SCALARS.include?(value.class)
      end
    end

    def refs(names)
      names.to_h do |name|
        # An extension can add common parameters of its own.
        [name, common_parameters.key?(name) ? { '$ref' => "#/definitions/#{name}" } : {}]
      end
    end

    # No value is a value that every parameter takes: it is how a file unsets
    # what it inherits.
    def nullable(schema)
      if schema.key?('enum')
        schema.merge('enum' => schema['enum'] | [nil])
      elsif schema.key?('anyOf')
        schema.merge('anyOf' => schema['anyOf'] | [{ 'type' => 'null' }])
      elsif schema.key?('type')
        schema.merge('type' => Array(schema['type']) | ['null'])
      else
        schema
      end
    end

    def closed(properties)
      { 'type' => 'object', 'properties' => properties, 'additionalProperties' => false }
    end
  end
end
