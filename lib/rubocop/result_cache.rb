# frozen_string_literal: true

require 'digest/sha1'
require 'find'
require 'zlib'
require_relative 'cache_config'

module RuboCop
  # Provides functionality for caching RuboCop runs.
  # @api private
  class ResultCache
    NON_CHANGING = %i[color format formatters out debug display_time fail_level
                      fix_layout autocorrect safe_autocorrect autocorrect_all
                      cache fail_fast stdin parallel].freeze

    DL_EXTENSIONS = ::RbConfig::CONFIG
                    .values_at('DLEXT', 'DLEXT2')
                    .reject { |ext| !ext || ext.empty? }
                    .map    { |ext| ".#{ext}" }
                    .freeze

    # Names the directories of the entries saved with `independent: true`.
    INDEPENDENT_PREFIX = 'independent-'

    # Remove old files so that the cache doesn't grow too big. When the
    # threshold MaxFilesInCache has been exceeded, the oldest 50% of all the
    # files in the cache are removed. The reason for removing so much is that
    # removing should be done relatively seldom, since there is a slight risk
    # that some other RuboCop process was just about to read the file, when
    # there's parallel execution and the cache is shared.
    def self.cleanup(config_store, verbose, cache_root_override = nil)
      return if inhibit_cleanup # OPTIMIZE: For faster testing
      return unless config_store.for_pwd.for_all_cops['MaxFilesInCache']

      rubocop_cache_dir = cache_root(config_store, cache_root_override)
      return unless File.exist?(rubocop_cache_dir)

      # We know the cache entries are 3 level deep, so globing
      # for `*/*/*` only returns files. The server keeps its state files at
      # the same depth, under `server`, so they are excluded here.
      files = Dir[File.join(rubocop_cache_dir, '*/*/*')] -
              Dir[File.join(rubocop_cache_dir, CacheConfig::SERVER_DIR, '*/*')]
      full_count = full_entry_count(files)
      return unless requires_file_removal?(full_count, config_store)

      remove_oldest_files(files, full_count, rubocop_cache_dir, verbose)
    end

    class << self
      # @api private
      attr_accessor :rubocop_required_features

      ResultCache.rubocop_required_features = []

      private

      # The entries of the cops without external dependencies come on top of
      # the full ones, one per version of an inspected file, so they count neither
      # toward the limit nor in how many files are removed: counted, a project
      # of over half the limit would lose half of its cache on every run. A
      # partial entry is touched when read, so the stale ones go first.
      def full_entry_count(files)
        files.count { |path| !File.basename(File.dirname(path)).start_with?(INDEPENDENT_PREFIX) }
      end

      def requires_file_removal?(file_count, config_store)
        file_count > 1 && file_count > config_store.for_pwd.for_all_cops['MaxFilesInCache']
      end

      def remove_oldest_files(files, full_count, rubocop_cache_dir, verbose)
        # Add 1 to half the number of files, so that we remove the file if
        # there's only 1 left.
        remove_count = (full_count / 2) + 1
        puts "Removing the #{remove_count} oldest files from #{rubocop_cache_dir}" if verbose
        sorted = files.sort_by { |path| File.mtime(path) }
        remove_files(sorted, remove_count)
      rescue Errno::ENOENT, Errno::EACCES, Errno::EPERM, Errno::EROFS
        # This can happen if parallel RuboCop invocations try to remove the
        # same files, or if the cache can't be written to. No problem.
        puts $ERROR_INFO if verbose
      end

      def remove_files(files, remove_count)
        # Batch file deletions, deleting over 130,000+ files will crash
        # File.delete.
        files[0, remove_count].each_slice(10_000).each do |files_slice|
          File.delete(*files_slice)
        end

        dirs = files.map { |f| File.dirname(f) }.uniq
        until dirs.empty?
          dirs.select! do |dir|
            Dir.rmdir(dir)
            true
          rescue SystemCallError # ENOTEMPTY etc
            false
          end
          dirs = dirs.map { |f| File.dirname(f) }.uniq
        end
      end
    end

    def self.cache_root(config_store, cache_root_override = nil)
      return @cache_root if @cache_root && !cache_root_override

      result = CacheConfig.root_dir do
        cache_root_override || config_store.for_pwd.for_all_cops['CacheRootDirectory']
      end
      @cache_root = result unless cache_root_override
      result
    end

    def self.allow_symlinks_in_cache_location?(config_store)
      config_store.for_pwd.for_all_cops['AllowSymlinksInCacheRootDirectory']
    end

    def self.reset_config_cache
      @cache_root = nil
    end

    attr_reader :path

    # With `independent: true`, the entry holds the offenses of the cops that
    # depend on nothing but the inspected file, so its key leaves out the
    # external dependencies of the others (`Cop::Team#externally_dependent_cops`).
    def initialize(file, team, options, config_store, cache_root_override = nil, # rubocop:disable Metrics/ParameterLists
                   independent: false)
      cache_root_override ||= options[:cache_root] if options[:cache_root]
      rubocop_cache_dir = ResultCache.cache_root(config_store, cache_root_override)
      @allow_symlinks_in_cache_location =
        ResultCache.allow_symlinks_in_cache_location?(config_store)
      config = config_store.for_file(file) if independent
      context = context_checksum(team, config, options, independent)
      @path = File.join(rubocop_cache_dir,
                        self.class.source_checksum,
                        independent ? "#{INDEPENDENT_PREFIX}#{context}" : context,
                        file_checksum(file, config_store))
      @cached_data = CachedData.new(file)
      @debug = options[:debug]
    end

    def debug?
      @debug
    end

    def valid?
      !@checksum_unavailable && File.exist?(@path)
    end

    def load
      puts "Loading cache from #{@path}" if debug?
      @cached_data.from_json(File.read(@path, encoding: Encoding::UTF_8))
    end

    # Cleanup removes the oldest files first, so an entry that outlives the ones
    # saved next to it is kept fresh while it is read.
    def touch
      FileUtils.touch(@path, nocreate: true)
    rescue SystemCallError
      nil
    end

    def save(offenses)
      return if @checksum_unavailable

      dir = File.dirname(@path)

      begin
        FileUtils.mkdir_p(dir)
      rescue Errno::EACCES, Errno::EPERM, Errno::EROFS => e
        warn "Couldn't create cache directory. Continuing without cache.\n  #{e.message}"
        return
      end

      # RuboCop must be in control of where its cached data is stored. A
      # symbolic link anywhere in the cache directory tree can be an
      # indication that a symlink attack is being waged.
      return if symlink_protection_triggered?(dir)

      write_cache_file(offenses)
    end

    private

    def symlink_protection_triggered?(path)
      !@allow_symlinks_in_cache_location && any_symlink?(path)
    end

    def any_symlink?(path)
      while path != File.dirname(path)
        if File.symlink?(path)
          warn "Warning: #{path} is a symlink, which is not allowed."
          return true
        end
        path = File.dirname(path)
      end
      false
    end

    def write_cache_file(offenses)
      preliminary_path = "#{@path}_#{rand(1_000_000_000)}"
      File.open(preliminary_path, 'w', encoding: Encoding::UTF_8) do |f|
        f.write(@cached_data.to_json(offenses))
      end
      # The preliminary path is used so that if there are multiple RuboCop
      # processes trying to save data for the same inspected file
      # simultaneously, the only problem we run in to is a competition who gets
      # to write to the final file. The contents are the same, so no corruption
      # of data should occur.
      FileUtils.mv(preliminary_path, @path)
    rescue Errno::EACCES, Errno::EPERM, Errno::EROFS => e
      FileUtils.rm_f(preliminary_path)
      warn "Couldn't write cache file. Continuing without cache.\n  #{e.message}"
    end

    def file_checksum(file, config_store)
      stat = File.stat(file)
      return unavailable_checksum unless stat.file?

      digester = Digest::SHA1.new
      digester.update("#{file}#{stat.mode}#{config_store.for_file(file).signature}")
      digester.file(file)
      digester.hexdigest
    rescue Errno::ENOENT
      # Spurious files that come and go should not cause a crash, at least not here.
      unavailable_checksum
    end

    # Every file that fails to checksum shares this sentinel value, so the cache entry
    # must be neither saved nor considered valid, or one file's cached results could be
    # served as another's.
    def unavailable_checksum
      @checksum_unavailable = true
      '_'
    end

    class << self
      attr_accessor :inhibit_cleanup

      # The checksum of the RuboCop program running the inspection.
      def source_checksum
        @source_checksum ||= begin
          digest = Digest::SHA1.new
          rubocop_extra_features
            .select { |path| File.file?(path) }
            .sort!
            .each do |path|
              digest << digest(path)
            end
          digest << RuboCop::Version::STRING << RuboCop::AST::Version::STRING
          digest.hexdigest
        end
      end

      # Return a hash of the options given at invocation, minus the ones that have
      # no effect on which offenses and disabled line ranges are found, and thus
      # don't affect caching.
      def relevant_options_digest(options)
        @relevant_options_digest ||= {}
        # The memo key must be a snapshot, not the live Hash: callers mutate their options
        # between runs (`--auto-gen-config` adds and removes `:only` between its phases),
        # and a stale entry keyed by the mutated object itself could be returned for options it
        # was not computed from.
        @relevant_options_digest[options.dup] ||= begin
          options = options.reject { |key, _| NON_CHANGING.include?(key) }
          options.to_s.gsub(/[^a-z]+/i, '_')
        end
      end

      private

      def digest(path)
        content = if path.end_with?(*DL_EXTENSIONS)
                    # Shared libraries often contain timestamps of when
                    # they were compiled and other non-stable data.
                    File.basename(path)
                  else
                    File.binread(path) # mtime not reliable
                  end
        Zlib.crc32(content).to_s
      end

      def rubocop_extra_features
        lib_root = File.join(File.dirname(__FILE__), '..')
        exe_root = File.join(lib_root, '..', 'exe')

        # Make sure to use an absolute path to prevent errors on Windows
        # when traversing the relative paths with symlinks.
        exe_root = File.absolute_path(exe_root)

        # These are all the files we have `require`d, all of RuboCop's own files whether loaded
        # or not (cops are loaded lazily, so which of them are in `$LOADED_FEATURES` varies from
        # run to run), plus everything in the exe directory. A change to any of them could affect
        # the cop output so we include them in the cache hash.
        rubocop_lib_files = Dir[File.join(File.absolute_path(lib_root), 'rubocop', '**', '*.rb')]
        source_files = $LOADED_FEATURES | rubocop_lib_files | Find.find(exe_root).to_a
        source_files -= ResultCache.rubocop_required_features # Rely on gem versions

        source_files
      end
    end

    # We combine team and options into a single "context" checksum to avoid
    # making file names that are too long for some filesystems to handle.
    # This context is for anything that's not (1) the RuboCop executable
    # checksum or (2) the inspected file checksum.
    def context_checksum(team, config, options, independent)
      keys = [dependencies_key(team, config, independent),
              self.class.relevant_options_digest(options)]
      Digest::SHA1.hexdigest(keys.join)
    end

    # An independent entry lacks the offenses of the cops left out, so it names
    # them: a cop that no longer depends on anything else (the project index
    # became unavailable) must not be served an entry that never ran it.
    def dependencies_key(team, config, independent)
      return team.external_dependency_checksum unless independent

      # Unlike the other key, this one does not change with every indexed
      # file, so it names what the configuration infers from the project.
      names = team.externally_dependent_cops.map(&:cop_name).sort.join(',')
      "independent:#{names}:#{config.inferred_targets_signature}"
    end
  end
end
