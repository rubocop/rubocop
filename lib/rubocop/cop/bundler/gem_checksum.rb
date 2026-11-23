# frozen_string_literal: true

module RuboCop
  module Cop
    module Bundler
      # Verifies each gem has a checksum in the lockfile. Excludes path and git gems as bundler does
      # not support checksums for path/git-installed gems.
      #
      # @example EnforcedBundlerChecksumStyle: disallowed
      #   # The checksum for bundler itself should not be in the lockfile.
      #
      #   # bad
      #   #CHECKSUMS
      #   #  bundler (4.0.20) sha256=7978a8...
      #   #  dep (1.0.0) sha256=9650a7...
      #
      #   # good
      #   #CHECKSUMS
      #   #  dep (1.0.0) sha256=9650a7...
      #
      # @example EnforcedBundlerChecksumStyle: optional (default)
      #   # The checksum for bundler itself may or may not be in the lockfile.
      #
      # @example EnforcedBundlerChecksumStyle: required
      #   # The checksum for bundler itself should be in the lockfile.
      #
      #   # bad
      #   #CHECKSUMS
      #   #  dep (1.0.0) sha256=9650a7...
      #
      #   # good
      #   #CHECKSUMS
      #   #  bundler (4.0.20) sha256=7978a8...
      #   #  dep (1.0.0) sha256=9650a7...
      class GemChecksum < Base
        include Formatter::TextUtil

        BUNDLER_GEM_NAME = 'bundler'
        GEMS_ALLOWED_CHECKSUM_WITHOUT_SPEC = [BUNDLER_GEM_NAME].freeze
        MISSING_CHECKSUMS_MSG =
          'Corresponding lockfile has no checksums section, run `bundle lock --add-checksums`.'
        BUNDLER_CHECKSUM_DISALLOWED_MSG =
          'Corresponding lockfile should not contain checksum for `bundler` gem.'
        LOCKFILES_GLOB = '**/{*.gemfile.lock,Gemfile*.lock,gems.locked}'
        UNREADABLE_LOCKFILE = '_'

        # The result of parsing a lockfile
        class ParsedLockfile
          SECTION_HEADING_PATTERN = /\A[A-Z]+( [A-Z]+)*\z/.freeze
          SPECS_SUBHEADING_PATTERN = /\A  specs:\z/.freeze
          GEM_SPEC_LINE_PATTERN = /\A    (?<name>\S+) \((?<version>.+)\)\z/.freeze
          CHECKSUM_LINE_PATTERN = /\A  (?<name>\S+) \((?<version>.+)\) sha256=[0-9a-f]{64}\z/.freeze

          attr_reader :path, :sections, :specs, :checksums

          def self.for(gemfile_path)
            gemfile_pathname = Pathname(gemfile_path)
            lockfile_path = if gemfile_pathname.basename.to_s == 'gems.rb'
                              # gems.rb gives gems.locked
                              gemfile_pathname.sub_ext('.locked')
                            else
                              # Any other gemfile appends .lock
                              gemfile_pathname.sub(/$/, '.lock')
                            end

            new(lockfile_path) if lockfile_path.file?
          end

          def initialize(path)
            @path = path
            @sections = []
            @specs = Set.new
            @checksums = []
            @in_specs = nil
            parse(path)
          end

          def parse(path)
            path.readlines.each { |line| parse_line(line) }
          end

          def parse_line(line)
            line.chomp!
            case line
            when SECTION_HEADING_PATTERN
              add_section(line)
              @in_specs = false
            when SPECS_SUBHEADING_PATTERN
              @in_specs = true
            else
              if in_gem_section? && @in_specs
                add_spec(line)
              elsif in_checksums_section?
                add_checksum(line)
              end
            end
          end

          def add_section(section)
            @sections << section
          end

          def add_spec(line)
            match_data = line.match(GEM_SPEC_LINE_PATTERN)
            @specs << [match_data[:name], match_data[:version]] if match_data
          end

          def add_checksum(line)
            match_data = line.match(CHECKSUM_LINE_PATTERN)
            @checksums << [match_data[:name], match_data[:version]] if match_data
          end

          def in_gem_section?
            current_section == 'GEM'
          end

          def in_checksums_section?
            current_section == 'CHECKSUMS'
          end

          def missing_checksums_section?
            !sections.include? 'CHECKSUMS'
          end

          def bundler_checksum?
            checksums.any? { |name, _version| name == BUNDLER_GEM_NAME }
          end

          def current_section
            sections.last
          end

          def checksums_without_specs
            @checksums_without_specs ||= checksums - specs.to_a
          end

          def specs_without_checksums
            @specs_without_checksums ||=
              (specs - checksums).map { |name, version| "#{name} (#{version})" }
          end

          def duplicate_checksums
            @duplicate_checksums ||= checksums.tally.filter_map do |name_and_version, count|
              "#{name_and_version[0]} (#{name_and_version[1]})" if count > 1
            end
          end

          def unused_checksums
            @unused_checksums ||=
              checksums_without_specs
              .reject { |name, _version| GEMS_ALLOWED_CHECKSUM_WITHOUT_SPEC.include?(name) }
              .map { |name, version| "#{name} (#{version})" }
          end
        end

        def external_dependency_checksum
          return @external_dependency_checksum if defined?(@external_dependency_checksum)

          @external_dependency_checksum = lockfiles_checksum
        end

        def on_new_investigation
          lockfile = ParsedLockfile.for(processed_source.file_path)
          return unless lockfile

          if lockfile.missing_checksums_section?
            add_global_offense(MISSING_CHECKSUMS_MSG)
            return
          end

          if must_not_have_bundler_checksum? && lockfile.bundler_checksum?
            add_global_offense(BUNDLER_CHECKSUM_DISALLOWED_MSG)
          end

          check_for_missing_checksums(lockfile)
          check_for_unused_checksums(lockfile)
          check_for_duplicate_checksums(lockfile)
        end

        def check_for_missing_checksums(lockfile)
          problem_specs = lockfile.specs_without_checksums

          if must_have_bundler_checksum? && !lockfile.bundler_checksum?
            problem_specs << BUNDLER_GEM_NAME
          end

          return if problem_specs.empty?

          add_global_offense 'Corresponding lockfile missing checksum for ' \
                             "#{pluralize(problem_specs.size, 'gem')}: " \
                             "#{gem_list(problem_specs)}."
        end

        def check_for_unused_checksums(lockfile)
          return if lockfile.unused_checksums.empty?

          add_global_offense(
            'Corresponding lockfile has ' \
            "#{pluralize(lockfile.unused_checksums.size, 'unused gem checksum')} " \
            "for: #{gem_list(lockfile.unused_checksums)}."
          )
        end

        def check_for_duplicate_checksums(lockfile)
          return if lockfile.duplicate_checksums.empty?

          add_global_offense(
            'Corresponding lockfile has ' \
            "#{pluralize(lockfile.duplicate_checksums.size, 'duplicate gem checksum')} " \
            "for: #{gem_list(lockfile.duplicate_checksums)}."
          )
        end

        private

        def lockfiles_checksum
          paths = lockfile_paths
          return if paths.empty?

          digester = Digest::SHA1.new
          paths.each do |path|
            digester.update(path)
            digester.file(path)
          rescue Errno::ENOENT, Errno::EACCES, Errno::EPERM
            digester.update(UNREADABLE_LOCKFILE)
          end
          digester.hexdigest
        end

        def lockfile_paths
          base_dir = config.base_dir_for_path_parameters

          Dir.glob(LOCKFILES_GLOB, base: base_dir)
             .map { |path| File.join(base_dir, path) }
             .select { |path| File.file?(path) }
             .reject { |path| config.file_to_exclude?(path) }
             .sort
        end

        def gem_list(gems)
          gems.sort.map { |gem| "`#{gem}`" }.join(', ')
        end

        def must_have_bundler_checksum?
          bundler_checksum_option == 'required'
        end

        def must_not_have_bundler_checksum?
          bundler_checksum_option == 'disallowed'
        end

        def bundler_checksum_option
          cop_config.fetch('EnforcedBundlerChecksumStyle', 'optional')
        end
      end
    end
  end
end
