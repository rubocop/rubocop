# frozen_string_literal: true

module RuboCop
  module Cop
    module Bundler
      # Checks that a lockfile written by Bundler 2.6 or later has a `CHECKSUMS` section.
      #
      # Bundler 2.6 and 2.7 don't record checksums in a lockfile by default. Bundler 4 records
      # them in a newly created lockfile by default, but it leaves an existing lockfile as it is.
      # A lockfile without checksums is not protected against a compromised gem source until
      # `bundle lock --add-checksums`, available since Bundler 2.6, is run.
      #
      # A lockfile without `BUNDLED WITH`, or one written by a Bundler version older than 2.6,
      # is ignored.
      #
      # NOTE: Only the lockfile that RuboCop resolves for the configuration is checked, which is
      # the same `Gemfile.lock` or `gems.locked` used to detect `TargetRubyVersion`. The lockfile
      # of a nested `Gemfile` is not checked unless its directory has its own `.rubocop.yml`.
      # Since `Gemfile.lock` is looked for before `gems.locked`, `gems.locked` is not checked
      # when a `Gemfile.lock` is found in its directory or above.
      # When the lockfile is not committed, the result depends on the local lockfile.
      #
      # @example
      #   # bad
      #   # Gemfile.lock
      #   #
      #   # BUNDLED WITH
      #   #   4.0.0
      #
      #   # good
      #   # Gemfile.lock
      #   #
      #   # CHECKSUMS
      #   #   foo (1.0.0) sha256=...
      #   #
      #   # BUNDLED WITH
      #   #   4.0.0
      #
      class MissingLockfileChecksums < Base
        MSG = '`%<file>s` has no `CHECKSUMS` section. Run `bundle lock --add-checksums` to add it.'
        MINIMUM_BUNDLER_VERSION = Gem::Version.new('2.6.0')
        BUNDLED_WITH = /^BUNDLED WITH\r?\n[ \t]+(\S+)/.freeze
        CHECKSUMS = /^CHECKSUMS\r?$/.freeze

        def on_new_investigation
          lockfile_path = lockfile_path_without_checksums
          return if lockfile_path.nil?
          return if lockfile_path != sibling_lockfile_path

          add_global_offense(format(MSG, file: File.basename(lockfile_path)))
        end

        # This value is part of the cache key of every file inspected with this config,
        # so it carries the verdict only. A digest of the lockfile would discard
        # the whole cache on every `bundle update`.
        def external_dependency_checksum
          lockfile_path_without_checksums
        end

        private

        # The lockfile resolved for the config may belong to another Gemfile,
        # e.g. when a nested Gemfile is inspected with the config of the project root.
        def sibling_lockfile_path
          gemfile_path = File.expand_path(processed_source.file_path)
          return gemfile_path.sub(/\.rb\z/, '.locked') if File.basename(gemfile_path) == 'gems.rb'

          "#{gemfile_path}.lock"
        end

        def lockfile_path_without_checksums
          lockfile_path = config.bundler_lock_file_path
          return if lockfile_path.nil?

          lockfile = read_lockfile(lockfile_path)
          return if lockfile.nil?
          return unless checksums_supported?(lockfile)
          return if lockfile.match?(CHECKSUMS)

          lockfile_path
        end

        def read_lockfile(lockfile_path)
          File.binread(lockfile_path)
        rescue SystemCallError
          nil
        end

        def checksums_supported?(lockfile)
          version = lockfile[BUNDLED_WITH, 1]
          return false if version.nil? || !Gem::Version.correct?(version)

          Gem::Version.new(version) >= MINIMUM_BUNDLER_VERSION
        end
      end
    end
  end
end
