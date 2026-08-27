# frozen_string_literal: true

module RuboCop
  # Defensive loader for the optional `rubydex` gem.
  #
  # When `AllCops/UseProjectIndex` is enabled in the user's configuration, RuboCop builds
  # a project-wide index using `Rubydex::Graph` and exposes it to cops that opt in.
  # The gem is intentionally not a runtime dependency; if it is not installed,
  # or if the running Ruby is older than what `rubydex` supports, RuboCop falls back to
  # its standard file-local behavior.
  module ProjectIndexLoader
    MINIMUM_RUBY_VERSION = '3.2'
    # The oldest `rubydex` the index-aware cops are known to work with. Rubydex is
    # pre-1.0 and changes its API between minor versions.
    MINIMUM_RUBYDEX_VERSION = '0.4.0'

    module_function

    # Returns whether the `rubydex` gem can be loaded. The result is memoized
    # for the lifetime of the process.
    def available?
      return @available if defined?(@available)

      @available = supported_ruby? && try_require && supported_rubydex?
    end

    def supported_ruby?
      RUBY_VERSION >= MINIMUM_RUBY_VERSION
    end

    # The version of the loaded `rubydex` gem, or `nil` when it could not be loaded.
    def rubydex_version
      Rubydex::VERSION if defined?(Rubydex::VERSION)
    end

    def supported_rubydex?
      version = rubydex_version
      !version.nil? && Gem::Version.new(version) >= Gem::Version.new(MINIMUM_RUBYDEX_VERSION)
    end

    def warn_unavailable
      return if @warned

      @warned = true

      warn Rainbow(<<~MSG).yellow
        `AllCops/UseProjectIndex` is enabled but #{unavailable_reason}
        Analyses that use the project index will be skipped.
      MSG
    end

    def unavailable_reason
      if !supported_ruby?
        "`rubydex` requires Ruby #{MINIMUM_RUBY_VERSION} or later (current: #{RUBY_VERSION})."
      elsif rubydex_version.nil?
        "the `rubydex` gem is not installed. Add `gem 'rubydex'` to your Gemfile."
      else
        "`rubydex` #{MINIMUM_RUBYDEX_VERSION} or later is required " \
          "(current: #{rubydex_version}). Update the `rubydex` gem."
      end
    end

    def try_require
      require 'rubydex'
      true
    rescue LoadError
      false
    end

    # Builds and resolves a `Rubydex::Graph` for the given file paths. Returns the resolved graph,
    # or `nil` if the build fails. This is the only place in RuboCop that depends on the concrete
    # `Rubydex::Graph` API, so callers (e.g. `Runner`) do not need to know which Rubydex classes
    # or methods are involved.
    def build_index(paths)
      graph = Rubydex::Graph.new
      graph.index_all(paths.map(&:to_s) + core_definition_paths(graph))
      graph.resolve
      graph
    rescue StandardError => e
      warn Rainbow("rubydex index build failed: #{e.message}. Continuing without it.").yellow
    end

    # The RBS signature files of Ruby's core and standard library. Rubydex declares
    # `BasicObject`, `Kernel`, `Object`, `Module` and `Class` with empty bodies so that
    # ancestries linearize, but their members come from these files alone. Without them
    # the index cannot tell "this name does not exist" from "this name is core", and a
    # lookup does not stop where Ruby stops: `Foo.new` finds no `Class#new` in the
    # singleton ancestry and walks on into `Object`'s instance methods, where a single
    # top-level `def new` answers every constructor lookup in the project.
    #
    # Rubydex gathers these paths for `Graph#index_workspace`, which RuboCop does not use:
    # the index is built from RuboCop's own target list, so that `AllCops/Include` and
    # `Exclude` govern it and every inspected file is indexed. No public API exposes the
    # paths on their own yet (Shopify/rubydex#1027), hence the `send`; versions without
    # the method, and systems without an `rbs` gem, simply contribute nothing.
    def core_definition_paths(graph)
      return [] unless graph.respond_to?(:add_core_rbs_definition_paths, true)

      [].tap { |paths| graph.send(:add_core_rbs_definition_paths, paths) }
    end

    # The Ruby source files of every gem in the project's bundle, for
    # `AllCops/ProjectIndexIncludesGems`. Returns an empty array when RuboCop
    # does not run inside Bundler, so the option silently degrades to
    # project-only indexing.
    def bundled_gem_source_files
      return [] unless defined?(Bundler) && Bundler::SharedHelpers.in_bundle?

      Bundler.load.specs.flat_map do |spec|
        Dir.glob(File.join(spec.full_gem_path, 'lib', '**', '*.rb'))
      end
    rescue StandardError => e
      message = "rubydex bundle indexing failed: #{e.message}. Indexing the project only."
      warn Rainbow(message).yellow
      []
    end
  end
end
