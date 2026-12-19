# frozen_string_literal: true

module RuboCop
  # A wrapper around patterns array to perform optimized search.
  #
  # For projects with a large set of rubocop todo files, most items in `Exclude`/`Include`
  # are exact file names. It is wasteful to linearly check the list of patterns over and over
  # to check if the file is relevant to the cop.
  #
  # This class partitions an array of patterns into a set of exact match strings and the rest
  # of the patterns. This way we can firstly do a cheap check in the set and then proceed via
  # the costly patterns check, if needed.
  # @api private
  class FilePatterns
    # A path is looked up only while its file is inspected: in its relative and absolute forms,
    # by every cop sharing these patterns. Remembering a handful of paths keeps those hits without
    # holding a result for every file of the run.
    MATCH_CACHE_SIZE = 8

    @cache = {}.compare_by_identity
    @by_content = {}

    # Each cop's config holds its own copy of a pattern list, so lists are also shared by content:
    # cops with the same `Include` or `Exclude` list then share the results cached for a file.
    def self.from(patterns)
      @cache[patterns] ||= @by_content.fetch(patterns) do
        @by_content[patterns.dup.freeze] = new(patterns)
      end
    end

    def initialize(patterns)
      @strings = Set.new
      @patterns = []
      @match_cache = {}
      partition_patterns(patterns)
      @regexps = @patterns.grep(Regexp)
      @only_absolute_strings = (@strings.to_a + @patterns).all? do |pattern|
        !pattern.is_a?(String) || PathUtil.absolute?(pattern)
      end
    end

    def match?(path)
      cached = @match_cache[path]
      return cached unless cached.nil?

      @match_cache.clear if @match_cache.size >= MATCH_CACHE_SIZE
      @match_cache[path] = uncached_match?(path)
    end

    private

    def uncached_match?(path)
      # `Exclude` lists are made absolute when the config is loaded, and an absolute pattern
      # can never match a relative path, so only regexps are left to try.
      if @only_absolute_strings && !PathUtil.absolute?(path)
        return @regexps.any? { |pattern| PathUtil.match_path?(pattern, path) }
      end

      @strings.include?(path) || @patterns.any? { |pattern| PathUtil.match_path?(pattern, path) }
    end

    def partition_patterns(patterns)
      patterns.each do |pattern|
        if pattern.is_a?(String) && !pattern.match?(/[*{\[?]/)
          @strings << pattern
        else
          @patterns << pattern
        end
      end
    end
  end
end
