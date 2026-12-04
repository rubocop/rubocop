# frozen_string_literal: true

module RuboCop
  module Cop
    module Security
      # Checks for the use of `Kernel#open` and `URI.open` with dynamic
      # data.
      #
      # `Kernel#open` and `URI.open` enable not only file access but also process
      # invocation by prefixing a pipe symbol (e.g., `open("| ls")`).
      # So, it may lead to a serious security risk by using variable input to
      # the argument of `Kernel#open` and `URI.open`. It would be better to use
      # `File.open`, `IO.popen` or `URI.parse#open` explicitly.
      #
      # NOTE: `open` and `URI.open` with literal strings are not flagged by this
      # cop.
      #
      # `open` without a receiver is not flagged in a method of a class or module
      # that defines its own `open` method of the same kind (instance or singleton),
      # since the call goes to that method rather than to `Kernel#open`.
      #
      # @safety
      #   This cop could register false positives if `open` is redefined
      #   in a class and then used without a receiver in that class, when the
      #   definition is somewhere the cop cannot see, such as a parent class.
      #
      # @example
      #   # bad
      #   open(something)
      #   open("| #{something}")
      #   open("| foo")
      #   URI.open(something)
      #
      #   # good
      #   File.open(something)
      #   IO.popen(something)
      #   URI.parse(something).open
      #
      #   # good (literal strings)
      #   open("foo.text")
      #   URI.open("http://example.com")
      #   URI.parse(url).open
      #
      #   # good (the class defines its own `open` method)
      #   class Foo
      #     def read(path)
      #       open(path)
      #     end
      #
      #     def open(path)
      #       File.open(path)
      #     end
      #   end
      class Open < Base
        MSG = 'The use of `%<receiver>sopen` is a serious security risk.'
        RESTRICT_ON_SEND = %i[open].freeze

        # @!method open?(node)
        def_node_matcher :open?, <<~PATTERN
          (send ${nil? (const {nil? cbase} :URI)} :open $_ ...)
        PATTERN

        # @!method open_definition?(node)
        def_node_matcher :open_definition?, <<~PATTERN
          {(def :open ...) (defs self :open ...)}
        PATTERN

        def on_send(node)
          open?(node) do |receiver, code|
            return if safe?(code)
            return if receiver.nil? && open_method_defined?(node)

            message = format(MSG, receiver: receiver ? "#{receiver.source}." : 'Kernel#')
            add_offense(node.loc.selector, message: message)
          end
        end

        private

        def safe?(node)
          if simple_string?(node)
            safe_argument?(node.str_content)
          elsif composite_string?(node)
            safe?(node.children.first)
          else
            false
          end
        end

        def safe_argument?(argument)
          !argument.empty? && !argument.start_with?('|')
        end

        def simple_string?(node)
          node.str_type?
        end

        def composite_string?(node)
          interpolated_string?(node) || concatenated_string?(node)
        end

        def interpolated_string?(node)
          node.dstr_type?
        end

        def concatenated_string?(node)
          node.send_type? && node.method?(:+) && node.receiver.str_type?
        end

        def open_method_defined?(node)
          return false unless (def_node = node.each_ancestor(:any_def).first)
          return false unless (scope = method_scope(def_node))

          scope.each_descendant(def_node.type).any? do |definition|
            open_definition?(definition) && method_scope(definition).equal?(scope)
          end
        end

        # A block is a scope of its own, since a method defined in a block such as
        # `class_methods do` may belong to another object than the methods around it.
        def method_scope(def_node)
          def_node.each_ancestor(:class, :module, :sclass, :any_block).first
        end
      end
    end
  end
end
