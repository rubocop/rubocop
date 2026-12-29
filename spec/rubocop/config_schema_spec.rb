# frozen_string_literal: true

require 'json_schemer'

RSpec.describe RuboCop::ConfigSchema do
  subject(:schema) { described_class.new(strict: strict).to_h }

  let(:strict) { true }
  let(:properties) { schema['properties'] }

  def errors_for(yaml)
    JSONSchemer.schema(schema).validate(YAML.safe_load(yaml)).map do |error|
      error['data_pointer'].gsub('~1', '/')
    end
  end

  it 'is a valid JSON schema' do
    expect(JSONSchemer).to be_valid_schema(JSON.parse(described_class.new.to_json))
  end

  it 'names the version it is made for' do
    expect(schema['description']).to include(RuboCop::Version::STRING)
  end

  it 'accepts the default configuration' do
    defaults = as_loaded_by_an_editor(RuboCop::ConfigLoader.default_configuration.to_h)
    # The defaults keep what `Preview` changes there, and a project sets a boolean.
    defaults['AllCops'].delete('Preview')

    expect(JSONSchemer.schema(schema).validate(defaults).to_a).to be_empty
  end

  # An editor reads a tagged value like `!ruby/regexp /foo/` as a string.
  def as_loaded_by_an_editor(value)
    case value
    when Hash then value.transform_values { |element| as_loaded_by_an_editor(element) }
    when Array then value.map { |element| as_loaded_by_an_editor(element) }
    when Regexp, Symbol then value.to_s
    else value
    end
  end

  it 'describes a cop with its description and the link to its documentation' do
    expect(properties['Style/StringLiterals']['description']).to eq(<<~TEXT.chomp)
      Checks if uses of quotes match the configured preference.
      https://docs.rubocop.org/rubocop/cops_style.html#stylestringliterals
    TEXT
  end

  it 'takes the type of a parameter from its default' do
    expect(properties['Layout/LineLength']['properties']['Max'])
      .to eq('type' => %w[number null], 'default' => 120)
  end

  it 'lists every type of a parameter that takes more than one' do
    expect(properties['Layout/LineLength']['properties']['AllowHeredoc'])
      .to eq('type' => %w[boolean array null], 'default' => true)
  end

  it 'gives a type to a parameter that has no default' do
    expect(properties['Layout/IndentationStyle']['properties']['IndentationWidth'])
      .to eq('type' => %w[number null])
  end

  it 'lets a file unset any parameter' do
    expect(errors_for(<<~YAML)).to be_empty
      AllCops:
        Exclude: ~
        NewCops: ~
      Style:
        Enabled: ~
      Style/WordArray:
        MinSize: ~
        Exclude: ~
        EnforcedStyle: ~
    YAML
  end

  context 'with an extension that adds a common parameter and its own `inherit_mode`' do
    subject(:schema) { described_class.new(config).to_h }

    let(:config) do
      RuboCop::Config.new('AllCops' => {}, 'inherit_mode' => { 'merge' => ['Exclude'] },
                          'Custom/Thing' => { 'Enabled' => true })
    end

    before { stub_const('RuboCop::ConfigValidator::COMMON_PARAMS', %w[Enabled TargetFooVersion]) }

    it 'leaves the parameter open and keeps `inherit_mode` a directive' do
      expect(JSONSchemer).to be_valid_schema(schema)
      expect(errors_for(<<~YAML)).to be_empty
        inherit_mode:
          override:
            - Exclude
        Custom/Thing:
          TargetFooVersion: 1.0
      YAML
    end
  end

  context 'with a parameter that nothing gives a type for' do
    subject(:schema) { described_class.new(config).to_h }

    let(:config) { RuboCop::Config.new('AllCops' => {}, 'Custom/Thing' => { 'Limit' => nil }) }

    it 'leaves the parameter open' do
      expect(properties['Custom/Thing']['properties']['Limit']).to eq({})
    end
  end

  it 'gives no default for the description of a cop' do
    expect(properties['Style/StringLiterals']['properties']['Description'])
      .to eq('type' => %w[string null])
  end

  it 'limits an enforced style to the supported ones' do
    expect(properties['Style/StringLiterals']['properties']['EnforcedStyle'])
      .to eq('enum' => ['single_quotes', 'double_quotes', nil], 'default' => 'single_quotes')
  end

  it 'takes a list of styles when the cop allows multiple ones' do
    style = { 'enum' => %w[key separator table] }

    expect(properties['Layout/HashAlignment']['properties']['EnforcedColonStyle']).to eq(
      'anyOf' => [style, { 'type' => 'array', 'items' => style }, { 'type' => 'null' }],
      'default' => 'key'
    )
  end

  it 'has a section for each department' do
    expect(properties['Style']).to eq('$ref' => '#/definitions/department')
  end

  it 'accepts a well-formed configuration' do
    expect(errors_for(<<~YAML)).to be_empty
      inherit_from: .rubocop_todo.yml
      inherit_gem:
        some-gem: config/rubocop.yml
      inherit_mode:
        merge:
          - Exclude
      plugins:
        - rubocop-foo
        - rubocop-bar:
            require_path: rubocop/bar
      require: ./lib/cops
      AllCops:
        NewCops: enable
        TargetRubyVersion: 3.4
        Preview: true
        Exclude:
          - 'vendor/**/*'
      Style:
        Enabled: false
        NewCops: '1.50'
      Style/StringLiterals:
        Enabled: pending
        EnforcedStyle: double_quotes
        Severity: warning
        AutoCorrect: contextual
      Layout/HashAlignment:
        EnforcedColonStyle:
          - key
          - table
      Layout/LineLength:
        Max: 100
        AllowHeredoc:
          - SQL
        AllowedPatterns:
          - ^\\s*#
    YAML
  end

  it 'rejects what the validator rejects or warns about' do
    expected = %w[
      /inherit_form /AllCops/NewCops /AllCops/UseCache /Style/Max
      /Style/StringLiterals/Enabled /Style/StringLiterals/EnforcedStyle
      /Style/StringLiterals/EnforcedStyl /Style/StringLiterals/Exclude
      /Layout/LineLength/Max /Layout/LineLength/AllowedPatterns
    ]

    expect(errors_for(<<~YAML)).to match_array(expected)
      inherit_form: base.yml
      AllCops:
        NewCops: sometimes
        UseCache: 'yes'
      Style:
        Max: 10
      Style/StringLiterals:
        Enabled: 'on'
        EnforcedStyle: backticks
        EnforcedStyl: double_quotes
        Exclude: 'vendor/**/*'
      Layout/LineLength:
        Max: '100'
        AllowedPatterns: ^#
    YAML
  end

  it 'rejects a cop and an `AllCops` parameter that it does not know' do
    expected = %w[/Style/StringLiteral /AllCops/TargetFooVersion]

    expect(errors_for(<<~YAML)).to match_array(expected)
      AllCops:
        TargetFooVersion: 1.0
      Style/StringLiteral:
        Enabled: false
    YAML
  end

  context 'with a custom cop that has no defaults' do
    include_context 'maintain registry'

    before { stub_cop_class('RuboCop::Cop::Custom::Thing') }

    it 'lets the cop and its department take any parameter' do
      expect(errors_for(<<~YAML)).to contain_exactly('/Custom/Thing/Enabled')
        Custom:
          Anything: goes
        Custom/Thing:
          Enabled: maybe
          Anything: goes
      YAML
    end
  end

  context 'when it is not strict' do
    let(:strict) { false }

    it 'lets through the sections and `AllCops` parameters of extensions' do
      expect(errors_for(<<~YAML)).to be_empty
        AllCops:
          TargetRailsVersion: 8.0
        Rails:
          Enabled: true
        Rails/HttpStatus:
          EnforcedStyle: symbolic
      YAML
    end

    it 'still checks the common parameters of a section it does not know' do
      expect(errors_for(<<~YAML)).to contain_exactly('/Rails/HttpStatus/Enabled', '/inherit_form')
        inherit_form: base.yml
        Rails/HttpStatus:
          Enabled: 'on'
      YAML
    end

    it 'still checks the cops that it knows' do
      expect(errors_for(<<~YAML)).to contain_exactly('/Style/StringLiterals/EnforcedStyl')
        Style/StringLiterals:
          EnforcedStyl: double_quotes
      YAML
    end
  end
end
