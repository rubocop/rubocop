# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for calls to `Kernel#format` or `Kernel#sprintf` that are redundant.
      #
      # Calling `format` with only a single string or constant argument is redundant,
      # as it can be replaced by the string or constant itself.
      #
      # Also looks for `format` calls where the arguments are literals that can be
      # inlined into a string easily. This applies to the `%s`, `%d`, `%i`, `%u`, and
      # `%f` format specifiers.
      #
      # @safety
      #   This cop's autocorrection is unsafe because string object returned by
      #   `format` and `sprintf` are never frozen. If `format('string')` is autocorrected to
      #   `'string'`, `FrozenError` may occur when calling a destructive method like `String#<<`.
      #   Consider using `'string'.dup` instead of `format('string')`.
      #   Additionally, since the necessity of `dup` cannot be determined automatically,
      #   this autocorrection is inherently unsafe.
      #
      #   [source,ruby]
      #   ----
      #   # frozen_string_literal: true
      #
      #   format('template').frozen? # => false
      #   'template'.frozen?         # => true
      #   ----
      #
      # @example
      #
      #   # bad
      #   format('the quick brown fox jumps over the lazy dog.')
      #   sprintf('the quick brown fox jumps over the lazy dog.')
      #
      #   # good
      #   'the quick brown fox jumps over the lazy dog.'
      #
      #   # bad
      #   format(MESSAGE)
      #   sprintf(MESSAGE)
      #
      #   # good
      #   MESSAGE
      #
      #   # bad
      #   format('%s %s', 'foo', 'bar')
      #   sprintf('%s %s', 'foo', 'bar')
      #
      #   # good
      #   'foo bar'
      #
      class RedundantFormat < Base # rubocop:disable Metrics/ClassLength
        extend AutoCorrector

        MSG = 'Use `%<prefer>s` directly instead of `%<method_name>s`.'

        RESTRICT_ON_SEND = %i[format sprintf].to_set.freeze
        ACCEPTABLE_LITERAL_TYPES = %i[str dstr sym dsym numeric boolean nil].freeze

        # @!method format_without_additional_args?(node)
        def_node_matcher :format_without_additional_args?, <<~PATTERN
          (send {(const {nil? cbase} :Kernel) nil?} %RESTRICT_ON_SEND ${str dstr const})
        PATTERN

        # @!method rational_number?(node)
        def_node_matcher :rational_number?, <<~PATTERN
          {rational (send int :/ rational) (begin rational) (begin (send int :/ rational))}
        PATTERN

        # @!method complex_number?(node)
        def_node_matcher :complex_number?, <<~PATTERN
          {complex (send int :+ complex) (begin complex) (begin (send int :+ complex))}
        PATTERN

        # @!method find_hash_value_node(node, name)
        def_node_search  :find_hash_value_node, <<~PATTERN
          (pair (sym %1) $_)
        PATTERN

        # @!method splatted_arguments?(node)
        def_node_matcher :splatted_arguments?, <<~PATTERN
          (send _ %RESTRICT_ON_SEND <{
            splat
            (hash <kwsplat ...>)
          } ...>)
        PATTERN

        def on_send(node)
          format_without_additional_args?(node) do |value|
            next if string_with_format_sequence?(value)

            replacement = escape_control_chars(value.source)

            add_offense(node, message: message(node, replacement)) do |corrector|
              corrector.replace(node, replacement)
            end
            return
          end

          detect_unnecessary_fields(node)
        end

        private

        # A single-argument `format` whose string still contains a format sequence is
        # not redundant: `format('%s')` raises at runtime, and `format('%%')` returns
        # `'%'`, so replacing it with the literal would change behavior.
        def string_with_format_sequence?(node)
          string = static_string_value(node)
          return false unless string

          RuboCop::Cop::Utils::FormatString.new(string).format_sequences.any?
        end

        def static_string_value(node)
          if node.str_type?
            node.value
          elsif node.dstr_type?
            node.children.select(&:str_type?).map(&:value).join
          end
        end

        def message(node, prefer)
          format(MSG, prefer: prefer, method_name: node.method_name)
        end

        def detect_unnecessary_fields(node)
          template, *arguments = node.arguments
          return unless template&.str_type?
          return if arguments.empty? || splatted_arguments?(node)
          return if node.each_descendant(:any_str).any?(&:heredoc?)

          register_all_fields_literal(node, template.value, arguments)
        end

        def register_all_fields_literal(node, string, arguments)
          return unless all_fields_literal?(string, arguments.dup)

          format_arguments = argument_values(arguments)
          begin
            formatted_string = format(string, *format_arguments)
          rescue ArgumentError
            return
          end
          replacement = quote(formatted_string, node)

          add_offense(node, message: message(node, replacement)) do |corrector|
            corrector.replace(node, replacement)
          end
        end

        # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        def all_fields_literal?(string, arguments)
          count = 0
          sequences = RuboCop::Cop::Utils::FormatString.new(string).format_sequences
          return false unless sequences.any?

          sequences.each do |sequence|
            next if sequence.percent?
            next if unknown_variable_width?(sequence, arguments)

            hash = arguments.detect(&:hash_type?)
            next unless (argument = find_argument(sequence, arguments, hash))
            next unless matching_argument?(sequence, argument)
            next if (sequence.width || sequence.precision) && argument.type?(:dstr, :dsym)

            count += 1
          end

          sequences.size == count
        end

        # If the sequence has a variable (`*`) width, it cannot be autocorrected
        # if the width is not given as a numeric literal argument
        def unknown_variable_width?(sequence, arguments)
          return false unless sequence.variable_width?

          argument = positional_argument(arguments, sequence.variable_width_argument_number)
          argument.nil? || !numeric?(argument)
        end

        # rubocop:disable-next Metrics/AbcSize
        def find_argument(sequence, arguments, hash)
          if hash && (sequence.annotated? || sequence.template?)
            find_hash_value_node(hash, sequence.name.to_sym).first
          elsif sequence.variable_width?
            # If the specifier contains `*`, the argument for the width can be ignored.
            arguments.delete_at(sequence.variable_width_argument_number - 1)
            arguments.shift
          elsif sequence.arg_number
            positional_argument(arguments, sequence.arg_number.to_i)
          else
            arguments.shift
          end
        end

        def matching_argument?(sequence, argument)
          # Template specifiers don't give a type, any acceptable literal type is ok.
          return argument.type?(*ACCEPTABLE_LITERAL_TYPES) if sequence.template?

          # An argument matches a specifier if it can be easily converted
          # to that type.
          case sequence.type
          when 's'
            argument.type?(*ACCEPTABLE_LITERAL_TYPES)
          when 'd', 'i', 'u'
            integer?(argument)
          when 'f'
            float?(argument)
          else
            false
          end
        end

        # `Array#[]` raises `RangeError` for an index beyond the 64-bit range
        # (e.g. `format('%*9999999999999999999999$d', 1)`) instead of returning `nil`,
        # so the index needs to be checked before accessing the array.
        def positional_argument(arguments, number)
          index = number - 1

          arguments[index] if index < arguments.size
        end

        def numeric?(argument)
          argument.type?(:numeric, :str) ||
            rational_number?(argument) ||
            complex_number?(argument)
        end

        def integer?(argument)
          numeric?(argument) && Integer(argument_value(argument), exception: false)
        end

        def float?(argument)
          numeric?(argument) && Float(argument_value(argument), exception: false)
        end

        # Add correct quotes to the formatted string, preferring retaining the existing
        # quotes if possible.
        def quote(string, node)
          interpolations = interpolation_sources(node)
          literal = with_existing_quotes(string, node)
          return literal if evaluates_to?(literal, string, interpolations)
          return to_string_literal(string) if interpolations.empty?

          "\"#{escape_around_interpolations(string, interpolations)}\""
        end

        def interpolation_sources(node)
          node.each_node(:dstr, :dsym).flat_map do |str|
            str.child_nodes.reject { |child| child.type?(:str, :dstr) }
               .map { |child| interpolation_source(child) }
          end
        end

        # Variables can be interpolated without braces (`"#@foo"`), in which case
        # the source of the node has neither the `#` nor the braces.
        def interpolation_source(node)
          node.begin_type? ? node.source : "\#{#{node.source}}"
        end

        def with_existing_quotes(string, node)
          str_node = node.first_argument
          start_delimiter, end_delimiter = [str_node.loc.begin, str_node.loc.end].map(&:source)

          # If there is any interpolation, the delimiters need to be changed potentially
          if node.each_descendant(:dstr, :dsym).any?
            case start_delimiter
            when "'"
              start_delimiter = end_delimiter = '"'
            when /\A%q(.)/
              start_delimiter = "%Q#{Regexp.last_match[1]}"
            end
          end

          "#{start_delimiter}#{escape_control_chars(string)}#{end_delimiter}"
        end

        # The literal may not be equivalent to the string if that contains characters with a
        # special meaning inside the quotes, like the quotes themselves, a backslash or `#{`.
        def evaluates_to?(literal, string, interpolations)
          ast = parse(literal).ast
          ast&.type?(:str, :dstr) && ast.value == string &&
            (interpolation_sources(ast) - interpolations).empty?
        end

        def escape_around_interpolations(string, interpolations)
          parts = string.split(/(#{Regexp.union(interpolations)})/)
          parts.map { |part| interpolations.include?(part) ? part : part.inspect[1..-2] }.join
        end

        # Escape any control characters in the string (eg. `\t` or `\n` become `\\t` or `\\n`)
        def escape_control_chars(string)
          string.gsub(/\p{Cc}/) { |s| s.dump[1..-2] }
        end

        def argument_values(arguments)
          arguments.map { |argument| argument_value(argument) }
        end

        def argument_value(argument)
          argument = argument.children.first if argument.begin_type?

          # `nil` formats to an empty string (`format('%s', nil) == ''`), not the
          # literal `'nil'` that `argument.source` would return.
          return if argument.nil_type?

          typed_argument_value(argument)
        end

        def typed_argument_value(argument)
          if argument.type?(:dstr, :dsym)
            interpolated_value(argument)
          elsif argument.hash_type?
            hash_value(argument)
          elsif rational_number?(argument)
            rational_value(argument)
          elsif complex_number?(argument)
            complex_value(argument)
          elsif argument.respond_to?(:value)
            argument.value
          else
            argument.source
          end
        end

        # Like `argument.value`, but interpolations stay interpolations.
        def interpolated_value(node)
          node.children.map do |child|
            case child.type
            when :str then child.value
            when :dstr then interpolated_value(child)
            else interpolation_source(child)
            end
          end.join
        end

        def hash_value(hash_node)
          hash_node.each_pair.with_object({}) do |pair, hash|
            hash[pair.key.value] = argument_value(pair.value)
          end
        end

        def rational_value(rational_node)
          rational_node.source.to_r
        end

        def complex_value(complex_node)
          Complex(complex_node.source)
        end
      end
    end
  end
end
