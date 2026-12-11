# frozen_string_literal: true

module RuboCop
  module Ext
    # Extensions to AST::ProcessedSource for our cached comment_config
    module ProcessedSource
      attr_accessor :registry, :config

      # The lines `--changed-lines` narrows the offenses to, counted from 1.
      # `nil` when the option isn't used or the whole file is new.
      #
      # @return [Set<Integer>, nil]
      attr_accessor :changed_lines

      def comment_config
        @comment_config ||= CommentConfig.new(self)
      end

      # The scopes and local variables of the source, analyzed on first use.
      #
      # @return [Cop::VariableForce::Analysis]
      def variable_analysis
        @variable_analysis ||= Cop::VariableForce::Analysis.new(self)
      end

      def disabled_line_ranges
        comment_config.cop_disabled_line_ranges
      end
    end
  end
end

RuboCop::ProcessedSource.include RuboCop::Ext::ProcessedSource
