# frozen_string_literal: true

require 'tempfile'

# This module provides methods that make it easier to test Cops.
module CopHelper
  extend RSpec::SharedContext

  @integrated_plugins = false

  # Whether the specs run on one of the Prism parser engines.
  def self.prism_engine?
    %w[parser_prism prism].include?(ENV.fetch('PARSER_ENGINE', nil))
  end

  class << self
    attr_accessor :integrated_plugins
  end

  let(:ruby_version) do
    # The minimum version Prism can parse is 3.3.
    CopHelper.prism_engine? ? 3.3 : RuboCop::TargetRuby::DEFAULT_VERSION
  end
  let(:parser_engine) do
    engine = ENV.fetch('PARSER_ENGINE', :parser_whitequark).to_sym
    # The maximum version Parser can correctly parse is 3.3.
    engine == :parser_whitequark && ruby_version >= 3.4 ? :parser_prism : engine
  end
  let(:rails_version) { false }

  before(:all) do
    next if ENV['RUBOCOP_CORE_DEVELOPMENT']
    next if CopHelper.integrated_plugins

    plugins = Gem.loaded_specs.filter_map do |feature_name, feature_specification|
      feature_name if feature_specification.metadata['default_lint_roller_plugin']
    end
    RuboCop::Plugin.integrate_plugins(RuboCop::Config.new, plugins)
    CopHelper.integrated_plugins = true
  end

  def inspect_source(source, file = nil, allow_invalid_ruby: false)
    RuboCop::Formatter::DisabledConfigFormatter.config_to_allow_offenses = {}
    RuboCop::Formatter::DisabledConfigFormatter.detected_styles = {}
    _investigate(cop, parse_processed_source(source, file, allow_invalid_ruby: allow_invalid_ruby))
  end

  def parse_processed_source(source, file = nil, allow_invalid_ruby: false)
    processed_source = parse_source(source, file)
    return processed_source if allow_invalid_ruby || processed_source.valid_syntax?

    raise 'Error parsing example code: ' \
          "#{processed_source.diagnostics.map(&:render).join("\n")}"
  end

  def parse_source(source, file = nil)
    if file.respond_to?(:write)
      file.write(source)
      file.rewind
      file = file.path
    end

    processed_source = RuboCop::ProcessedSource.new(
      source, ruby_version, file, parser_engine: parser_engine
    )
    processed_source.config = configuration
    processed_source.registry = registry
    processed_source
  end

  def configuration
    @configuration ||= if defined?(config)
                         config
                       else
                         RuboCop::Config.new({}, "#{Dir.pwd}/.rubocop.yml")
                       end
  end

  def registry
    @registry ||= begin
      keys = configuration.keys
      cops =
        keys.map { |directive| RuboCop::Cop::Registry.global.find_cops_by_directive(directive) }
            .flatten
      cops << cop_class if defined?(cop_class) && !cops.include?(cop_class)
      cops.compact!
      RuboCop::Cop::Registry.new(cops)
    end
  end

  def autocorrect_source_file(source)
    Tempfile.open('tmp') { |f| autocorrect_source(source, f) }
  end

  def autocorrect_source(source, file = nil)
    RuboCop::Formatter::DisabledConfigFormatter.config_to_allow_offenses = {}
    RuboCop::Formatter::DisabledConfigFormatter.detected_styles = {}
    cop.instance_variable_get(:@options)[:autocorrect] = true
    processed_source = parse_source(source, file)
    _investigate(cop, processed_source)

    @last_corrector.rewrite
  end

  def _investigate(cop, processed_source)
    team = RuboCop::Cop::Team.new([cop], configuration, raise_error: true)
    report = team.investigate(processed_source)
    @last_corrector = report.correctors.first || RuboCop::Cop::Corrector.new(processed_source)
    report.offenses.reject(&:disabled?)
  end
end

module RuboCop
  module Cop
    # Monkey-patch Cop for tests to provide easy access to messages and
    # highlights.
    class Cop
      def messages
        offenses.sort.map(&:message)
      end

      def highlights
        offenses.sort.map { |o| o.location.source }
      end
    end
  end
end
