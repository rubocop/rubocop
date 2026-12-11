# frozen_string_literal: true

require 'open3'

module RuboCop
  # Finds the lines of a file that differ from a git revision, which is what
  # `--changed-lines` narrows the offenses to.
  #
  # git is asked once per file, about the file as it is on disk. Autocorrection
  # then rewrites the source in memory, pass after pass, and the lines are
  # followed through each rewrite: a changed line that a correction moves or
  # replaces is still a changed line, and a line that a correction rewrites
  # for another reason doesn't become one.
  #
  # @api private
  class ChangedLines
    HUNK = /^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@/.freeze

    # @param revision [String] what `--changed` was given
    def initialize(revision)
      @revision = revision
    end

    # @param path [String] the file
    # @param source [String] its source, as it is being inspected
    # @return [Set<Integer>, nil] the changed lines, counted from 1, or `nil`
    #   when git doesn't track the file and so every line is new
    def in(path, source)
      lines = path == @path ? followed_into(source) : lines_on_disk(path)

      @path = path
      @source = source
      @lines = lines
    end

    private

    def followed_into(source)
      return @lines if @lines.nil? || source == @source

      UnifiedDiff.new(@path, @source, source).follow(@lines)
    end

    def lines_on_disk(path)
      diff = git('diff', '--no-color', '--no-ext-diff', '--unified=0', @revision, '--', path)
      return if diff.nil? || (diff.empty? && untracked?(path))

      diff.scan(HUNK).each_with_object(Set.new) do |(start, count), lines|
        start = start.to_i
        lines.merge(start...(start + (count || 1).to_i))
      end
    end

    def untracked?(path)
      !git('ls-files', '--error-unmatch', '--', path)
    end

    # `--changed` has asked git about the revision by now and stopped the run
    # if git couldn't answer, except in a repository without commits, where
    # every file is new.
    def git(*args)
      stdout, _stderr, status = Open3.capture3('git', *args)

      stdout if status.success?
    end
  end
end
