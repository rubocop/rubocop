# frozen_string_literal: true

RSpec.describe 'RuboCop::CLI --autocorrect', :isolated_environment do # rubocop:disable RSpec/DescribeClass
  subject(:cli) { RuboCop::CLI.new }

  include_context 'cli spec behavior'

  before do
    RuboCop::ConfigLoader.default_configuration = nil
    RuboCop::ConfigLoader.default_configuration.for_all_cops['SuggestExtensions'] = false
  end

  it 'keeps the rescue outside the call when correcting an empty hash' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        DisabledByDefault: true
      Style/EmptyLiteral:
        Enabled: true
      Style/RescueModifier:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      foo Hash.new rescue nil
    RUBY

    expect(cli.run(['-A', 'example.rb'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      begin
        foo({})
      rescue
        nil
      end
    RUBY
  end

  it 'preserves a hash literal when moving the bracket method dot' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        DisabledByDefault: true
      Style/HashConversion:
        Enabled: true
      Layout/DotPosition:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      x = Hash.
        [](:a, 1)
    RUBY

    expect(cli.run(['-A', 'example.rb'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      x = {
        :a => 1}
    RUBY
  end

  it 'preserves empty lines around a block body ending with an access modifier' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        DisabledByDefault: true
      Layout/EmptyLinesAroundAccessModifier:
        Enabled: true
        EnforcedStyle: only_before
      Layout/EmptyLinesAroundBlockBody:
        Enabled: true
        EnforcedStyle: empty_lines
    YAML
    create_file('example.rb', <<~RUBY)
      block do
        def foo
        end

        private
      end
    RUBY

    expect(cli.run(['--autocorrect-all'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      block do

        def foo
        end

        private

      end
    RUBY
    expect(cli.run(['--autocorrect-all'])).to eq(0)
    expect($stdout.string).to include('no offenses detected')
  end

  it 'does not introduce destructuring when For is corrected with HashEachMethods' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        DisabledByDefault: true
      Style/For:
        Enabled: true
      Style/HashEachMethods:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      for key, value, in hash
        puts key
      end
    RUBY

    expect(cli.run(['-A'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      hash.each_key do |key|
        puts key
      end
    RUBY
  end

  it 'does not correct ExtraSpacing in a hash that would be changed back' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/HashAlignment:
        EnforcedColonStyle: table
      Lint/UselessAssignment:
        Enabled: false
      Style/FrozenStringLiteralComment:
        Enabled: false
    YAML
    source = <<~RUBY
      hash = {
        alice: {
          age:  23,
          role: 'Director'
        },
        bob:   {
          age:  25,
          role: 'Consultant'
        }
      }
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect-all'])).to eq(0)
    expect(File.read('example.rb')).to eq(source)
  end

  it 'plays nicely with default cops in complex ExtraSpacing scenarios' do
    create_file('.rubocop.yml', <<~YAML)
      # These cops change indentation and thus need disabling in order for the
      # ExtraSpacing rules to apply to this scenario.

      Layout/BlockAlignment:
        Enabled: false

      Layout/ExtraSpacing:
        ForceEqualSignAlignment: true

      Layout/MultilineMethodCallBraceLayout:
        Enabled: false

      Lint/UselessAssignment:
        Enabled: false
    YAML

    source = <<~RUBY
      def batch
        @areas = params[:param].map do
                        var_1 = 123_456
                        variable_2 = 456_123
                   end
        @another = params[:param].map do
                     char_1 = begin
                                variable_1_1     = 'a'
                                variable_1_20  = 'b'

                                variable_1_300    = 'c'
                                # A Comment
                                variable_1_4000      = 'd'

                                variable_1_50000     = 'e'
                                puts 'a non-assignment statement without a blank line'
                                some_other_length_variable     = 'f'
                              end
                     var_2 = 456_123
                   end

        render json: @areas
      end
    RUBY

    create_file('example.rb', source)
    expect(cli.run(['--autocorrect-all'])).to eq(1)

    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      def batch
        @areas   = params[:param].map do
                     var_1      = 123_456
                     variable_2 = 456_123
                   end
        @another = params[:param].map do
                     char_1 = begin
                       variable_1_1  = 'a'
                       variable_1_20 = 'b'

                       variable_1_300  = 'c'
                       # A Comment
                       variable_1_4000 = 'd'

                       variable_1_50000           = 'e'
                       puts 'a non-assignment statement without a blank line'
                       some_other_length_variable = 'f'
                     end
                     var_2  = 456_123
                   end

        render json: @areas
      end
    RUBY
  end

  it 'corrects `Style/SelfAssignment` with `Layout/ExtraSpacing` ' \
     'when using `ForceEqualSignAlignment: true`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/ExtraSpacing:
        ForceEqualSignAlignment: true
    YAML
    create_file('example.rb', <<~RUBY)
      def f(max_keys, contents)
        max_keys = max_keys || 1000
        truncated_contents = contents[0...max_keys]
      end
    RUBY
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Layout/ExtraSpacing,Style/SelfAssignment'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def f(max_keys, contents)
        max_keys         ||= 1000
        truncated_contents = contents[0...max_keys]
      end
    RUBY
  end

  it 'corrects `Layout/SpaceAroundOperators` and `Layout/ExtraSpacing` ' \
     'offenses when using `ForceEqualSignAlignment: true`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/ExtraSpacing:
        ForceEqualSignAlignment: true
      Lint/UselessAssignment:
        Enabled: false
    YAML

    create_file('example.rb', <<~RUBY)
      test123456                = nil
      test1234                   = nil
      test1_test2_test3_test4_12 =nil
    RUBY

    expect(cli.run(['--autocorrect-all'])).to eq(1)

    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      test123456                 = nil
      test1234                   = nil
      test1_test2_test3_test4_12 = nil
    RUBY
  end

  it 'corrects `Layout/MultilineMethodCallIndentation` and `Layout/ExtraSpacing` offenses with a single-line `do`...`end` block' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/MultilineMethodCallIndentation:
        EnforcedStyle: indented
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo.bar do |x| x end
      .baz do  do_something end
    RUBY

    expect(
      cli.run(
        ['-a', '--only', 'Layout/ExtraSpacing,Layout/MultilineMethodCallIndentation']
      )
    ).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      foo.bar do |x| x end
        .baz do do_something end
    RUBY
  end

  it 'does not correct SpaceAroundOperators in a hash that would be changed back' do
    create_file('.rubocop.yml', <<~YAML)
      Style/HashSyntax:
        EnforcedStyle: hash_rockets

      Layout/HashAlignment:
        EnforcedHashRocketStyle: table

      Lint/UselessAssignment:
        Enabled: false
    YAML
    source = <<~RUBY
      a = { 1=>2, a => b }
      hash = {
        :alice => {
          :age  => 23,
          :role => 'Director'
        },
        :bob   => {
          :age  => 25,
          :role => 'Consultant'
        }
      }
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect-all'])).to eq(0)

    # 1=>2 is changed to 1 => 2. The rest is unchanged.
    # SpaceAroundOperators leaves it to HashAlignment when the style is table.
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      a = { 1 => 2, a => b }
      hash = {
        :alice => {
          :age  => 23,
          :role => 'Director'
        },
        :bob   => {
          :age  => 25,
          :role => 'Consultant'
        }
      }
    RUBY
  end

  it 'corrects `EnforcedHashRocketStyle: separator` of `Layout/HashAlignment` with ' \
     '`Layout/SpaceAroundOperators` when the first pair has extra spacing after its separator' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/HashAlignment:
        EnforcedHashRocketStyle: separator
    YAML
    source = <<~RUBY
      def f(policy_name, data, request_id)
        { 'Policy' =>  {
            'PolicyName' => policy_name,
            'PolicyDocument' => data
          },
          'IsTruncated' => false,
          'RequestId'   => request_id
        }
      end
    RUBY
    create_file('example.rb', source)
    expect(
      cli.run(['--autocorrect-all', '--only', 'Layout/HashAlignment,Layout/SpaceAroundOperators'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def f(policy_name, data, request_id)
        { 'Policy' =>  {
            'PolicyName' => policy_name,
        'PolicyDocument' => data
          },
          'IsTruncated' => false,
       'RequestId' => request_id
        }
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/HashAlignment` and `Layout/SpaceAroundOperators` when aligned hash rockets are not on adjacent lines' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/HashAlignment:
        EnforcedHashRocketStyle: separator
    YAML
    create_file('example.rb', <<~RUBY)
      {
        aaaa     => 1,
        bbbbbb => 'x' \\
          'y',
        ccccc     => 2,
        ddddddddddddddd => 3,
        eeeeee    => 4
      }
    RUBY

    expect(
      cli.run(['--autocorrect-all', '--only', 'Layout/HashAlignment,Layout/SpaceAroundOperators'])
    ).to eq(0)

    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      {
        aaaa => 1,
      bbbbbb => 'x' \\
          'y',
       ccccc => 2,
        ddddddddddddddd => 3,
      eeeeee => 4
      }
    RUBY
  end

  it 'corrects `Layout/FirstHashElementIndentation` with `EnforcedHashRocketStyle: separator` of `Layout/HashAlignment` when `Layout/LineLength` breaks a key into several lines' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/HashAlignment:
        EnforcedHashRocketStyle: separator
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def foo
        @foo_foo_foo_foo_foo_foo_foo ||= bar_bar_bar_bar.
                                         where{{
      baz_bar[:qux_qux] => 'p',
                                           quux_quux_quux_quux_quux_quux_quux_quux_q(self.corge_corge[:grault_grault_grault_grault], garply[:waldo]) => /garply/i}}.
                                         select{
                                           [
                                           ]
                                         }
      end
    RUBY

    status = cli.run(
      [
        '--autocorrect-all', '--only',
        'Layout/FirstArgumentIndentation,Layout/FirstHashElementIndentation,' \
        'Layout/LineLength,Layout/MultilineMethodCallIndentation'
      ]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      def foo
        @foo_foo_foo_foo_foo_foo_foo ||= bar_bar_bar_bar.
                                         where{{
                                           baz_bar[:qux_qux] => 'p',
                                           quux_quux_quux_quux_quux_quux_quux_quux_q(
                                             self.corge_corge[:grault_grault_grault_grault], garply[:waldo]) => /garply/i}}.
                                         select{
                                           [
                                           ]
                                         }
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/FirstHashElementIndentation`, `Layout/SpaceAfterComma`, and `Layout/ExtraSpacing` with a double splat' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/FirstHashElementIndentation:
        EnforcedStyle: align_braces
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      x = { **foo.bar do
        baz
      end,'a' => 1 }
    RUBY

    status = cli.run(
      [
        '--autocorrect-all', '--only',
        'Layout/FirstHashElementIndentation,Layout/SpaceAfterComma,Layout/ExtraSpacing'
      ]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      x = { **foo.bar do
        baz
      end, 'a' => 1 }
    RUBY
  end

  it 'corrects `EnforcedStyle: hash_rockets` of `Style/HashSyntax` with `Layout/HashAlignment`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/HashSyntax:
        EnforcedStyle: hash_rockets
    YAML
    source = <<~RUBY
      some_method(a: 'abc', b: 'abc',
              c: 'abc', d: 'abc'
              )
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/HashSyntax,Style/HashAlignment'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      some_method(:a => 'abc', :b => 'abc',
                  :c => 'abc', :d => 'abc'
              )
    RUBY
  end

  it 'corrects `EnforcedStyle: hash_rockets` of `Style/HashSyntax` with `Naming/RescuedExceptionsVariableName` for an omitted hash value' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.1
      Style/HashSyntax:
        EnforcedStyle: hash_rockets
    YAML
    create_file('example.rb', <<~RUBY)
      begin
      rescue => error
        do_something(error:)
      end
    RUBY

    expect(
      cli.run(
        ['--autocorrect-all', '--only', 'Naming/RescuedExceptionsVariableName,Style/HashSyntax']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      begin
      rescue => e
        do_something(:error => e)
      end
    RUBY
  end

  it 'does not correct `AllowInMultilineConditions: true` of `Style/ParenthesesAroundCondition` with `Style/RedundantParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/ParenthesesAroundCondition:
        AllowInMultilineConditions: true
    YAML
    source = <<~RUBY
      if (foo &&
          bar)
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect', '--only',
                    'Style/ParenthesesAroundCondition,' \
                    'Style/RedundantParentheses'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if (foo &&
          bar)
      end
    RUBY
  end

  it 'corrects `Style/Semicolon` without `Style/ParenthesesAroundCondition` removing parentheses around multiple expressions' do
    create_file('example.rb', <<~RUBY)
      if (foo; bar)
        do_something
      end
    RUBY
    expect(cli.run(['--autocorrect', '--only',
                    'Style/ParenthesesAroundCondition,Style/Semicolon'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if (foo
       bar)
        do_something
      end
    RUBY
  end

  it 'removes a redundant conditional require before rewriting the interpolation' do
    create_file('.rubocop.yml', <<~YAML)
      Style/EmptyStringInsideInterpolation:
        EnforcedStyle: ternary
    YAML
    create_file('example.rb', <<~'RUBY')
      "#{require 'enumerator' if condition
      require 'uri'}"
    RUBY

    cops = 'Lint/RedundantRequireStatement,Style/EmptyStringInsideInterpolation'
    expect(cli.run(['-A', '--only', cops])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~'RUBY')
      "#{if condition
      end
      require 'uri'}"
    RUBY
  end

  it 'corrects `Style/EmptyStringInsideInterpolation` with `Style/MethodCallWithArgsParentheses` omitting parentheses' do
    create_file('.rubocop.yml', <<~YAML)
      Style/EmptyStringInsideInterpolation:
        EnforcedStyle: ternary
      Style/MethodCallWithArgsParentheses:
        Enabled: true
        EnforcedStyle: omit_parentheses
    YAML
    create_file('example.rb', <<~'RUBY')
      "#{do_something('foo') if condition}"
    RUBY

    expect(
      cli.run(
        ['--autocorrect', '--only',
         'Style/EmptyStringInsideInterpolation,Style/MethodCallWithArgsParentheses']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~'RUBY')
      "#{condition ? do_something('foo') : ''}"
    RUBY
  end

  it 'corrects `Style/ParenthesesAroundCondition` with `Style/MethodCallWithArgsParentheses` omitting parentheses' do
    create_file('.rubocop.yml', <<~YAML)
      Lint/AssignmentInCondition:
        AllowSafeAssignment: false
      Style/ParenthesesAroundCondition:
        AllowSafeAssignment: false
      Style/MethodCallWithArgsParentheses:
        Enabled: true
        EnforcedStyle: omit_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      if (x = groups.delete(nil))
        foo
      end
    RUBY

    expect(
      cli.run(
        ['--autocorrect', '--only',
         'Style/ParenthesesAroundCondition,Style/MethodCallWithArgsParentheses']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if (x = groups.delete nil)
        foo
      end
    RUBY
  end

  it 'corrects `Lint/NonAtomicFileOperation` with `Style/MethodCallWithArgsParentheses` omitting parentheses' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        Enabled: true
        EnforcedStyle: omit_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      [if !FileTest.exist?(path)
        FileUtils.mkdir(path)
      end]
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Lint/NonAtomicFileOperation,Style/MethodCallWithArgsParentheses']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      [
        FileUtils.mkdir_p(path)]
    RUBY
  end

  it 'corrects `Lint/LiteralInInterpolation` with `Style/RegexpLiteral` to slashes' do
    create_file('example.rb', <<~'RUBY')
      %r{foo#{'/'}bar}
    RUBY

    expect(cli.run(['-A', '--only', 'Lint/LiteralInInterpolation,Style/RegexpLiteral'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      %r{foo/bar}
    RUBY
  end

  it 'corrects `Lint/LiteralInInterpolation` with `Style/RegexpLiteral` to percent literal' do
    create_file('example.rb', <<~'RUBY')
      /\/foo#{"{"}bar/
    RUBY

    expect(cli.run(['-A', '--only', 'Lint/LiteralInInterpolation,Style/RegexpLiteral'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~'RUBY')
      /\/foo{bar/
    RUBY
  end

  it 'keeps an escaped quote when correcting `Style/RedundantPercentQ` with `Style/RedundantStringEscape`' do
    create_file('example.rb', <<~'RUBY')
      %Q(a\"b)
    RUBY

    expect(
      cli.run(['-A', '--only', 'Style/RedundantPercentQ,Style/RedundantStringEscape'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~'RUBY')
      "a\"b"
    RUBY
  end

  it 'corrects `Lint/LiteralInInterpolation` with `Style/PercentLiteralDelimiters`' do
    create_file('example.rb', <<~'RUBY')
      %r[foo#{"}"}bar]
    RUBY

    expect(
      cli.run(['-A', '--only', 'Lint/LiteralInInterpolation,Style/PercentLiteralDelimiters'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      %r[foo}bar]
    RUBY
  end

  it 'corrects `EnforcedShorthandSyntax: always` of `Style/HashSyntax` with `Style/RedundantParentheses` when using Ruby 3.1' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.1
      Style/HashSyntax:
        EnforcedShorthandSyntax: always
      Style/RedundantParentheses:
        Enabled: true
      Style/MethodCallWithArgsParentheses:
        Enabled: true
        EnforcedStyle: omit_parentheses
    YAML
    source = <<~RUBY
      it 'fails' do
        foo = create :foo, bar: bar, other: (create :other, bar: bar)
        quux = (doo bar: bar).baz
        pass
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect', '--only',
                    'Style/HashSyntax,' \
                    'Style/RedundantParentheses,' \
                    'Style/MethodCallWithArgsParentheses'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      it 'fails' do
        foo = create :foo, bar:, other: (create :other, bar:)
        quux = (doo bar:).baz
        pass
      end
    RUBY
  end

  it 'corrects `Style/BlockDelimiters` and `Style/RedundantParentheses` with a multiline braces block in parentheses as a command call argument' do
    create_file('example.rb', <<~RUBY)
      foo (bar.baz { |x|
        x
      }).qux
    RUBY

    expect(
      cli.run(['--autocorrect', '--only', 'Style/BlockDelimiters,Style/RedundantParentheses'])
    ).to eq(0)

    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo (bar.baz do |x|
        x
      end).qux
    RUBY
  end

  it 'corrects `Style/Lambda` and `Style/RedundantParentheses` with a multiline lambda literal in parentheses as a command call argument' do
    create_file('example.rb', <<~RUBY)
      foo :bar, (-> do
        baz
      end)
    RUBY

    expect(cli.run(['--autocorrect', '--only', 'Style/Lambda,Style/RedundantParentheses'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo :bar, (lambda do
        baz
      end)
    RUBY
  end

  it 'does not double the closing parenthesis when `Style/HashSyntax` and ' \
     '`Style/MethodCallWithArgsParentheses` both add parentheses' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.1
      Style/HashSyntax:
        EnforcedShorthandSyntax: always
      Style/MethodCallWithArgsParentheses:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      def foo
        set bar: bar
        baz
      end
    RUBY
    expect(cli.run(['--autocorrect', '--only',
                    'Style/HashSyntax,Style/MethodCallWithArgsParentheses'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo
        set(bar:)
        baz
      end
    RUBY
  end

  it 'does not double the closing parenthesis when `Style/HashSyntax` and `Style/SuperWithArgsParentheses` both add parentheses' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.1
      Style/HashSyntax:
        EnforcedShorthandSyntax: always
      Style/SuperWithArgsParentheses:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      def initialize(bar:)
        super bar: bar
        baz
      end
    RUBY

    expect(
      cli.run(
        ['--autocorrect', '--only', 'Style/HashSyntax,Style/SuperWithArgsParentheses']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def initialize(bar:)
        super(bar:)
        baz
      end
    RUBY
  end

  it 'does not double the braces when `Style/HashSyntax` and `Style/RedundantReturn` both wrap a braceless hash' do
    create_file('example.rb', <<~RUBY)
      def foo
        return :a => 1, :b => 2
      end
    RUBY

    expect(cli.run(['--autocorrect', '--only', 'Style/HashSyntax,Style/RedundantReturn'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo
        {a: 1, b: 2}
      end
    RUBY
  end

  it 'does not double the closing parenthesis when `Style/HashSyntax` includes an omitted hash value before a semicolon removed by `Style/Semicolon`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.1
      Style/HashSyntax:
        EnforcedShorthandSyntax: never
    YAML
    create_file('example.rb', <<~RUBY)
      foo bar, baz:;
      qux
    RUBY

    expect(cli.run(['--autocorrect', '--only', 'Style/HashSyntax,Style/Semicolon'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(bar, baz: baz)
      qux
    RUBY
  end

  it 'keeps the line continuation before `=` when removing empty parentheses from an endless method' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.0
    YAML
    create_file('example.rb', <<~'RUBY')
      def foo() \
        = do_something
    RUBY

    expect(
      cli.run(['-A', '--only', 'Style/DefWithParentheses,Style/RedundantLineContinuation'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~'RUBY')
      def foo \
        = do_something
    RUBY
  end

  it 'keeps the method body out of a parameter comment when moving the closing parenthesis' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      def foo(a, b # comment
      )
        a + b
      end
    RUBY

    cops = 'Layout/MultilineMethodDefinitionBraceLayout,Style/EndlessMethod'
    expect(cli.run(['-A', '--only', cops])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(a, b) # comment
        a + b
      end
    RUBY
  end

  it 'does not double the closing parenthesis when `Layout/MultilineMethodDefinitionBraceLayout` ' \
     'and `Style/MultilineMethodSignature` both move it' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MultilineMethodSignature:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      def foo(a, b
      )
        c
      end
    RUBY
    expect(cli.run(['--autocorrect', '--only',
                    'Layout/MultilineMethodDefinitionBraceLayout,' \
                    'Style/MultilineMethodSignature'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(a, b)
        c
      end
    RUBY
  end

  it 'keeps a heredoc terminator intact when collapsing a signature and making the method endless' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      def trim(s = <<~TEXT
        text
      TEXT
      )
        s.strip
      end
    RUBY
    expect(cli.run(['-A', '--only', 'Style/EndlessMethod,Style/MultilineMethodSignature'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def trim(s = <<~TEXT) = s.strip
        text
      TEXT
    RUBY
  end

  it 'corrects `Style/MultilineMethodSignature` with `EnforcedStyle: require_no_parentheses` of `Style/MethodDefParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MultilineMethodSignature:
        Enabled: true
      Style/MethodDefParentheses:
        EnforcedStyle: require_no_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      def foo(a, b
      )
        c
      end

      def bar(a,
              b)
        c
      end

      def baz(a, b # comment
        # another comment
      )
        c
      end

      def qux(a, b = <<~TEXT
        text
      TEXT
      )
        c
      end
    RUBY

    expect(
      cli.run(
        ['--autocorrect', '--only', 'Style/MultilineMethodSignature,Style/MethodDefParentheses']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo a, b
        c
      end

      def bar a, b
        c
      end

      def baz a, b # comment
        # another comment
        c
      end

      def qux a, b = <<~TEXT
        text
      TEXT
        c
      end
    RUBY
  end

  it 'corrects `EnforcedShorthandSyntax: always` of `Style/HashSyntax` with `Style/IfUnlessModifier` when using Ruby 3.1' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.1
      Style/HashSyntax:
        EnforcedShorthandSyntax: always
    YAML
    source = <<~RUBY
      if condition
        do_something foo: foo
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect', '--only', 'Style/HashSyntax,Style/IfUnlessModifier'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something(foo:) if condition
    RUBY
  end

  it 'corrects `EnforcedStyle: line_count_based` of `Style/BlockDelimiters` with `Style/CommentedKeyword` and `Layout/BlockEndNewline`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/BlockDelimiters:
        EnforcedStyle: line_count_based
    YAML
    source = <<~RUBY
      foo {
      bar } # This comment should be kept.
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Style/BlockDelimiters,Style/CommentedKeyword,Layout/BlockEndNewline'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # This comment should be kept.
      foo do
      bar
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: semantic` of `Style/BlockDelimiters` with `Layout/SpaceInsideBlockBraces`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/BlockDelimiters:
        EnforcedStyle: semantic
    YAML
    source = <<~RUBY
      File.open('a', 'w') { }
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/BlockDelimiters,Layout/SpaceInsideBlockBraces'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      File.open('a', 'w') do  end
    RUBY
  end

  it 'keeps parentheses when `Style/EndlessMethod` makes a method endless in the same pass' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        EnforcedStyle: require_single_line
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
      Layout/SpaceInsideArrayLiteralBrackets:
        EnforcedStyle: space
    YAML
    source = <<~RUBY
      def aa
        @bb ||= [cc].dd("ee")
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all', '--only',
                     'Style/EndlessMethod,Style/MethodCallWithArgsParentheses,' \
                     'Layout/SpaceInsideArrayLiteralBrackets'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def aa = @bb ||= [ cc ].dd("ee")
    RUBY
  end

  it 'corrects `Style/CombinableLoops` with `Layout/BlockEndNewline`' do
    source = <<~RUBY
      items.each { |item| foo(item) }
      items.each { |item|
        bar(item) }
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all', '--only',
                     'Style/CombinableLoops,Layout/BlockEndNewline'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      items.each { |item| foo(item)
      bar(item)
      }
    RUBY
  end

  it 'corrects `Layout/BlockEndNewline` with `Lint/AmbiguousBlockAssociation` when the block ends with a heredoc argument' do
    create_file('example.rb', <<~RUBY)
      foo bar {
        baz(<<~EOS) }
          text
        EOS
    RUBY

    expect(
      cli.run(['-A', '--only', 'Layout/BlockEndNewline,Lint/AmbiguousBlockAssociation'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(bar {
        baz(<<~EOS)
          text
        EOS
      })
    RUBY
  end

  it 'corrects `Layout/BlockEndNewline` with `Style/MethodCallWithArgsParentheses` when the block ends with a heredoc argument' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        IgnoreMacros: false
    YAML
    create_file('example.rb', <<~RUBY)
      foo bar, baz {
        qux(<<~EOS) }
          text
        EOS
    RUBY

    expect(
      cli.run(['-A', '--only', 'Layout/BlockEndNewline,Style/MethodCallWithArgsParentheses'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(bar, baz {
        qux(<<~EOS)
          text
        EOS
      })
    RUBY
  end

  it 'corrects `Layout/BlockEndNewline` with `Style/NestedParenthesizedCalls` when the block ends with a heredoc argument' do
    create_file('example.rb', <<~RUBY)
      do_something(foo bar {
        baz(<<~EOS) }
          text
        EOS
      )
    RUBY

    expect(
      cli.run(['-A', '--only', 'Layout/BlockEndNewline,Style/NestedParenthesizedCalls'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something(foo(bar {
        baz(<<~EOS)
          text
        EOS
      })
      )
    RUBY
  end

  it 'keeps the trailing argument comma on the array when moving a block comment' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: diff_comma
    YAML
    create_file('example.rb', <<~RUBY)
      foo(
        [bar {
        }] # comment
      )
    RUBY

    cops = 'Style/BlockDelimiters,Style/TrailingCommaInArguments'
    expect(cli.run(['-A', '--only', cops])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(
        [# comment
      bar do
        end],
      )
    RUBY
  end

  it 'corrects `Layout/BlockEndNewline` with the trailing comma cops when the block ends with a heredoc argument' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: consistent_comma
      Style/TrailingCommaInArrayLiteral:
        EnforcedStyleForMultiline: consistent_comma
      Style/TrailingCommaInHashLiteral:
        EnforcedStyleForMultiline: consistent_comma
    YAML
    create_file('example.rb', <<~RUBY)
      foo(
        bar {
          baz(<<~EOS) }
            text
          EOS
      )
      x = [
        bar {
          baz(<<~EOS) }
            text
          EOS
      ]
      y = {
        k: bar {
          baz(<<~EOS) }
            text
          EOS
      }
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all', '--only',
          'Layout/BlockEndNewline,Style/TrailingCommaInArguments,' \
          'Style/TrailingCommaInArrayLiteral,Style/TrailingCommaInHashLiteral'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(
        bar {
          baz(<<~EOS)
            text
          EOS
      },
      )
      x = [
        bar {
          baz(<<~EOS)
            text
          EOS
      },
      ]
      y = {
        k: bar {
          baz(<<~EOS)
            text
          EOS
      },
      }
    RUBY
  end

  it 'corrects `Lint/HeredocMethodCallPosition` with `Style/MethodCallWithArgsParentheses`' do
    create_file('example.rb', <<~RUBY)
      App.info '', <<~EOS
        text
      EOS
        .indent(2)
    RUBY

    expect(cli.run([
                     '--autocorrect-all', '--only',
                     'Lint/HeredocMethodCallPosition,Style/MethodCallWithArgsParentheses'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      App.info('', <<~EOS.indent(2))
        text
      EOS
    RUBY
  end

  it 'corrects `Layout/MultilineMethodCallBraceLayout` with `Lint/HeredocMethodCallPosition`' do
    create_file('.rubocop.yml', <<~YAML)
      Lint/HeredocMethodCallPosition:
        Enabled: true
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      do_something(<<~TEXT
        foo
      TEXT
      .strip,
      )
    RUBY

    expect(
      cli.run(
        [
          '-A', '--only',
          'Layout/MultilineMethodCallBraceLayout,Lint/HeredocMethodCallPosition'
        ]
      )
    ).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      do_something(<<~TEXT.strip,
        foo
      TEXT
      )
    RUBY
  end

  it 'corrects `Lint/NumberConversion` with `Style/MethodCallWithArgsParentheses`' do
    create_file('example.rb', <<~RUBY)
      obj.map &:to_i
    RUBY

    expect(cli.run([
                     '--autocorrect-all', '--only',
                     'Lint/NumberConversion,Style/MethodCallWithArgsParentheses'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      obj.map { |i| Integer(i, 10) }
    RUBY
  end

  it 'corrects `Lint/NumberConversion` with `Style/NestedParenthesizedCalls`' do
    create_file('example.rb', <<~RUBY)
      foo(obj.map &:to_i)
    RUBY

    expect(cli.run([
                     '--autocorrect-all', '--only',
                     'Lint/NumberConversion,Style/NestedParenthesizedCalls'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(obj.map { |i| Integer(i, 10) })
    RUBY
  end

  it 'corrects `Style/CombinableLoops` with `Layout/RedundantLineBreak`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/RedundantLineBreak:
        InspectBlocks: true
    YAML
    create_file('example.rb', <<~RUBY)
      items.each do |item|
        foo(item)
      end

      items.each do |item|
        bar(item)
        baz(item)
      end
    RUBY

    expect(cli.run(['-A', '--only', 'Style/CombinableLoops,Layout/RedundantLineBreak'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      items.each do |item| foo(item)

      bar(item)
        baz(item)
       end
    RUBY
  end

  it 'corrects `Style/CombinableLoops` with `EnforcedStyle: always` of `Style/ItBlockParameter`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/ItBlockParameter:
        EnforcedStyle: always
    YAML
    create_file('example.rb', <<~RUBY)
      items.each do |item|
        bars.each { |bar, baz| foo(item, bar, baz) }
      end
      items.each do |item|
        do_something(item)
      end
    RUBY

    expect(cli.run(['-A', '--only', 'Style/CombinableLoops,Style/ItBlockParameter'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      items.each do |item|
        bars.each { |bar, baz| foo(item, bar, baz) }
      do_something(item)
       end
    RUBY
  end

  it 'corrects `Style/CombinableLoops` with `Style/SymbolProc`' do
    create_file('example.rb', <<~RUBY)
      items.each { |item| item.foo }
      items.each do |item|
        bar(item)
      end
    RUBY

    expect(cli.run(['-A', '--only', 'Style/CombinableLoops,Style/SymbolProc'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      items.each { |item| item.foo
      bar(item)
      }
    RUBY
  end

  it 'corrects `Layout/MultilineBlockLayout` with `EnforcedStyle: literal` of `Style/Lambda`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/Lambda:
        EnforcedStyle: literal
    YAML
    create_file('example.rb', <<~RUBY)
      run lambda {
        |env| foo(env) }
    RUBY
    expect(cli.run(%w[--autocorrect-all --only Layout/MultilineBlockLayout,Style/Lambda])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      run ->(env) {
            foo(env) }
    RUBY
  end

  it 'corrects `Layout/MultilineBlockLayout` with `EnforcedStyle: always` of `Style/ItBlockParameter`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/ItBlockParameter:
        EnforcedStyle: always
    YAML
    create_file('example.rb', <<~RUBY)
      foo.each {
        |x| bar(x) }
    RUBY
    expect(cli.run(%w[--autocorrect-all --only
                      Layout/MultilineBlockLayout,Style/ItBlockParameter])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo.each {#{trailing_whitespace}
        bar(it) }
    RUBY
  end

  it 'corrects `Layout/MultilineBlockLayout` with `Style/HashEachMethods`' do
    create_file('example.rb', <<~RUBY)
      hash.each {
        |key, _value| do_something(key) }
    RUBY
    expect(cli.run(%w[--autocorrect-all --only
                      Layout/MultilineBlockLayout,Style/HashEachMethods])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      hash.each_key { |key|
        do_something(key) }
    RUBY
  end

  it 'does not leave a named parameter when `Style/Lambda` converts the lambda in the same pass' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/ItBlockParameter:
        EnforcedStyle: always
      Style/Lambda:
        EnforcedStyle: literal
    YAML
    create_file('example.rb', <<~RUBY)
      take = lambda do |text|
        github(text)
      end
    RUBY
    expect(cli.run(%w[--autocorrect-all --only Style/ItBlockParameter,Style/Lambda])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      take = -> do#{trailing_whitespace}
        github(it)
      end
    RUBY
  end

  it 'keeps a space before `do` when `Style/Lambda` and `Layout/ExtraSpacing` correct the same lambda' do
    create_file('.rubocop.yml', <<~YAML)
      Style/Lambda:
        EnforcedStyle: lambda
    YAML
    create_file('example.rb', <<~RUBY)
      foo(-> x  do
        bar(x)
      end)
    RUBY
    expect(cli.run(%w[--autocorrect-all --only Style/Lambda,Layout/ExtraSpacing])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(lambda do |x|
        bar(x)
      end)
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/SpaceBeforeSemicolon` and `Layout/SpaceInsideParens` with `EnforcedStyle: space`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/SpaceInsideParens:
        EnforcedStyle: space
    YAML
    create_file('example.rb', <<~RUBY)
      (;)
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Layout/SpaceBeforeSemicolon,Layout/SpaceInsideParens']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      ( ; )
    RUBY
  end

  it 'does not cause an infinite loop between `Style/Lambda`, `Layout/RedundantLineBreak`, and `Layout/SpaceInsideParens` with `EnforcedStyle: space`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 38
      Layout/RedundantLineBreak:
        InspectBlocks: true
      Layout/SpaceInsideParens:
        EnforcedStyle: space
    YAML
    create_file('example.rb', <<~RUBY)
      foo( :a,
      bar: lambda { |x, y| baz( x ) } )
    RUBY

    status = cli.run(
      [
        '--autocorrect-all', '--only',
        'Layout/LineLength,Layout/MultilineMethodArgumentLineBreaks,Style/Lambda,' \
        'Layout/RedundantLineBreak,Layout/SpaceInsideParens'
      ]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo( :a,
      bar: ->( x, y ) { baz( x ) } )
    RUBY
  end

  it 'does not cause an infinite loop between `Style/Lambda`, `Layout/RedundantLineBreak`, and `Layout/SpaceInLambdaLiteral` with `EnforcedStyle: require_space`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 40
      Layout/RedundantLineBreak:
        InspectBlocks: true
      Layout/SpaceInLambdaLiteral:
        EnforcedStyle: require_space
    YAML
    create_file('example.rb', <<~RUBY)
      foobar =
        lambda { |a, b| do_something(a, b) }
    RUBY

    status = cli.run(
      [
        '--autocorrect-all', '--only',
        'Layout/ExtraSpacing,Layout/LineLength,Layout/MultilineAssignmentLayout,' \
        'Layout/RedundantLineBreak,Layout/SpaceInLambdaLiteral,Style/Lambda'
      ]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foobar =
        -> (a, b) { do_something(a, b) }
    RUBY
  end

  it 'does not leave empty parentheses when `Style/StabbyLambdaParentheses` wraps the parameter in the same pass' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/ItBlockParameter:
        EnforcedStyle: always
    YAML
    create_file('example.rb', <<~RUBY)
      -> x { do_something(x) }
    RUBY

    expect(
      cli.run(%w[--autocorrect-all --only Style/ItBlockParameter,Style/StabbyLambdaParentheses])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      ->  { do_something(it) }
    RUBY
  end

  it 'keeps parentheses when `Style/BlockDelimiters` converts the block to braces in the same pass' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
      Style/BlockDelimiters:
        EnforcedStyle: semantic
    YAML
    source = <<~RUBY
      A = B.c(:d) do
        e
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/MethodCallWithArgsParentheses,Style/BlockDelimiters'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      A = B.c(:d) {
        e
      }
    RUBY
  end

  it 'adds parentheses and braces when `EnforcedStyle: require_parentheses` meets `Style/BlockDelimiters`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: require_parentheses
      Style/BlockDelimiters:
        EnforcedStyle: semantic
    YAML
    source = <<~RUBY
      A = B.c :d do
        e
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/MethodCallWithArgsParentheses,Style/BlockDelimiters'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      A = B.c(:d) {
        e
      }
    RUBY
  end

  it 'avoids assigning inside identical pattern matching branches while extracting their bodies' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/ConditionalAssignment:
        EnforcedStyle: assign_inside_condition
        SingleLineConditionsOnly: false
    YAML
    create_file('example.rb', <<~RUBY)
      result = case value
      in 1 then work
      else work
      end
    RUBY

    expect(
      cli.run(['-A', '--only', 'Style/ConditionalAssignment,Style/IdenticalConditionalBranches'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      case value
      in 1 then\s
      else\s
      end
      result = work
    RUBY
  end

  it 'keeps parentheses when `Style/ConditionalAssignment` moves the operator into the branches ' \
     'in the same pass' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
      Style/ConditionalAssignment:
        EnforcedStyle: assign_inside_condition
    YAML
    source = <<~RUBY
      a << if b
        c(:d)
      else
        c(:e)
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/MethodCallWithArgsParentheses,Style/ConditionalAssignment'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if b
        a << c(:d)
      else
        a << c(:e)
      end
    RUBY
  end

  it 'omits parentheses inside a branch that `Style/ConditionalAssignment` does not rewrite' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
      Style/ConditionalAssignment:
        EnforcedStyle: assign_inside_condition
    YAML
    source = <<~RUBY
      if b
        c(:d)
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/MethodCallWithArgsParentheses,Style/ConditionalAssignment'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if b
        c :d
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: omit_parentheses` of `Style/MethodCallWithArgsParentheses` with `Lint/UselessAssignment` for an `if` value' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      do_something(foo = if bar
        baz
      end)
    RUBY

    expect(
      cli.run(['-A', '--only', 'Lint/UselessAssignment,Style/MethodCallWithArgsParentheses'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something(if bar
        baz
      end)
    RUBY
  end

  it 'corrects `Lint/UselessAssignment` with `Style/RescueModifier` for a heredoc value with a modifier `rescue`' do
    create_file('example.rb', <<~RUBY)
      do_something foo = bar(<<~EOS) rescue baz
        text
      EOS
    RUBY

    expect(cli.run(['-A', '--only', 'Lint/UselessAssignment,Style/RescueModifier'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something begin
                     bar(<<~EOS)
        text
      EOS
                   rescue
                     baz
                   end
    RUBY
  end

  it 'corrects `Layout/LineLength` with `EnforcedStyle: omit_parentheses` of ' \
     '`Style/MethodCallWithArgsParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 40
      Style/MethodCallWithArgsParentheses:
        Enabled: true
        EnforcedStyle: omit_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      raise Error, 'xxxxx' unless obj.respond_to?(name, true)
    RUBY
    cli.run([
              '--autocorrect-all',
              '--only', 'Layout/LineLength,Style/MethodCallWithArgsParentheses'
            ])
    expect(File.read('example.rb')).to eq(<<~RUBY)
      raise Error,#{trailing_whitespace}
      'xxxxx' unless obj.respond_to? \\
      name, true
    RUBY
  end

  context 'when a modifier makes an otherwise fitting body too long' do
    let(:config) do
      <<~YAML
        AllCops:
          NewCops: enable
        Layout/LineLength:
          Max: 45
      YAML
    end

    let(:modifier_cops) { 'Layout/LineLength,Style/IfUnlessModifier' }
    let(:long_modifier) { "values.map { |value| value - 1 } if ready_to_process?\n" }
    let(:split_block) { "values.map { |value|\n value - 1 } if ready_to_process?\n" }

    before { create_file('.rubocop.yml', config) }

    it 'preserves a single-line block when expanding the conditional' do
      create_file('example.rb', <<~RUBY)
        # frozen_string_literal: true

        values.map { |value| value - 1 } if ready_to_process?
      RUBY

      expect(cli.run(['-a', 'example.rb'])).to eq(0)
      expect(File.read('example.rb')).to eq(<<~RUBY)
        # frozen_string_literal: true

        if ready_to_process?
          values.map { |value| value - 1 }
        end
      RUBY
    end

    it 'preserves a single-line `it` block when expanding the conditional' do
      create_file('.rubocop.yml', <<~YAML)
        AllCops:
          NewCops: enable
          TargetRubyVersion: 3.4
        Layout/LineLength:
          Max: 45
      YAML
      create_file('example.rb', <<~RUBY)
        # frozen_string_literal: true

        values.map { it - 1 } if ready_to_process_items?
      RUBY

      expect(cli.run(['-a', 'example.rb'])).to eq(0)
      expect(File.read('example.rb')).to eq(<<~RUBY)
        # frozen_string_literal: true

        if ready_to_process_items?
          values.map { it - 1 }
        end
      RUBY
    end

    it 'preserves a single-line numbered-parameter block when expanding the conditional' do
      create_file('.rubocop.yml', <<~YAML)
        AllCops:
          NewCops: enable
          TargetRubyVersion: 3.3
        Layout/LineLength:
          Max: 45
      YAML
      create_file('example.rb', <<~RUBY)
        # frozen_string_literal: true

        values.map { _1 - 1 } if ready_to_process_items?
      RUBY

      expect(cli.run(['-a', 'example.rb'])).to eq(0)
      expect(File.read('example.rb')).to eq(<<~RUBY)
        # frozen_string_literal: true

        if ready_to_process_items?
          values.map { _1 - 1 }
        end
      RUBY
    end

    it 'preserves an indexed assignment when expanding the conditional' do
      create_file('example.rb', <<~RUBY)
        # frozen_string_literal: true

        values[:name] = 'hello' unless already_filled? && previously_valid?
      RUBY

      expect(cli.run(['-a', 'example.rb'])).to eq(0)
      expect(File.read('example.rb')).to eq(<<~RUBY)
        # frozen_string_literal: true

        unless already_filled? && previously_valid?
          values[:name] = 'hello'
        end
      RUBY
    end

    it 'keeps the existing path when a trailing comment is present' do
      source = <<~RUBY
        # frozen_string_literal: true

        values.map { |value| value - 1 } if ready_to_process? # note
      RUBY
      expected = <<~RUBY
        # frozen_string_literal: true

        # note
        if ready_to_process?
          values.map do |value|
            value - 1
          end
        end
      RUBY

      create_file('example.rb', source)
      expect(cli.run(['-a', 'example.rb'])).to eq(0)
      expect(File.read('example.rb')).to eq(expected)

      create_file('example_unsafe.rb', source)
      expect(cli.run(['-A', 'example_unsafe.rb'])).to eq(0)
      expect(File.read('example_unsafe.rb')).to eq(expected)
    end

    it 'keeps wrapping long conditions on modifier guard clauses' do
      create_file('.rubocop.yml', <<~YAML)
        AllCops:
          NewCops: enable
        Layout/LineLength:
          Max: 80
      YAML
      create_file('example.rb', <<~RUBY)
        # frozen_string_literal: true

        def check
          return if range_between(a_long_arg, another_long_arg, third_long_arg).source == '()'

          do_work
        end
      RUBY

      expect(cli.run(['-a', 'example.rb'])).to eq(0)
      expect(File.read('example.rb')).to eq(<<~RUBY)
        # frozen_string_literal: true

        def check
          return if range_between(a_long_arg, another_long_arg,
                                  third_long_arg).source == '()'

          do_work
        end
      RUBY
    end

    it 'still breaks a body that exceeds the limit after expansion' do
      create_file('example.rb', <<~RUBY)
        # frozen_string_literal: true

        values.map { |value| transform_the_element(value) } if ready_to_process?
      RUBY

      expect(cli.run(['-a', 'example.rb'])).to eq(0)
      expect(File.read('example.rb')).to eq(<<~RUBY)
        # frozen_string_literal: true

        if ready_to_process?
          values.map do |value|
            transform_the_element(value)
          end
        end
      RUBY
    end

    it 'still breaks the block when running only the line length cop' do
      create_file('example.rb', long_modifier)

      expect(cli.run(['-a', '--only', 'Layout/LineLength', 'example.rb'])).to eq(0)
      expect(File.read('example.rb')).to eq(split_block)
    end

    it 'still breaks the block when the modifier cop is disabled' do
      create_file('.rubocop.yml', <<~YAML)
        AllCops:
          DisabledByDefault: true
        Layout/LineLength:
          Enabled: true
          Max: 45
      YAML
      create_file('example.rb', long_modifier)

      expect(cli.run(['-a', 'example.rb'])).to eq(0)
      expect(File.read('example.rb')).to eq(split_block)
    end

    it 'still breaks the block when the modifier cop autocorrect is disabled' do
      create_file('.rubocop.yml', <<~YAML)
        AllCops:
          NewCops: enable
        Layout/LineLength:
          Max: 45
        Style/IfUnlessModifier:
          AutoCorrect: false
      YAML
      create_file('example.rb', long_modifier)

      expect(cli.run(['-a', '--only', modifier_cops, 'example.rb'])).to eq(0)
      expect(File.read('example.rb')).to eq(split_block)
    end

    it 'respects inline directives for the modifier cop' do
      create_file('example.rb', <<~RUBY)
        # rubocop:disable Style/IfUnlessModifier
        values.map { |value| value - 1 } if ready_to_process?
        # rubocop:enable Style/IfUnlessModifier
      RUBY

      expect(cli.run(['-a', '--only', modifier_cops, 'example.rb'])).to eq(0)
      expect(File.read('example.rb')).to eq(<<~RUBY)
        # rubocop:disable Style/IfUnlessModifier
        values.map { |value|
         value - 1 } if ready_to_process?
        # rubocop:enable Style/IfUnlessModifier
      RUBY
    end

    it 'does not add a line-length todo comment with `--disable-uncorrectable`' do
      create_file('example.rb', long_modifier)

      status = cli.run(['-a', '--disable-uncorrectable', '--only', modifier_cops, 'example.rb'])
      expect(status).to eq(0)
      expect(File.read('example.rb')).to eq(split_block)
    end
  end

  it 'corrects `Layout/LineLength` with `Style/MultilineIfModifier` when a heredoc is opened on the modifier line' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 40
    YAML
    create_file('example.rb', <<~RUBY)
      items.each { |item| foo(item, <<~EOS) } if condition
        text
      EOS
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/LineLength,Style/MultilineIfModifier'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if condition
        items.each { |item|
         foo(item, <<~EOS) }
        text
      EOS
      end
    RUBY
  end

  it 'corrects `Layout/LineLength` with `EnforcedStyle: compact` of `Layout/SpaceInsideArrayLiteralBrackets` when the first element is an array literal' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 40
      Layout/SpaceInsideArrayLiteralBrackets:
        EnforcedStyle: compact
    YAML
    create_file('example.rb', <<~RUBY)
      do_something(foooooooooooooo) if bar == [[1, 2], [3, 4]]
    RUBY

    status = cli.run(['-A', '--only', 'Layout/LineLength,Layout/SpaceInsideArrayLiteralBrackets'])

    expect(status).to eq(1)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something(foooooooooooooo) if bar == [[ 1, 2 ], [ 3, 4 ]]
    RUBY
  end

  it 'corrects `EnforcedStyle: require_parentheses` of `Style/MethodCallWithArgsParentheses` with `Lint/TrailingCommaInAttributeDeclaration`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: require_parentheses
        IgnoreMacros: false
    YAML
    create_file('example.rb', <<~RUBY)
      class Foo
        attr_reader :bar,

        def baz; end
      end
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all', '--only',
          'Lint/TrailingCommaInAttributeDeclaration,Style/MethodCallWithArgsParentheses'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      class Foo
        attr_reader(:bar)

        def baz; end
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: require_parentheses` of `Style/MethodCallWithArgsParentheses` with `Style/NestedParenthesizedCalls`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: require_parentheses
    YAML
    source = <<~RUBY
      a(b 1)
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/MethodCallWithArgsParentheses,Style/NestedParenthesizedCalls'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      a(b(1))
    RUBY
  end

  it 'corrects `EnforcedStyle: require_parentheses` of `Style/MethodCallWithArgsParentheses` with `Style/IfUnlessModifier` moving a comment' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: require_parentheses
        IgnoreMacros: false
    YAML
    create_file('example.rb', <<~RUBY)
      foo bar,
          if condition # comment
            baz
          end
    RUBY

    expect(
      cli.run(['-A', '--only', 'Style/IfUnlessModifier,Style/MethodCallWithArgsParentheses'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(bar,
          (baz if condition)) # comment
    RUBY
  end

  it 'corrects `EnforcedStyle: require_parentheses` of `Style/MethodCallWithArgsParentheses` with `Style/RescueModifier`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: require_parentheses
    YAML
    source = <<~RUBY
      do_something arg rescue nil
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/MethodCallWithArgsParentheses,Style/RescueModifier'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      begin
        do_something(arg)
      rescue
        nil
      end
    RUBY
  end

  it 'corrects `Lint/AmbiguousOperator` with `Style/RescueModifier`' do
    create_file('example.rb', <<~RUBY)
      do_something *args rescue nil
    RUBY

    expect(cli.run(['-a', '--only', 'Lint/AmbiguousOperator,Style/RescueModifier'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      begin
        do_something(*args)
      rescue
        nil
      end
    RUBY
  end

  it 'corrects `Naming/BlockForwarding` with `Style/RescueModifier`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
    YAML
    create_file('example.rb', <<~RUBY)
      def foo(&block)
        do_something &block rescue nil
      end
    RUBY

    expect(cli.run(['-a', '--only', 'Naming/BlockForwarding,Style/RescueModifier'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(&)
        begin
          do_something(&)
        rescue
          nil
        end
      end
    RUBY
  end

  it 'corrects `Style/OperatorMethodCall` with `Style/RedundantParentheses`' do
    create_file('example.rb', <<~RUBY)
      (a.-(b)).abs
    RUBY

    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Style/OperatorMethodCall,Style/RedundantParentheses'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      (a - b).abs
    RUBY
  end

  it 'corrects `Style/IfUnlessModifierOfIfUnless` with `Style/NestedTernaryOperator`' do
    create_file('example.rb', <<~RUBY)
      a ? (b ? 1 : 2) : 3 if c
    RUBY

    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Style/IfUnlessModifierOfIfUnless,Style/NestedTernaryOperator'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if c
      if a
      b ? 1 : 2
      else
      3
      end
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: require_always` of `Style/EndlessMethod` with ' \
     '`Style/MethodDefParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        Enabled: true
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      def foo a, b
        a + b
      end
    RUBY
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/EndlessMethod,Style/MethodDefParentheses'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(a, b) = a + b
    RUBY
  end

  it 'corrects `EnforcedStyle: require_always` of `Style/EndlessMethod` with `Style/GuardClause`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        Enabled: true
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      def foo
        if condition?
          do_something
          do_something_else
        end
      end
    RUBY

    expect(
      cli.run(['--autocorrect-all', '--only', 'Style/EndlessMethod,Style/GuardClause'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo = if condition?
          do_something
          do_something_else
        end
    RUBY
  end

  it 'keeps branch bodies on separate lines when removing identical void expressions' do
    create_file('example.rb', <<~RUBY)
      if 0 == x
        1
        foo
      else
        1
        bar
      end
    RUBY

    cops = 'Lint/Void,Style/IdenticalConditionalBranches'
    expect(cli.run(['-A', '--only', cops])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if 0 == x
        foo
      else
        bar
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: require_always` of `Style/EndlessMethod` with `Style/IdenticalConditionalBranches`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        Enabled: true
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      def foo
        if condition?
          do_something
          do_x
        else
          do_something_else
          do_x
        end
      end
    RUBY

    expect(
      cli.run(['-A', '--only', 'Style/EndlessMethod,Style/IdenticalConditionalBranches'])
    ).to eq(1)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo = if condition?
          do_something
          do_x
        else
          do_something_else
          do_x
        end
    RUBY
  end

  it 'does not loop between `Style/EndlessMethod`, `Style/MethodDefParentheses`, ' \
     '`Layout/SpaceInsideParens` and `Layout/LineLength`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Layout/LineLength:
        Max: 27
      Layout/SpaceInsideParens:
        EnforcedStyle: compact
      Style/EndlessMethod:
        EnforcedStyle: require_single_line
      Style/MethodDefParentheses:
        EnforcedStyle: require_no_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      def foo a, b
        bar( a, b )
      end
    RUBY
    expect(cli.run([
                     '--autocorrect-all',
                     '--only',
                     'Layout/LineLength,Layout/SpaceInsideParens,' \
                     'Style/EndlessMethod,Style/MethodDefParentheses'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo a, b
        bar( a, b )
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: require_always` of `Style/EndlessMethod` with ' \
     '`Naming/BlockForwarding`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        Enabled: true
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      def foo &block
        bar(&block)
      end
    RUBY
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/EndlessMethod,Naming/BlockForwarding'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(&) = bar(&)
    RUBY
  end

  it 'corrects `EnforcedStyle: require_always` of `Style/EndlessMethod` with ' \
     '`Style/ArgumentsForwarding`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        Enabled: true
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      def foo *args
        bar(*args)
      end
    RUBY
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/EndlessMethod,Style/ArgumentsForwarding'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(*) = bar(*)
    RUBY
  end

  it 'corrects `EnforcedStyle: require_always` of `Style/EndlessMethod` with `Lint/LiteralAsCondition`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        Enabled: true
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      def foo
        if true
          a, b = 1, 2
        end
      end
    RUBY

    expect(
      cli.run(['--autocorrect-all', '--only', 'Style/EndlessMethod,Lint/LiteralAsCondition'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo
        a, b = 1, 2
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: require_always` of `Style/EndlessMethod` with `Lint/UselessTimes`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        Enabled: true
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      def foo
        1.times do
          do_something
          do_something_else
        end
      end
    RUBY

    expect(
      cli.run(['--autocorrect-all', '--only', 'Style/EndlessMethod,Lint/UselessTimes'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo
        do_something
        do_something_else
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: omit_parentheses` of `Style/MethodCallWithArgsParentheses` with `Layout/HeredocArgumentClosingParenthesis`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/HeredocArgumentClosingParenthesis:
        Enabled: true
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      do_something(
        <<~EOS
          foo
        EOS
      )
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all', '--only',
          'Layout/HeredocArgumentClosingParenthesis,Style/MethodCallWithArgsParentheses'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something \\
        <<~EOS
          foo
        EOS
    RUBY
  end

  it 'corrects `Style/RedundantInterpolation` with `Layout/HeredocArgumentClosingParenthesis`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/HeredocArgumentClosingParenthesis:
        Enabled: true
    YAML
    create_file('example.rb', <<~'RUBY')
      "#{do_something(
        foo, <<~EOS
          bar
        EOS
      )}"
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all', '--only',
          'Layout/HeredocArgumentClosingParenthesis,Style/RedundantInterpolation'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something(
        foo, <<~EOS)
          bar
        EOS
      .to_s
    RUBY
  end

  it 'corrects `Style/RaiseArgs` with `Layout/HeredocArgumentClosingParenthesis`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/HeredocArgumentClosingParenthesis:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      raise RuntimeError.new(
        <<~MSG
          message
        MSG
      )
    RUBY

    expect(
      cli.run(
        ['--autocorrect-all', '--only', 'Layout/HeredocArgumentClosingParenthesis,Style/RaiseArgs']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      raise RuntimeError, <<~MSG
          message
        MSG
    RUBY
  end

  it 'corrects `Layout/HeredocArgumentClosingParenthesis` with `Style/TrailingCommaInHashLiteral`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/HeredocArgumentClosingParenthesis:
        Enabled: true
      Style/TrailingCommaInHashLiteral:
        EnforcedStyleForMultiline: comma
    YAML
    create_file('example.rb', <<~RUBY)
      {
        key: do_something(
          foo(<<~TEXT)
            text
          TEXT
        )
      }
    RUBY

    cops = 'Layout/HeredocArgumentClosingParenthesis,Style/TrailingCommaInHashLiteral'

    expect(cli.run(['-A', '--only', cops])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      {
        key: do_something(
          foo(<<~TEXT)),
            text
          TEXT
      }
    RUBY
  end

  it 'corrects `Style/RedundantInterpolation` with `Lint/LiteralAsCondition` when the interpolation becomes a void value' do
    create_file('example.rb', <<~'RUBY')
      "#{return if true}"
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all', '--only',
          'Lint/LiteralAsCondition,Style/RedundantInterpolation'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~'RUBY')
      "#{return}"
    RUBY
  end

  it 'corrects `Style/RedundantInterpolation` with `Style/MethodCallWithArgsParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        Enabled: true
    YAML
    create_file('example.rb', <<~'RUBY')
      "#{do_something foo, bar}"
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all', '--only',
          'Style/MethodCallWithArgsParentheses,Style/RedundantInterpolation'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something(foo, bar).to_s
    RUBY
  end

  it 'keeps a multiline safe navigation argument valid when adding parentheses' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        DisabledByDefault: true
      Lint/ParenthesesAsGroupedExpression:
        Enabled: true
      Lint/SafeNavigationChain:
        Enabled: true
      Style/MethodCallWithArgsParentheses:
        Enabled: true
        IgnoreMacros: false
      Style/TrailingCommaInArguments:
        Enabled: true
        EnforcedStyleForMultiline: consistent_comma
      Layout/FirstMethodArgumentLineBreak:
        Enabled: true
      Layout/MultilineMethodCallBraceLayout:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      x = foo a&.bar + baz {
      }.qux
    RUBY

    expect(cli.run(['-A', 'example.rb'])).to eq(0)
    corrected = File.read('example.rb')
    expect(corrected).to eq(<<~RUBY)
      x = foo(
      a&.bar&. + baz {
      }.qux
      )
    RUBY
    expect(cli.run(['-A', 'example.rb'])).to eq(0)
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'corrects `EnforcedStyle: omit_parentheses` of `Style/MethodCallWithArgsParentheses` with `Style/TrailingCommaInArguments`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: consistent_comma
    YAML
    source = <<~RUBY
      do_something(
        foo: 1,
        bar: 2
      )
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/MethodCallWithArgsParentheses,Style/TrailingCommaInArguments'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something \\
        foo: 1,
        bar: 2

    RUBY
  end

  it 'corrects `Style/TrailingCommaInArguments` when `EnforcedStyle: omit_parentheses` of ' \
     '`Style/MethodCallWithArgsParentheses` keeps the parentheses' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: consistent_comma
    YAML
    source = <<~RUBY
      value = do_something(
        foo: 1,
        bar: 2
      ).result
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/MethodCallWithArgsParentheses,Style/TrailingCommaInArguments'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      value = do_something(
        foo: 1,
        bar: 2,
      ).result
    RUBY
  end

  it 'corrects `Lint/AmbiguousOperator` with `Style/AndOr`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/AndOr:
        EnforcedStyle: always
    YAML
    create_file('example.rb', <<~RUBY)
      ready and foo **options
    RUBY

    expect(cli.run(['-A', '--only', 'Lint/AmbiguousOperator,Style/AndOr'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      ready && foo(**options)
    RUBY
  end

  it 'corrects `Lint/AmbiguousBlockAssociation` with `Style/AndOr`' do
    create_file('example.rb', <<~RUBY)
      if foo bar, baz.map { |x| x } and qux
        do_something
      end
    RUBY

    expect(cli.run(['-A', '--only', 'Lint/AmbiguousBlockAssociation,Style/AndOr'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if foo(bar, baz.map { |x| x }) && qux
        do_something
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: require_parentheses` of `Style/MethodCallWithArgsParentheses` with ' \
     '`EnforcedStyle: conditionals` of `Style/AndOr`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: require_parentheses
      Style/AndOr:
        EnforcedStyle: conditionals
    YAML
    create_file('example.rb', <<~RUBY)
      if foo and bar :arg
      end
    RUBY
    expect(
      cli.run(['--autocorrect-all', '--only', 'Style/MethodCallWithArgsParentheses,Style/AndOr'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if foo && bar(:arg)
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: always` of `Style/AndOr` with ' \
     '`Style/ReturnNilInPredicateMethodDefinition`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/AndOr:
        EnforcedStyle: always
    YAML
    create_file('example.rb', <<~RUBY)
      def foo?
        bar or return
        baz
      end
    RUBY
    expect(
      cli.run(
        [
          '--autocorrect-all', '--only',
          'Style/AndOr,Style/ReturnNilInPredicateMethodDefinition'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo?
        bar || (return false)
        baz
      end
    RUBY
  end

  it 'keeps parentheses around `return nil` when correcting `Style/ReturnNil` with `Style/RedundantParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/ReturnNil:
        EnforcedStyle: return_nil
    YAML
    create_file('example.rb', <<~RUBY)
      def foo
        bar && (return)
      end
    RUBY

    expect(cli.run(%w[-A --only Style/ReturnNil,Style/RedundantParentheses])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo
        bar && (return nil)
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: always` of `Style/AndOr` with `EnforcedStyle: return_nil` of `Style/ReturnNil`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/AndOr:
        EnforcedStyle: always
      Style/ReturnNil:
        EnforcedStyle: return_nil
    YAML
    create_file('example.rb', <<~RUBY)
      def foo
        bar or return
        baz and return
        qux
      end
    RUBY

    expect(cli.run(['--autocorrect-all', '--only', 'Style/AndOr,Style/ReturnNil'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo
        bar || (return nil)
        baz && (return nil)
        qux
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: always` of `Style/AndOr` with `Style/OperatorMethodCall`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/AndOr:
        EnforcedStyle: always
    YAML
    create_file('example.rb', <<~RUBY)
      foo and bar.+ baz
    RUBY

    expect(cli.run(['-A', '--only', 'Style/AndOr,Style/OperatorMethodCall'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo && (bar + baz)
    RUBY
  end

  it 'avoids moving the closing parenthesis of an operator call while rewriting it as an argument' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/MultilineMethodCallBraceLayout:
        EnforcedStyle: same_line
    YAML
    create_file('example.rb', <<~RUBY)
      foo bar, foo.+(
        bar,
      )
    RUBY

    expect(
      cli.run(['-A', '--only', 'Layout/MultilineMethodCallBraceLayout,Style/OperatorMethodCall'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo bar, (foo + bar)
    RUBY
  end

  it 'corrects `Style/OperatorMethodCall` with `Style/TrailingCommaInArguments`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: comma
    YAML
    create_file('example.rb', <<~RUBY)
      foo.<<(
        bar
      )
    RUBY

    expect(
      cli.run(['-A', '--only', 'Style/OperatorMethodCall,Style/TrailingCommaInArguments'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo << (
        bar
      )
    RUBY
  end

  it 'corrects `Layout/FirstMethodArgumentLineBreak` with `EnforcedStyle: omit_parentheses` of `Style/MethodCallWithArgsParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/FirstMethodArgumentLineBreak:
        Enabled: true
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      do_something(:foo,
                   bar: baz)
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only',
       'Layout/FirstMethodArgumentLineBreak,Style/MethodCallWithArgsParentheses']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      do_something \\
      :foo,
                   bar: baz
    RUBY
  end

  it 'corrects `EnforcedStyle: omit_parentheses` of `Style/MethodCallWithArgsParentheses` with `Style/HashConversion`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML

    create_file('example.rb', <<~RUBY)
      foo(Hash[bar => baz], qux)
    RUBY

    expect(
      cli.run(
        ['--autocorrect-all', '--only', 'Style/HashConversion,Style/MethodCallWithArgsParentheses']
      )
    ).to eq(0)

    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo({bar => baz}, qux)
    RUBY
  end

  it 'corrects `EnforcedStyle: omit_parentheses` of `Style/MethodCallWithArgsParentheses` with `Lint/HashNewWithKeywordArgumentsAsDefault`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML

    create_file('example.rb', <<~RUBY)
      Hash.new(foo: bar)
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all', '--only',
          'Lint/HashNewWithKeywordArgumentsAsDefault,Style/MethodCallWithArgsParentheses'
        ]
      )
    ).to eq(0)

    expect(File.read('example.rb')).to eq(<<~RUBY)
      Hash.new({foo: bar})
    RUBY
  end

  it 'corrects `EnforcedStyle: omit_parentheses` of `Style/MethodCallWithArgsParentheses` with `Style/EmptyLiteral`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML

    create_file('example.rb', <<~RUBY)
      foo(Hash.new, bar)
    RUBY

    expect(
      cli.run(
        ['--autocorrect-all', '--only', 'Style/EmptyLiteral,Style/MethodCallWithArgsParentheses']
      )
    ).to eq(0)

    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo({}, bar)
    RUBY
  end

  it 'corrects `Layout/RedundantLineBreak` with `Style/StructInheritance` when joining a block' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/RedundantLineBreak:
        InspectBlocks: true
    YAML
    create_file('example.rb', <<~RUBY)
      class Person < Struct.new(:name) do
        include Comparable
      end
      end
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/RedundantLineBreak,Style/StructInheritance'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      Person = Struct.new(:name) do include Comparable end
    RUBY
  end

  it 'corrects `EnforcedStyle: omit_parentheses` of `Style/MethodCallWithArgsParentheses` with `Style/StructInheritance`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML

    create_file('example.rb', <<~RUBY, retain_line_terminators: true)
      class Foo < Struct.new(
        :bar
      )
        def baz
        end
      end
    RUBY

    expect(
      cli.run(
        ['--autocorrect-all', '--only',
         'Style/MethodCallWithArgsParentheses,Style/StructInheritance']
      )
    ).to eq(0)

    expect(File.read('example.rb')).to eq(<<~RUBY)
      Foo = Struct.new :bar do

        def baz
        end
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: omit_parentheses` of `Style/MethodCallWithArgsParentheses` with `Style/DataInheritance` in a method argument' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML

    create_file('example.rb', <<~RUBY)
      do_something(class Foo < Data.define(:bar)
        def baz
        end
      end)
    RUBY

    expect(
      cli.run(['-A', '--only', 'Style/MethodCallWithArgsParentheses,Style/DataInheritance'])
    ).to eq(0)

    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something(Foo = Data.define(:bar) do
        def baz
        end
      end)
    RUBY
  end

  it 'corrects `EnforcedStyle: no_space` of `Layout/SpaceInsideBlockBraces` with `Style/StructInheritance`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/SpaceInsideBlockBraces:
        EnforcedStyle: no_space
    YAML

    create_file('example.rb', <<~RUBY)
      class Foo < Struct.new(:bar) { include Comparable }
      end
    RUBY

    expect(
      cli.run(
        ['--autocorrect-all', '--only', 'Layout/SpaceInsideBlockBraces,Style/StructInheritance']
      )
    ).to eq(0)

    expect(File.read('example.rb')).to eq(<<~RUBY)
      Foo = Struct.new(:bar) do include Comparable
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: omit_parentheses` of `Style/MethodCallWithArgsParentheses` with `Style/AndOr`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML

    create_file('example.rb', <<~RUBY)
      if foo(a, b) and bar(c, d)
      end
      if foo(a) and bar
      end
      foo(a) or bar
    RUBY

    expect(
      cli.run(['--autocorrect-all', '--only', 'Style/MethodCallWithArgsParentheses,Style/AndOr'])
    ).to eq(0)

    expect(File.read('example.rb')).to eq(<<~RUBY)
      if foo(a, b) && bar(c, d)
      end
      if foo(a) && bar
      end
      foo a or bar
    RUBY
  end

  it 'corrects `EnforcedStyle: require_parentheses` of `Style/MethodCallWithArgsParentheses` with ' \
     '`Lint/AmbiguousBlockAssociation`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: require_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      expect { foo }.not_to change { bar }
    RUBY
    expect(
      cli.run(
        [
          '--autocorrect',
          '--only', 'Style/MethodCallWithArgsParentheses,Lint/AmbiguousBlockAssociation'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      expect { foo }.not_to(change { bar })
    RUBY
  end

  it 'corrects `EnforcedStyle: require_parentheses` of `Style/MethodCallWithArgsParentheses` with ' \
     '`Lint/AmbiguousOperator`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: require_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      def foo(&block)
        do_something &block
      end
    RUBY
    expect(
      cli.run(
        ['--autocorrect', '--only', 'Style/MethodCallWithArgsParentheses,Lint/AmbiguousOperator']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(&block)
        do_something(&block)
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: require_parentheses` of `Style/MethodCallWithArgsParentheses` with ' \
     '`Layout/SpaceBeforeFirstArg`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: require_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      obj.do_something"message"
    RUBY
    expect(
      cli.run(
        [
          '--autocorrect',
          '--only', 'Style/MethodCallWithArgsParentheses,Layout/SpaceBeforeFirstArg'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      obj.do_something("message")
    RUBY
  end

  it 'corrects `EnforcedStyle: require_parentheses` of `Style/MethodCallWithArgsParentheses` with ' \
     '`Style/SoleNestedConditional`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: require_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      if items.include? item
        if condition
          do_something
        end
      end
    RUBY
    expect(
      cli.run(
        [
          '--autocorrect',
          '--only', 'Style/MethodCallWithArgsParentheses,Style/SoleNestedConditional'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if items.include?(item) && condition
          do_something
        end
    RUBY
  end

  it 'corrects `EnforcedStyle: omit_parentheses` of `Style/MethodCallWithArgsParentheses` with ' \
     '`Style/SuperWithArgsParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      class Derived < Base
        def do_something(arg)
         super(arg)
        end
      end
    RUBY
    expect(
      cli.run(
        [
          '--autocorrect',
          '--only', 'Style/MethodCallWithArgsParentheses,Style/SuperWithArgsParentheses'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      class Derived < Base
        def do_something(arg)
         super(arg)
        end
      end
    RUBY
  end

  it 'corrects `Style/IfUnlessModifier` with `Style/SoleNestedConditional`' do
    source = <<~RUBY
      def foo
        # NOTE: comment
        if a? && b?
          puts "looooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooong message" unless c?
        end
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/IfUnlessModifier,Style/SoleNestedConditional'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo
        # NOTE: comment
        if a? && b? && !c?
            puts "looooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooooong message"
          end
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Style/IfUnlessModifier` and `Layout/SpaceInsideParens` with `EnforcedStyle: space` and hash value omission' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Layout/LineLength:
        Max: 54
      Layout/SpaceInsideParens:
        EnforcedStyle: space
    YAML
    create_file('example.rb', <<~RUBY)
      def foo
        if condition
          return bar( aaa, bbb: true, ccc:, ddd: )
        end
      end
    RUBY

    status = cli.run(
      [
        '--autocorrect-all', '--only',
        'Style/IfUnlessModifier,Layout/SpaceInsideParens,Layout/LineLength,' \
        'Style/MultilineIfModifier,Layout/RedundantLineBreak'
      ]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo
        if condition
          return bar( aaa, bbb: true, ccc:, ddd: )
        end
      end
    RUBY
  end

  it 'corrects `Layout/MultilineArrayBraceLayout` with `Layout/MultilineHashBraceLayout` with `EnforcedStyle: same_line`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/MultilineArrayBraceLayout:
        EnforcedStyle: same_line
      Layout/MultilineHashBraceLayout:
        EnforcedStyle: same_line
    YAML
    create_file('example.rb', <<~RUBY)
      foo [
        {
          'a' => 'b' # comment
        }
      ]
    RUBY

    expect(
      cli.run(['-A', '--only', 'Layout/MultilineArrayBraceLayout,Layout/MultilineHashBraceLayout'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo [
        {
          'a' => 'b'}] # comment
    RUBY
  end

  it 'corrects `Layout/MultilineArrayBraceLayout` with `Layout/MultilineMethodCallBraceLayout` with `EnforcedStyle: same_line`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/MultilineArrayBraceLayout:
        EnforcedStyle: same_line
      Layout/MultilineMethodCallBraceLayout:
        EnforcedStyle: same_line
    YAML
    create_file('example.rb', <<~RUBY)
      foo [
        bar(
          1 # comment
        )
      ]
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Layout/MultilineArrayBraceLayout,Layout/MultilineMethodCallBraceLayout']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo [
        bar(
          1)] # comment
    RUBY
  end

  it 'corrects `Layout/MultilineHashBraceLayout` with `Layout/MultilineMethodCallBraceLayout` with `EnforcedStyle: same_line`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/MultilineHashBraceLayout:
        EnforcedStyle: same_line
      Layout/MultilineMethodCallBraceLayout:
        EnforcedStyle: same_line
    YAML
    create_file('example.rb', <<~RUBY)
      foo = {
        bar: baz(
          1 # comment
        )
      }
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Layout/MultilineHashBraceLayout,Layout/MultilineMethodCallBraceLayout']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo = {
        bar: baz(
          1)} # comment
    RUBY
  end

  it 'does not move the closing parenthesis of a redundant array constructor' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/MultilineMethodCallBraceLayout:
        EnforcedStyle: same_line
    YAML
    create_file('example.rb', <<~RUBY)
      values = Array.new(
        [name]
      )
    RUBY

    cops = 'Style/RedundantArrayConstructor,Layout/MultilineMethodCallBraceLayout'
    expect(cli.run(['-A', '--only', cops])).to eq(0)
    expect(File.read('example.rb')).to eq("values = [name]\n")
  end

  it 'corrects `Style/RedundantArrayConstructor` with `Style/TrailingCommaInArguments`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: comma
    YAML
    create_file('example.rb', <<~RUBY)
      values = Array.new(
        [name]
      )
      register(values)
    RUBY

    cops = 'Style/RedundantArrayConstructor,Style/TrailingCommaInArguments'
    expect(cli.run(['-A', '--only', cops])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      values = [name]
      register(values)
    RUBY
  end

  it 'corrects `Style/RedundantInterpolationUnfreeze` with `Layout/MultilineMethodCallBraceLayout` with `EnforcedStyle: same_line`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Layout/MultilineMethodCallBraceLayout:
        EnforcedStyle: same_line
    YAML
    create_file('example.rb', <<~'RUBY')
      x = String.new(
        "#{foo} bar"
      )
    RUBY

    expect(
      cli.run(
        [
          '-A', '--only',
          'Layout/MultilineMethodCallBraceLayout,Style/RedundantInterpolationUnfreeze'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~'RUBY')
      x = "#{foo} bar"
    RUBY
  end

  it 'corrects `Style/RedundantInterpolationUnfreeze` with `Style/TrailingCommaInArguments` with `EnforcedStyleForMultiline: comma`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: comma
    YAML
    create_file('example.rb', <<~'RUBY')
      x = String.new(
        "#{foo} bar"
      )
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Style/RedundantInterpolationUnfreeze,Style/TrailingCommaInArguments']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~'RUBY')
      x = "#{foo} bar"
    RUBY
  end

  it 'corrects `Layout/MultilineArrayBraceLayout` with `EnforcedStyle: same_line` and `Style/ConcatArrayLiterals`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/MultilineArrayBraceLayout:
        EnforcedStyle: same_line
    YAML
    create_file('example.rb', <<~RUBY)
      obj.concat([
        'foo',
        'bar'
      ])
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Layout/MultilineArrayBraceLayout,Style/ConcatArrayLiterals']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      obj.push(
        'foo',
        'bar')
    RUBY
  end

  it 'corrects `Layout/MultilineArrayBraceLayout` with a comment before the closing bracket and `Style/MethodCallWithArgsParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        Enabled: true
        IgnoreMacros: false
    YAML
    create_file('example.rb', <<~RUBY)
      foo bar, x = [1,
                    2, # comment
                   ]
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Layout/MultilineArrayBraceLayout,Style/MethodCallWithArgsParentheses']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(bar, x = [1,
                    2,]) # comment
    RUBY
  end

  it 'corrects `Layout/MultilineHashBraceLayout` with a comment before the closing brace and `Style/MethodCallWithArgsParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        Enabled: true
        IgnoreMacros: false
    YAML
    create_file('example.rb', <<~RUBY)
      foo bar, x = { a: 1,
                     b: 2, # comment
                   }
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Layout/MultilineHashBraceLayout,Style/MethodCallWithArgsParentheses']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(bar, x = { a: 1,
                     b: 2,}) # comment
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/MultilineArrayBraceLayout` and ' \
     '`Layout/SpaceInsideArrayLiteralBrackets` with `EnforcedStyle: compact`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/SpaceInsideArrayLiteralBrackets:
        EnforcedStyle: compact
    YAML
    create_file('example.rb', <<~RUBY)
      x = [
        { a: 1 },
        [3, 4]
      ]
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Layout/MultilineArrayBraceLayout,Layout/SpaceInsideArrayLiteralBrackets']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      x = [
        { a: 1 },
        [ 3, 4 ]
      ]
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/MultilineArrayBraceLayout` with `EnforcedStyle: new_line` and `Layout/SpaceInsideArrayLiteralBrackets` with `EnforcedStyle: compact`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/MultilineArrayBraceLayout:
        EnforcedStyle: new_line
      Layout/SpaceInsideArrayLiteralBrackets:
        EnforcedStyle: compact
    YAML
    create_file('example.rb', <<~RUBY)
      x = [
        [foo],
        [bar]
      ]
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Layout/MultilineArrayBraceLayout,Layout/SpaceInsideArrayLiteralBrackets']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      x = [[ foo ],
        [ bar ]
      ]
    RUBY
  end

  it 'corrects `Style/IfUnlessModifierOfIfUnless` with `Style/SoleNestedConditional` ' \
     'without duplicating the outer condition' do
    create_file('example.rb', <<~RUBY)
      do_something if a unless b.shift
    RUBY
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/IfUnlessModifierOfIfUnless,Style/SoleNestedConditional'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if !b.shift && a
      do_something
      end
    RUBY
  end

  it 'corrects `Style/IfUnlessModifierOfIfUnless` with `Style/MethodCallWithArgsParentheses` ' \
     'when the inner condition is a command call' do
    create_file('example.rb', <<~RUBY)
      do_something if foo 1 if bar
    RUBY
    expect(cli.run([
                     '--autocorrect-all', '--only',
                     'Style/IfUnlessModifierOfIfUnless,Style/MethodCallWithArgsParentheses'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if bar
      do_something if foo(1)
      end
    RUBY
  end

  it 'corrects `Layout/MultilineHashBraceLayout` with `EnforcedStyle: no_braces` of `Style/HashAsLastArrayItem`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/HashAsLastArrayItem:
        EnforcedStyle: no_braces
    YAML
    create_file('example.rb', <<~RUBY)
      foo = [
        { bar: 1,
        }
      ]
    RUBY
    expect(
      cli.run(['-A', '--only', 'Layout/MultilineHashBraceLayout,Style/HashAsLastArrayItem'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo = [
         bar: 1,
      ]
    RUBY
  end

  it 'corrects `EnforcedStyle: no_braces` of `Style/HashAsLastArrayItem` with ' \
     '`EnforcedStyleForMultiline: diff_comma` of `Style/TrailingCommaInArrayLiteral`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/HashAsLastArrayItem:
        EnforcedStyle: no_braces
      Style/TrailingCommaInArrayLiteral:
        EnforcedStyleForMultiline: diff_comma
    YAML
    create_file('example.rb', <<~RUBY)
      foo = [
        {
          bar: 1
        }
      ]
    RUBY
    expect(
      cli.run(['-A', '--only', 'Style/HashAsLastArrayItem,Style/TrailingCommaInArrayLiteral'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo = [
       #{trailing_whitespace}
          bar: 1,
       #{trailing_whitespace}
      ]
    RUBY
  end

  it 'corrects `Style/AccessModifierDeclarations` with `EnforcedStyle: inline` and `Style/EndlessMethod`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/AccessModifierDeclarations:
        EnforcedStyle: inline
      Style/EndlessMethod:
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      module M
        module_function

        def debug(message)
          log :debug, message
        end
      end
    RUBY
    expect(
      cli.run(['-A', '--only', 'Style/AccessModifierDeclarations,Style/EndlessMethod'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      module M
        module_function def debug(message)
          log :debug, message
        end
      end
    RUBY
  end

  it 'keeps a safe navigation operator call valid in a method passed as an argument' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      foo(def do_something
        a&.baz - 1
      end)
    RUBY
    expect(cli.run(['-A', '--only', 'Style/EndlessMethod,Lint/SafeNavigationChain'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(def do_something
        a&.baz&. - 1
      end)
    RUBY
  end

  it 'corrects `Style/EndlessMethod` with `EnforcedStyle: require_always` and `Style/RaiseArgs`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      private def foo
        raise(Error.new(self))
      end
    RUBY
    expect(cli.run(['-A', '--only', 'Style/EndlessMethod,Style/RaiseArgs'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      private def foo = raise(Error, self)
    RUBY
  end

  it 'corrects `Style/EndlessMethod` with `EnforcedStyle: require_always`, `Style/IfUnlessModifier` and `Style/WhileUntilModifier`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/EndlessMethod:
        EnforcedStyle: require_always
    YAML
    create_file('example.rb', <<~RUBY)
      def foo
        until yield
          do_something
        end
      end

      def bar
        if condition
          do_something
        end
      end
    RUBY

    expect(
      cli.run(
        [
          '-A', '--only', 'Style/EndlessMethod,Style/IfUnlessModifier,Style/WhileUntilModifier'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo = (do_something until yield)

      def bar = (do_something if condition)
    RUBY
  end

  it 'corrects `Style/RaiseArgs` with `EnforcedStyle: compact`, `Style/MethodCallWithArgsParentheses` and `Style/RedundantParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/RaiseArgs:
        EnforcedStyle: compact
    YAML
    create_file('example.rb', <<~RUBY)
      foo || (raise Error, 'message')
    RUBY

    expect(
      cli.run(
        [
          '-A',
          '--only', 'Style/MethodCallWithArgsParentheses,Style/RaiseArgs,Style/RedundantParentheses'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo || raise(Error.new('message'))
    RUBY
  end

  it 'corrects `Layout/MultilineHashBraceLayout` with `EnforcedStyle: same_line` and `Style/RedundantDoubleSplatHashBraces`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/MultilineHashBraceLayout:
        EnforcedStyle: same_line
    YAML
    create_file('example.rb', <<~RUBY)
      do_something :foo, **{
        bar: 1
      }
      baz
    RUBY
    expect(
      cli.run(['-A', '--only',
               'Layout/MultilineHashBraceLayout,Style/RedundantDoubleSplatHashBraces'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something :foo, bar: 1
      baz
    RUBY
  end

  it 'corrects `Style/IfUnlessModifier` with `Style/Next`' do
    source = <<~RUBY
      [1, 2, 3].each do |i|
        if i > 1
          puts i
        end
      end
    RUBY
    create_file('example.rb', source)
    create_file('.rubocop.yml', <<~YAML)
      Style/Next:
        MinBodyLength: 1
    YAML
    expect(cli.run(['--autocorrect-all', '--only', 'Style/IfUnlessModifier,Style/Next'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      [1, 2, 3].each do |i|
        puts i if i > 1
      end
    RUBY
  end

  it 'corrects `Style/RedundantDoubleSplatHashBraces` with `EnforcedStyleForMultiline: diff_comma` of `Style/TrailingCommaInHashLiteral`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInHashLiteral:
        EnforcedStyleForMultiline: diff_comma
    YAML
    create_file('example.rb', <<~RUBY)
      do_something :foo, **{
        bar: 1
      }
      baz
    RUBY

    expect(
      cli.run(
        [
          '-A', '--only', 'Style/RedundantDoubleSplatHashBraces,Style/TrailingCommaInHashLiteral'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something :foo, bar: 1
      baz
    RUBY
  end

  it 'corrects `Layout/FirstArrayElementLineBreak` with `EnforcedStyle: compact` of `Layout/SpaceInsideArrayLiteralBrackets`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/SpaceInsideArrayLiteralBrackets:
        EnforcedStyle: compact
    YAML
    create_file('example.rb', <<~RUBY)
      x = [
        [1, 2],
        [3, 4]
      ]
    RUBY

    expect(
      cli.run(
        [
          '-A', '--only',
          'Layout/FirstArrayElementLineBreak,Layout/SpaceInsideArrayLiteralBrackets'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      x = [[ 1, 2 ],
        [ 3, 4 ]]
    RUBY
  end

  it 'corrects `Style/SoleNestedConditional` with `Style/InverseMethods` and `Style/IfUnlessModifier`' do
    source = <<~RUBY
      unless foo.to_s == 'foo'
        if condition
          return foo
        end
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run(
             [
               '--autocorrect-all',
               '--only', 'Style/SoleNestedConditional,Style/InverseMethods,Style/IfUnlessModifier'
             ]
           )).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      return foo if foo.to_s != 'foo' && condition
    RUBY
  end

  it 'corrects `Lint/UnusedMethodArgument` with `Style/ExplicitBlockArgument`' do
    source = <<~RUBY
      def foo(&block)
        bar { yield }
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Lint/UnusedMethodArgument,Style/ExplicitBlockArgument'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(&block)
        bar(&block)
      end
    RUBY
  end

  it 'corrects `Style/ExplicitBlockArgument` with `EnforcedStyle: braces` of `Style/LambdaCall`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/LambdaCall:
        EnforcedStyle: braces
    YAML
    create_file('example.rb', <<~RUBY)
      def foo(&block)
        bar.call { |x| yield x }
      end
    RUBY

    expect(
      cli.run(
        ['--autocorrect-all', '--only', 'Style/ExplicitBlockArgument,Style/LambdaCall']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(&block)
        bar.(&block)
      end
    RUBY
  end

  it 'corrects `Style/ExplicitBlockArgument` with `Style/MethodCallWithArgsParentheses`' do
    create_file('example.rb', <<~RUBY)
      def foo
        bar Baz.new 1 do
          yield
        end
      end
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all',
          '--only', 'Style/ExplicitBlockArgument,Style/MethodCallWithArgsParentheses'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(&block)
        bar(Baz.new(1), &block)
      end
    RUBY
  end

  it 'corrects `Style/NestedParenthesizedCalls` with `Style/NestedTernaryOperator` in a command argument' do
    create_file('example.rb', <<~RUBY)
      foo(puts a ? (b ? 1 : 2) : 3)
    RUBY

    expect(
      cli.run(['-A', '--only', 'Style/NestedParenthesizedCalls,Style/NestedTernaryOperator'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(puts(if a
      b ? 1 : 2
      else
      3
      end))
    RUBY
  end

  it 'corrects `Style/ExplicitBlockArgument` with `Style/NestedParenthesizedCalls`' do
    create_file('example.rb', <<~RUBY)
      def foo
        bar(Baz.new 1) { yield }
      end
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all',
          '--only', 'Style/ExplicitBlockArgument,Style/NestedParenthesizedCalls'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(&block)
        bar(Baz.new(1), &block)
      end
    RUBY
  end

  it 'corrects `Style/ExplicitBlockArgument` with `EnforcedStyleForMultiline: consistent_comma` of `Style/TrailingCommaInArguments`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: consistent_comma
    YAML
    create_file('example.rb', <<~RUBY)
      def foo(a, b, &block)
        bar(a,
            b) { |x| yield x }
      end
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Style/ExplicitBlockArgument,Style/TrailingCommaInArguments']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(a, b, &block)
        bar(a,
            b, &block)
      end
    RUBY
  end

  it 'corrects `Style/ExplicitBlockArgument` with `EnforcedStyleForMultiline: no_comma` of `Style/TrailingCommaInArguments`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: no_comma
    YAML
    create_file('example.rb', <<~RUBY)
      def foo(a, b, &block)
        bar(a,
            b,) { |x| yield x }
      end
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Style/ExplicitBlockArgument,Style/TrailingCommaInArguments']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(a, b, &block)
        bar(a,
            b, &block)
      end
    RUBY
  end

  it 'corrects `Style/RedundantBegin` with `EnforcedStyleForMultiline: comma` of trailing comma cops' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: comma
      Style/TrailingCommaInArrayLiteral:
        EnforcedStyleForMultiline: comma
      Style/TrailingCommaInHashLiteral:
        EnforcedStyleForMultiline: comma
    YAML
    create_file('example.rb', <<~RUBY)
      do_something(
        var ||= begin
          foo
        end
      )
      [
        begin
          foo
        end
      ]
      {
        key: begin
          foo
        end
      }
    RUBY

    expect(
      cli.run(
        [
          '-A', '--only',
          'Style/RedundantBegin,Style/TrailingCommaInArguments,' \
          'Style/TrailingCommaInArrayLiteral,Style/TrailingCommaInHashLiteral'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something(
        var ||= foo,
      #{trailing_whitespace * 2}
      )
      [
      #{trailing_whitespace * 2}
          foo,
      #{trailing_whitespace * 2}
      ]
      {
        key:#{trailing_whitespace}
          foo,
      #{trailing_whitespace * 2}
      }
    RUBY
  end

  it 'corrects `Lint/AmbiguousOperatorPrecedence` with `EnforcedStyleForMultiline: comma` of trailing comma cops' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: comma
      Style/TrailingCommaInArrayLiteral:
        EnforcedStyleForMultiline: comma
      Style/TrailingCommaInHashLiteral:
        EnforcedStyleForMultiline: comma
    YAML
    create_file('example.rb', <<~RUBY)
      do_something(
        a + b * (c +
          d)
      )
      [
        a + b * (c +
          d)
      ]
      {
        key: a + b * (c +
          d)
      }
    RUBY

    expect(
      cli.run(
        [
          '-A', '--only',
          'Lint/AmbiguousOperatorPrecedence,Style/TrailingCommaInArguments,' \
          'Style/TrailingCommaInArrayLiteral,Style/TrailingCommaInHashLiteral'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something(
        a + (b * (c +
          d)),
      )
      [
        a + (b * (c +
          d)),
      ]
      {
        key: a + (b * (c +
          d)),
      }
    RUBY
  end

  %w[Layout/MultilineMethodCallBraceLayout Layout/RedundantLineBreak].each do |cop|
    it "unwraps the multiline push with `Style/MapIntoArray` and `#{cop}`" do
      create_file('.rubocop.yml', <<~YAML)
        Layout/MultilineMethodCallBraceLayout:
          EnforcedStyle: same_line
      YAML
      create_file('example.rb', <<~RUBY)
        dest = []
        src.each do |e|
          dest.push(
            e
          )
        end
      RUBY

      expect(cli.run(['-A', '--only', "Style/MapIntoArray,#{cop}"])).to eq(0)
      expect(File.read('example.rb')).to eq(<<~RUBY)
        dest = src.map do |e|
          e
        end
      RUBY
    end
  end

  it 'corrects `Style/MapIntoArray` with `EnforcedStyleForMultiline: comma` of `Style/TrailingCommaInArguments`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: comma
    YAML
    create_file('example.rb', <<~RUBY)
      dest = []
      src.each do |e|
        dest.push(
          e
        )
      end
    RUBY

    expect(
      cli.run(['-A', '--only', 'Style/MapIntoArray,Style/TrailingCommaInArguments'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      dest = src.map do |e|
        e
      end
    RUBY
  end

  it 'corrects `Style/SymbolProc` with `EnforcedStyle: braces` of `Style/LambdaCall`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/LambdaCall:
        EnforcedStyle: braces
    YAML
    create_file('example.rb', <<~RUBY)
      block.call { |item| item.do_something }
    RUBY

    expect(cli.run(['-A', '--only', 'Style/SymbolProc,Style/LambdaCall'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      block.(&:do_something)
    RUBY
  end

  it 'corrects `Style/SymbolProc` with `EnforcedStyleForMultiline: consistent_comma` of `Style/TrailingCommaInArguments`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: consistent_comma
    YAML
    create_file('example.rb', <<~RUBY)
      foo(bar,
          baz) { |x| x.do_something }
    RUBY

    expect(cli.run(['-A', '--only', 'Style/SymbolProc,Style/TrailingCommaInArguments'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(bar,
          baz, &:do_something)
    RUBY
  end

  it 'corrects `Style/SymbolProc` with `EnforcedStyleForMultiline: no_comma` of `Style/TrailingCommaInArguments`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: no_comma
    YAML
    create_file('example.rb', <<~RUBY)
      foo(bar,
          baz,) { |x| x.do_something }
    RUBY

    expect(cli.run(['-A', '--only', 'Style/SymbolProc,Style/TrailingCommaInArguments'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(bar,
          baz, &:do_something)
    RUBY
  end

  it 'corrects `Style/RaiseArgs` with a heredoc and `EnforcedStyleForMultiline: comma` of `Style/TrailingCommaInArguments`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: comma
    YAML
    create_file('example.rb', <<~RUBY)
      raise Foo.new(
        <<~MSG
          message
        MSG
      )
    RUBY

    expect(cli.run(['-A', '--only', 'Style/RaiseArgs,Style/TrailingCommaInArguments'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      raise Foo, <<~MSG
          message
        MSG

    RUBY
  end

  it 'corrects `Style/RaiseArgs` with a heredoc followed by a comma and `Style/TrailingCommaInArguments`' do
    create_file('example.rb', <<~RUBY)
      raise Foo.new(
        <<~MSG,
          message
        MSG
      )
    RUBY

    expect(cli.run(['-A', '--only', 'Style/RaiseArgs,Style/TrailingCommaInArguments'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      raise Foo, <<~MSG
          message
        MSG

    RUBY
  end

  it 'corrects `Naming/BlockForwarding` with `Lint/AmbiguousOperator`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.1
    YAML
    source = <<~RUBY
      def foo(options, &block)
        bar **options, &block
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Naming/BlockForwarding,Lint/AmbiguousOperator'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(options, &)
        bar(**options, &)
      end
    RUBY
  end

  it 'corrects `Naming/BlockForwarding` with `Style/ArgumentsForwarding`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.2
    YAML
    source = <<~RUBY
      def some_method(form, **options, &block)
        render 'template', form: form, **options, &block
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Naming/BlockForwarding,Style/ArgumentsForwarding'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def some_method(form, **, &)
        render('template', form: form, **, &)
      end
    RUBY
  end

  it 'corrects `Style/ArgumentsForwarding` with `Style/ExplicitBlockArgument`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
    YAML
    create_file('example.rb', <<~RUBY)
      def foo(*args, **kwargs, &block)
        if x
          bar(*args, **kwargs) { yield }
        else
          bar(*args, **kwargs)
        end
      end
    RUBY
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Style/ArgumentsForwarding,Style/ExplicitBlockArgument'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(*, **, &)
        if x
          bar(*, **, &)
        else
          bar(*, **)
        end
      end
    RUBY
  end

  it 'corrects `Style/ArgumentsForwarding` with `Lint/AmbiguousOperator`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
    YAML
    create_file('example.rb', <<~RUBY)
      def foo(*args, &block)
        bar *args, &block
      end
    RUBY
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Style/ArgumentsForwarding,Lint/AmbiguousOperator'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(*, &)
        bar(*, &)
      end
    RUBY
  end

  it 'corrects `Naming/BlockForwarding` with `Style/ExplicitBlockArgument`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.2
    YAML
    source = <<~RUBY
      def foo(&block)
        bar do |baz|
          yield(baz)
        end
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Naming/BlockForwarding,Style/ExplicitBlockArgument'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(&)
        bar(&)
      end
    RUBY
  end

  it 'corrects `Layout/FirstMethodParameterLineBreak` with `EnforcedStyle: require_no_parentheses` of `Style/MethodDefParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/FirstMethodParameterLineBreak:
        Enabled: true
      Style/MethodDefParentheses:
        EnforcedStyle: require_no_parentheses
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def foo(bar:, baz: nil,
              qux: nil)
      end
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only',
       'Layout/FirstMethodParameterLineBreak,Style/MethodDefParentheses']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      def foo(
      bar:, baz: nil,
              qux: nil)
      end
    RUBY
  end

  it 'corrects `Layout/LineLength` with `EnforcedStyle: require_no_parentheses` of `Style/MethodDefParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 30
      Style/MethodDefParentheses:
        EnforcedStyle: require_no_parentheses
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def do_something_long_name(foo, bar)
      end
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Layout/LineLength,Style/MethodDefParentheses']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      def do_something_long_name(
      foo, bar)
      end
    RUBY
  end

  it 'corrects `Layout/MultilineMethodDefinitionBraceLayout` with `EnforcedStyle: require_no_parentheses` of `Style/MethodDefParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodDefParentheses:
        EnforcedStyle: require_no_parentheses
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def foo(bar, baz
      )
        do_something
      end
    RUBY

    status = cli.run(
      ['-A', '--only', 'Layout/MultilineMethodDefinitionBraceLayout,Style/MethodDefParentheses']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      def foo bar, baz
        do_something
      end
    RUBY
  end

  it 'corrects `Naming/BlockForwarding` with `Style/MethodDefParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.2
    YAML
    source = <<~RUBY
      def foo &block
        bar(&block)
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Naming/BlockForwarding,Style/MethodDefParentheses'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(&)
        bar(&)
      end
    RUBY
  end

  it 'corrects `Style/EmptyMethod` with `AllowIfMethodIsEmpty: false` of `Style/SingleLineMethods`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/SingleLineMethods:
        AllowIfMethodIsEmpty: false
    YAML
    source = <<~RUBY
      def foo; end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Style/EmptyMethod,Style/SingleLineMethods,Style/Semicolon,' \
                               'Layout/TrailingWhitespace'
                   ])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: compact` of `Style/ClassAndModuleChildren` with `Style/StructInheritance`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/ClassAndModuleChildren:
        EnforcedStyle: compact
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      module Foo
        class Bar < Struct.new(:baz)
          def qux
          end
        end
      end
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Style/ClassAndModuleChildren,Style/StructInheritance']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      Foo::Bar = Struct.new(:baz) do
        def qux
        end
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: compact` of `Style/ClassAndModuleChildren` with `Style/DataInheritance`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.2
      Style/ClassAndModuleChildren:
        EnforcedStyle: compact
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      module Foo
        class Bar < Data.define(:baz)
          def qux
          end
        end
      end
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Style/ClassAndModuleChildren,Style/DataInheritance']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      Foo::Bar = Data.define(:baz) do
        def qux
        end
      end
    RUBY
  end

  it 'corrects `Style/GuardClause` with `Style/MissingElse`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/EmptyElse:
        EnforcedStyle: empty
      Style/MissingElse:
        Enabled: true
    YAML
    source = <<~RUBY
      def rename(hash)
        if hash
          do_this
          do_that
        end
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Style/GuardClause,Style/MissingElse,Style/EmptyElse'
                   ])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def rename(hash)
        return unless hash
          do_this
          do_that
      #{'  '}
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: explicit` of `Naming/BlockForwarding` with `Style/ArgumentsForwarding`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.1
      Naming/BlockForwarding:
        EnforcedStyle: explicit
    YAML
    source = <<~RUBY
      def some_method(&block)
        render &block
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Naming/BlockForwarding,Style/ArgumentsForwarding'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def some_method(&block)
        render &block
      end
    RUBY
  end

  it 'corrects `Style/ArgumentsForwarding` with `Style/MethodDefParentheses`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.2
    YAML
    source = <<~RUBY
      def draw_point **opts
        draw_rect(**opts)
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Style/ArgumentsForwarding,Style/MethodDefParentheses'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def draw_point(**)
        draw_rect(**)
      end
    RUBY
  end

  it 'corrects `Style/ArgumentsForwarding` with `Style/MethodDefParentheses` for positional and block arguments' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.2
    YAML
    source = <<~RUBY
      def draw_point *args, &block
        draw_rect(*args, &block)
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect',
                     '--only', 'Style/ArgumentsForwarding,Style/MethodDefParentheses'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def draw_point(*, &)
        draw_rect(*, &)
      end
    RUBY
  end

  describe 'trailing comma cops' do
    let(:source) do
      <<~RUBY
        func({
          @abc => 0,
          @xyz => 1
        })
        func(
          {
            abc: 0
          }
        )
        func(
          {},
          {
            xyz: 1
          }
        )
      RUBY
    end

    let(:config) do
      {
        'Style/TrailingCommaInArguments' => {
          'EnforcedStyleForMultiline' => comma_style
        },
        'Style/TrailingCommaInArrayLiteral' => {
          'EnforcedStyleForMultiline' => comma_style
        },
        'Style/TrailingCommaInHashLiteral' => {
          'EnforcedStyleForMultiline' => comma_style
        }
      }
    end

    before do
      create_file('example.rb', source)
      create_file('.rubocop.yml', YAML.dump(config))
    end

    shared_examples 'corrects offenses without producing a double comma' do
      it 'corrects TrailingCommaInLiteral and TrailingCommaInArguments ' \
         'without producing a double comma' do
        cli.run(['--autocorrect-all'])

        expect(File.read('example.rb')).to eq(expected_corrected_source)

        expect($stderr.string).to eq('')
      end
    end

    context 'when the style is `comma`' do
      let(:comma_style) { 'comma' }
      let(:expected_corrected_source) do
        <<~RUBY
          # frozen_string_literal: true

          func({
                 @abc => 0,
                 @xyz => 1,
               })
          func(
            {
              abc: 0,
            },
          )
          func(
            {},
            {
              xyz: 1,
            },
          )
        RUBY
      end

      it_behaves_like 'corrects offenses without producing a double comma'
    end

    context 'when the style is `consistent_comma`' do
      let(:comma_style) { 'consistent_comma' }
      let(:expected_corrected_source) do
        <<~RUBY
          # frozen_string_literal: true

          func({
                 @abc => 0,
                 @xyz => 1,
               })
          func(
            {
              abc: 0,
            },
          )
          func(
            {},
            {
              xyz: 1,
            },
          )
        RUBY
      end

      it_behaves_like 'corrects offenses without producing a double comma'
    end
  end

  context 'space_inside_bracket cops' do
    let(:source) do
      <<~RUBY
        puts [ a[b], c[ d ], [1, 2] ]
        foo[[ 3, 4 ], [5, 6] ]
      RUBY
    end

    let(:config) do
      {
        'Layout/SpaceInsideArrayLiteralBrackets' => {
          'EnforcedStyle' => array_style
        },
        'Layout/SpaceInsideReferenceBrackets' => {
          'EnforcedStyle' => reference_style
        }
      }
    end

    before do
      create_file('example.rb', source)
      create_file('.rubocop.yml', YAML.dump(config))
    end

    shared_examples 'corrects offenses' do
      it 'corrects SpaceInsideArrayLiteralBrackets and SpaceInsideReferenceBrackets' do
        cli.run(['--autocorrect-all'])

        expect(File.read('example.rb')).to eq(corrected_source)

        expect($stderr.string).to eq('')
      end
    end

    context 'when array style is space & reference style is no space' do
      let(:array_style) { 'space' }
      let(:reference_style) { 'no_space' }

      let(:corrected_source) do
        <<~RUBY
          # frozen_string_literal: true

          puts [ a[b], c[d], [ 1, 2 ] ]
          foo[[ 3, 4 ], [ 5, 6 ]]
        RUBY
      end

      it_behaves_like 'corrects offenses'
    end

    context 'when array style is no_space & reference style is space' do
      let(:array_style) { 'no_space' }
      let(:reference_style) { 'space' }

      let(:corrected_source) do
        <<~RUBY
          # frozen_string_literal: true

          puts [a[ b ], c[ d ], [1, 2]]
          foo[ [3, 4], [5, 6] ]
        RUBY
      end

      it_behaves_like 'corrects offenses'
    end

    context 'when array style is compact & reference style is no_space' do
      let(:array_style) { 'compact' }
      let(:reference_style) { 'no_space' }

      let(:corrected_source) do
        <<~RUBY
          # frozen_string_literal: true

          puts [ a[b], c[d], [ 1, 2 ]]
          foo[[ 3, 4 ], [ 5, 6 ]]
        RUBY
      end

      it_behaves_like 'corrects offenses'
    end

    context 'when array style is compact & reference style is space' do
      let(:array_style) { 'compact' }
      let(:reference_style) { 'space' }

      let(:corrected_source) do
        <<~RUBY
          # frozen_string_literal: true

          puts [ a[ b ], c[ d ], [ 1, 2 ]]
          foo[ [ 3, 4 ], [ 5, 6 ] ]
        RUBY
      end

      it_behaves_like 'corrects offenses'
    end
  end

  it 'corrects IndentationWidth, RedundantBegin, and RescueEnsureAlignment offenses' do
    source = <<~RUBY
      def verify_section
            begin
            scroll_down_until_element_exists
            rescue StandardError
              scroll_down_until_element_exists
              end
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect-all'])).to eq(0)
    corrected = <<~RUBY
      # frozen_string_literal: true

      def verify_section
        scroll_down_until_element_exists
      rescue StandardError
        scroll_down_until_element_exists
      end
    RUBY
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'keeps parentheses around a for loop converted to an each block' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML
    create_file('example.rb', <<~RUBY)
      collect(for item in items do
        item
      end, fallback)
    RUBY

    expect(cli.run(%w[-A --only Style/For,Style/MethodCallWithArgsParentheses])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      collect(items.each do |item|
        item
      end, fallback)
    RUBY
  end

  it 'corrects `EnforcedStyle: for` of `Style/For` with `Style/RedundantBegin`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/For:
        EnforcedStyle: for
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo.each do |n|
        begin
          bar(n)
        rescue StandardError
          baz
        end
      end
    RUBY

    status = cli.run(['--autocorrect-all', '--only', 'Style/For,Style/RedundantBegin'])

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      for n in foo do
        begin
          bar(n)
        rescue StandardError
          baz
        end
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: for` of `Style/For` with `Style/BlockDelimiters` for a brace block in the receiver' do
    create_file('.rubocop.yml', <<~YAML)
      Style/For:
        EnforcedStyle: for
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo.select { |x|
        bar(x)
      }.each { |y|
        baz(y)
      }
    RUBY

    status = cli.run(['--autocorrect-all', '--only', 'Style/For,Style/BlockDelimiters'])

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo.select do |x|
        bar(x)
      end.each do |y|
        baz(y)
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: for` of `Style/For` with `EnforcedStyle: always` of `Style/ItBlockParameter`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/For:
        EnforcedStyle: for
      Style/ItBlockParameter:
        EnforcedStyle: always
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo.each do |x|
        bar(x)
      end
    RUBY

    status = cli.run(['--autocorrect-all', '--only', 'Style/For,Style/ItBlockParameter'])

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      for x in foo do
        bar(x)
      end
    RUBY
  end

  it 'corrects `Style/RedundantBegin` with `Style/MultilineMemoization`' do
    source = <<~RUBY
      @memo ||= begin
                  if condition
                    do_something
                  end
                end
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['-a', '--only', 'Style/RedundantBegin,Style/MultilineMemoization'])).to eq(0)
    corrected = <<~RUBY
      @memo ||= if condition
                    do_something
                  end
      #{trailing_whitespace * 10}
    RUBY
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'does not loop between `Style/RedundantBegin` and `Style/MultilineMemoization` with a multiline modifier `while`' do
    create_file('example.rb', <<~RUBY)
      foo ||= (bar while baz &&
                         qux)
    RUBY

    expect(cli.run(['-a', '--only', 'Style/RedundantBegin,Style/MultilineMemoization'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo ||= begin
                bar while baz &&
                         qux
              end
    RUBY
  end

  it 'corrects `Style/CaseLikeIf` with `Style/IfInsideElse` when the `else` branch holds a modifier `if`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      if x == 1
        :one
      elsif x == 2
        :two
      elsif x == 4
        :four
      else
        :three if x == 3
      end
    RUBY

    status = cli.run(%w[--autocorrect-all --only Style/CaseLikeIf,Style/IfInsideElse])
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      case x
      when 1
        :one
      when 2
        :two
      when 4
        :four
      else
        :three if x == 3
      end
    RUBY
  end

  it 'keeps the nested end when correcting `Lint/EmptyConditionalBody` with `Style/IfInsideElse`' do
    create_file('example.rb', <<~RUBY)
      if a
        foo
      else
        if b
        else
          bar
        end
      end
    RUBY

    expect(cli.run(%w[-A --only Lint/EmptyConditionalBody,Style/IfInsideElse])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if a
        foo
      else
          unless b
          bar
        end
      end
    RUBY
  end

  it 'corrects `Layout/SpaceAroundKeyword` with `Layout/SpaceInsideRangeLiteral`' do
    source = <<~RUBY
      def method
        1..super
      end
    RUBY
    create_file('example.rb', source)
    expect(
      cli.run(['-a', '--only', 'Layout/SpaceAroundKeyword,Layout/SpaceInsideRangeLiteral'])
    ).to eq(0)
    expect($stdout.string).to include('no offenses detected')
    expect(File.read('example.rb')).to eq(source)
  end

  it 'corrects LineEndConcatenation offenses leaving the ' \
     'RedundantInterpolation offense unchanged' do
    # If we change string concatenation from plus to backslash, the string
    # literal that follows must remain a string literal.
    source = <<~'RUBY'
      puts 'foo' +
           "#{bar}"
      puts 'a' +
        'b'
      "#{c}"
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect-all'])).to eq(0)
    corrected = ['# frozen_string_literal: true',
                 '',
                 "puts 'foo' \\",
                 '     "#{bar}"',
                 # Expressions that need correction from only one of these cops
                 # are corrected as expected.
                 "puts 'a' \\",
                 "     'b'",
                 'c.to_s',
                 ''].join("\n")
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'corrects `Style/LineEndConcatenation` with `Lint/AmbiguousOperatorPrecedence` wrapping a concatenation' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      x = 'foo' +
        'bar' <<
        'baz'
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Lint/AmbiguousOperatorPrecedence,Style/LineEndConcatenation']
    )

    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      x = ('foo' \\
        'bar') <<
        'baz'
    RUBY
  end

  it 'corrects Style/InverseMethods and Style/Not offenses' do
    source = <<~RUBY
      x.select {|y| not y.z }
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect-all', '--only', 'Style/InverseMethods,Style/Not'])).to eq(0)
    corrected = <<~RUBY
      x.reject {|y|  y.z }
    RUBY
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'corrects Style/Next and Style/SafeNavigation offenses' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 2.7
    YAML
    source = <<~RUBY
      until x
        if foo
          foo.some_method do
            y
          end
        end
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect-all', '--only', 'Style/Next,Style/SafeNavigation'])).to eq(0)
    corrected = <<~RUBY
      until x
        next unless foo
        foo.some_method do
          y
        end
      end
    RUBY
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'corrects `Lint/Lambda` and `Lint/UnusedBlockArgument` offenses' do
    source = <<~RUBY
      c = -> event do
        puts 'Hello world'
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Lint/Lambda,Lint/UnusedBlockArgument'
                   ])).to eq(0)
    corrected = <<~RUBY
      c = lambda do |_event|
        puts 'Hello world'
      end
    RUBY
    expect(File.read('example.rb')).to eq(corrected)
  end

  describe 'caching' do
    let(:cache) do
      instance_double(RuboCop::ResultCache, 'valid?' => true, 'load' => cached_offenses)
    end
    let(:source) { %(puts "Hi"\n) }

    before do
      allow(RuboCop::ResultCache).to receive(:new) { cache }
      create_file('example.rb', source)
    end

    context 'with no offenses in the cache' do
      let(:cached_offenses) { [] }

      it "doesn't correct offenses" do
        expect(cli.run(['--autocorrect-all'])).to eq(0)
        expect(File.read('example.rb')).to eq(source)
      end
    end

    context 'with an offense in the cache' do
      let(:cached_offenses) { ['Style/StringLiterals: ...'] }

      it 'corrects offenses' do
        allow(cache).to receive(:save)
        expect(cli.run(['--autocorrect-all'])).to eq(0)
        expect(File.read('example.rb')).to eq(<<~RUBY)
          # frozen_string_literal: true

          puts 'Hi'
        RUBY
      end
    end
  end

  %i[line_count_based semantic braces_for_chaining].each do |style|
    context "when BlockDelimiters has #{style} style" do
      it 'corrects SpaceBeforeBlockBraces, SpaceInsideBlockBraces offenses' do
        source = <<~RUBY
          r = foo.map{|a|
            a.bar.to_s
          }
          foo.map{|a|
            a.bar.to_s
          }.baz
        RUBY
        create_file('example.rb', source)
        create_file('.rubocop.yml', <<~YAML)
          Lint/UselessAssignment:
            Enabled: false
          Style/BlockDelimiters:
            EnforcedStyle: #{style}
        YAML
        expect(cli.run(['--autocorrect-all'])).to eq(0)
        # rubocop:disable-next Style/HashLikeCase -- the source under test is what it is
        corrected = case style
                    when :semantic
                      <<~RUBY
                        # frozen_string_literal: true

                        r = foo.map { |a|
                          a.bar.to_s
                        }
                        foo.map { |a|
                          a.bar.to_s
                        }.baz
                      RUBY
                    when :braces_for_chaining
                      <<~RUBY
                        # frozen_string_literal: true

                        r = foo.map do |a|
                          a.bar.to_s
                        end
                        foo.map { |a|
                          a.bar.to_s
                        }.baz
                      RUBY
                    when :line_count_based
                      <<~RUBY
                        # frozen_string_literal: true

                        r = foo.map do |a|
                          a.bar.to_s
                        end
                        foo.map do |a|
                          a.bar.to_s
                        end.baz
                      RUBY
                    end
        expect($stderr.string).to eq('')
        expect(File.read('example.rb')).to eq(corrected)
      end
    end
  end

  it 'corrects InitialIndentation offenses' do
    source = <<~RUBY
      # comment 1

      # comment 2
      def func
        begin
          foo
          bar
        rescue StandardError
          baz
        end
      end
    RUBY
    create_file('example.rb', source)
    create_file('.rubocop.yml', <<~YAML)
      Layout/DefEndAlignment:
        AutoCorrect: always
    YAML
    expect(cli.run(['--autocorrect-all'])).to eq(0)
    corrected = <<~RUBY
      # frozen_string_literal: true

      # comment 1

      # comment 2
      def func
        foo
        bar
      rescue StandardError
        baz
      end
    RUBY
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'reports an offense left after removing a redundant directive once, where it ends up' do
    create_file('example.rb', <<~RUBY)
      # frozen_string_literal: true

      # rubocop:disable Style/For
      $g = 'a'
      # rubocop:enable Style/For
    RUBY
    expect(cli.run(%w[--autocorrect --format simple])).to eq(1)
    expect($stdout.string).to eq(<<~RESULT)
      == example.rb ==
      W:  3:  1: [Corrected] Lint/RedundantCopDisableDirective: Unnecessary disabling of Style/For.
      C:  3:  1: Style/GlobalVars: Do not introduce global variables.
      W:  4: 18: [Corrected] Lint/RedundantCopEnableDirective: Unnecessary enabling of Style/For.

      1 file inspected, 3 offenses detected, 2 offenses corrected
    RESULT
    expect(File.read('example.rb')).to eq("# frozen_string_literal: true\n\n$g = 'a'\n")
  end

  it 'removes a redundant directive that autocorrection moves onto the line of an offense corrected earlier' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        DisabledByDefault: true
      Lint/RedundantCopDisableDirective:
        Enabled: true
      Style/FrozenStringLiteralComment:
        Enabled: true
      Style/Semicolon:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      foo # rubocop:disable Style/Semicolon
      bar;
    RUBY

    expect(cli.run(['--autocorrect-all'])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true
      foo
      bar
    RUBY
  end

  it 'corrects a disabled cop that becomes redundant once other redundant cops are removed from the directive' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        DisabledByDefault: true
      Layout/LineLength:
        Enabled: true
        Max: 60
        AllowCopDirectives: false
      Lint/RedundantCopDisableDirective:
        Enabled: true
      Lint/RedundantCopEnableDirective:
        Enabled: true
      Metrics/AbcSize:
        Enabled: true
      Style/GlobalVars:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      # rubocop:disable Layout/LineLength, Style/GlobalVars, Metrics/AbcSize
      $foo = 1
      # rubocop:enable Layout/LineLength, Style/GlobalVars, Metrics/AbcSize
    RUBY

    expect(cli.run(['--autocorrect-all'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # rubocop:disable Style/GlobalVars
      $foo = 1
      # rubocop:enable Style/GlobalVars
    RUBY
  end

  it 'corrects RedundantCopDisableDirective offenses' do
    source = <<~RUBY
      class A
        # rubocop:disable Metrics/MethodLength
        def func
          # rubocop:enable Metrics/MethodLength
          x = foo # rubocop:disable Lint/UselessAssignment,Style/For
          # rubocop:disable all
          # rubocop:disable Style/ClassVars
          @@bar = "3"
        end
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run(%w[--autocorrect-all --format simple])).to eq(1)
    expect($stdout.string).to eq(<<~RESULT)
      == example.rb ==
      C:  1:  1: [Corrected] Style/FrozenStringLiteralComment: Missing frozen string literal comment.
      C:  2:  1: [Corrected] Layout/EmptyLineAfterMagicComment: Expected at least 1 empty line after magic comments; found 0.
      C:  3:  1: Style/Documentation: Missing top-level documentation comment for class A.
      W:  4:  3: [Corrected] Lint/RedundantCopDisableDirective: Unnecessary disabling of Metrics/MethodLength.
      C:  5:  3: [Corrected] Layout/IndentationWidth: Use 2 (not 6) spaces for indentation.
      W:  5: 22: [Corrected] Lint/RedundantCopEnableDirective: Unnecessary enabling of Metrics/MethodLength.
      W:  7: 54: [Corrected] Lint/RedundantCopDisableDirective: Unnecessary disabling of Style/For.
      W:  9:  5: [Corrected] Lint/RedundantCopDisableDirective: Unnecessary disabling of Style/ClassVars.

      1 file inspected, 8 offenses detected, 7 offenses corrected
    RESULT
    corrected = <<~RUBY
      # frozen_string_literal: true

      class A
        def func
          x = foo # rubocop:disable Lint/UselessAssignment
          # rubocop:disable all
          @@bar = "3"
        end
      end
    RUBY
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'corrects RedundantBegin offenses and fixes indentation etc' do
    source = <<~RUBY
        def func
          begin
            foo
            bar
          rescue
            baz
          end
        end

        def func; begin; x; y; rescue; z end end

      def method
        begin
          BlockA do |strategy|
            foo
          end

          BlockB do |portfolio|
            foo
          end

        rescue => e # some problem
          bar
        end
      end

      def method
        begin # comment 1
          do_some_stuff
        rescue # comment 2
        end # comment 3
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect-all'])).to eq(1)
    corrected = <<~RUBY
      # frozen_string_literal: true

      def func
        foo
        bar
      rescue StandardError
        baz
      end

      def func
        x
        y
      rescue StandardError
        z
      end

      def method
        BlockA do |_strategy|
          foo
        end

        BlockB do |_portfolio|
          foo
        end
      rescue StandardError # some problem
        bar
      end

      def method
        # comment 1

        do_some_stuff
      rescue StandardError # comment 2
      end
    RUBY
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'corrects Tab and IndentationConsistency offenses' do
    source = <<~RUBY
        render_views
          describe 'GET index' do
      \t    it 'returns http success' do
      \t    end
      \tdescribe 'admin user' do
           before(:each) do
      \t    end
      \tend
          end
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect-all'])).to eq(0)
    corrected = <<~RUBY
      # frozen_string_literal: true

      render_views
      describe 'GET index' do
        it 'returns http success' do
        end
        describe 'admin user' do
          before(:each) do
          end
        end
      end
    RUBY
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'corrects IndentationWidth and IndentationConsistency offenses' do
    source = <<~RUBY
      require 'spec_helper'
      describe ArticlesController do
        render_views
          describe "GET 'index'" do
                  it "returns http success" do
                  end
              describe "admin user" do
                   before(:each) do
                  end
              end
          end
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect-all'])).to eq(0)
    corrected = <<~RUBY
      # frozen_string_literal: true

      require 'spec_helper'
      describe ArticlesController do
        render_views
        describe "GET 'index'" do
          it 'returns http success' do
          end
          describe 'admin user' do
            before(:each) do
            end
          end
        end
      end
    RUBY
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'corrects IndentationWidth and IndentationConsistency offenses' \
     'when using `EnforcedStyle: outdent` and ' \
     '`EnforcedStyle: indented_internal_methods`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/AccessModifierIndentation:
        EnforcedStyle: outdent
      Layout/IndentationConsistency:
        EnforcedStyle: indented_internal_methods
    YAML

    source = <<~RUBY
      class Foo
                         private

          def do_something
            # something
          end
      end
    RUBY
    create_file('example.rb', source)

    expect(cli.run([
                     '--autocorrect-all',
                     '--only',
                     [
                       'Layout/AccessModifierIndentation',
                       'Layout/IndentationConsistency',
                       'Layout/IndentationWidth'
                     ].join(',')
                   ])).to eq(0)

    corrected = <<~RUBY
      class Foo
      private

        def do_something
          # something
        end
      end
    RUBY
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'corrects IndentationWidth and IndentationConsistency offenses' \
     'without correcting `Style/TrailingBodyOnClass`' do
    source = <<~RUBY
      class Test foo
          def func1
          end
            def func2
            end
      end
    RUBY
    create_file('example.rb', source)

    expect(cli.run([
                     '--autocorrect-all',
                     '--only',
                     ['Layout/IndentationConsistency', 'Layout/IndentationWidth'].join(',')
                   ])).to eq(0)

    corrected = <<~RUBY
      class Test foo
                 def func1
                 end
                 def func2
                 end
      end
    RUBY
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'corrects IndentationWidth and IndentationConsistency offenses ' \
     'with an inline access modifier and `EnforcedStyle: outdent` of ' \
     '`Layout/AccessModifierIndentation`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/AccessModifierIndentation:
        EnforcedStyle: outdent
    YAML
    create_file('example.rb', <<~RUBY)
      module Foo
      private def bar
      end
      alias baz bar
      end
    RUBY

    expect(cli.run([
                     '--autocorrect-all',
                     '--only',
                     ['Layout/IndentationConsistency', 'Layout/IndentationWidth'].join(',')
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      module Foo
        private def bar
        end
        alias baz bar
      end
    RUBY
  end

  it 'corrects `Layout/AccessModifierIndentation` and `Layout/IndentationWidth` when `end` is not aligned with `class`' do
    create_file('example.rb', <<~RUBY)
      x = class Foo
        private
        def bar; end
        public
        def baz; end
      end
    RUBY

    expect(
      cli.run(
        ['--autocorrect-all', '--only', 'Layout/AccessModifierIndentation,Layout/IndentationWidth']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      x = class Foo
            private
            def bar; end
            public
            def baz; end
      end
    RUBY
  end

  it 'corrects `Layout/EmptyLinesAroundBlockBody` with `EnforcedStyle: empty_lines` and `Style/EvalWithLocation` when the eval call ends the block body' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundBlockBody:
        EnforcedStyle: empty_lines
    YAML
    create_file('example.rb', <<~RUBY)
      foo do
        bar.instance_eval "def baz; end"
      end
    RUBY

    expect(
      cli.run(
        ['--autocorrect-all', '--only', 'Layout/EmptyLinesAroundBlockBody,Style/EvalWithLocation']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo do

        bar.instance_eval "def baz; end", __FILE__, __LINE__

      end
    RUBY
  end

  it 'corrects `Layout/EmptyLinesAroundClassBody` with `EnforcedStyle: empty_lines` and `Style/MethodCallWithArgsParentheses` when the call ends the class body' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundClassBody:
        EnforcedStyle: empty_lines
      Style/MethodCallWithArgsParentheses:
        IgnoreMacros: false
    YAML
    create_file('example.rb', <<~RUBY)
      class Foo
        do_something bar
      end
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all', '--only',
          'Layout/EmptyLinesAroundClassBody,Style/MethodCallWithArgsParentheses'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      class Foo

        do_something(bar)

      end
    RUBY
  end

  it 'corrects `Layout/EmptyLinesAroundClassBody` with `EnforcedStyle: empty_lines_special` and `Style/MethodCallWithArgsParentheses` when the call precedes the first method definition' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundClassBody:
        EnforcedStyle: empty_lines_special
      Style/MethodCallWithArgsParentheses:
        IgnoreMacros: false
    YAML
    create_file('example.rb', <<~RUBY)
      class Foo
        include Bar
        def do_something
        end
      end
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all', '--only',
          'Layout/EmptyLinesAroundClassBody,Style/MethodCallWithArgsParentheses'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      class Foo
        include(Bar)

        def do_something
        end

      end
    RUBY
  end

  it 'corrects `Layout/EmptyLinesAroundClassBody` with `EnforcedStyle: empty_lines_special` and `Layout/IndentationConsistency` offenses without a whitespace-only line' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundClassBody:
        EnforcedStyle: empty_lines_special
    YAML
    create_file('example.rb', <<~RUBY)
      class Foo
        include Bar
      def do_something
      end
      end
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all', '--only',
          %w[
            Layout/DefEndAlignment Layout/EmptyLinesAroundClassBody
            Layout/IndentationConsistency Layout/IndentationWidth
          ].join(',')
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      class Foo
        include Bar

        def do_something
        end

      end
    RUBY
  end

  it 'corrects `Layout/EmptyLinesAroundClassBody` with `EnforcedStyle: empty_lines_special` and `Layout/EmptyLinesAroundAccessModifier` with `EnforcedStyle: only_before` for a conditional access modifier' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundAccessModifier:
        EnforcedStyle: only_before
      Layout/EmptyLinesAroundClassBody:
        EnforcedStyle: empty_lines_special
    YAML
    create_file('example.rb', <<~RUBY)
      class Foo
        private if condition
        def do_something; end
      end
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Layout/EmptyLinesAroundAccessModifier,Layout/EmptyLinesAroundClassBody']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      class Foo

        private if condition
        def do_something; end

      end
    RUBY
  end

  it 'corrects `Layout/EmptyLinesAroundClassBody` and `Layout/IndentationWidth` offenses without a whitespace-only line' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundClassBody:
        EnforcedStyle: empty_lines
    YAML
    create_file('example.rb', <<~RUBY)
      class Foo
      def do_something
      end

      end
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect-all',
          '--only',
          ['Layout/EmptyLinesAroundClassBody', 'Layout/IndentationWidth'].join(',')
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      class Foo

        def do_something
        end

      end
    RUBY
  end

  it 'corrects SymbolProc and SpaceBeforeBlockBraces offenses' do
    source = ['foo.map{ |a| a.nil? }']
    create_file('example.rb', source)
    expect(cli.run(['-D', '--autocorrect-all'])).to eq(0)
    corrected = "# frozen_string_literal: true\n\nfoo.map(&:nil?)\n"
    expect(File.read('example.rb')).to eq(corrected)
    uncorrected = $stdout.string.split($RS).select do |line|
      line.include?('example.rb:') && !line.include?('[Corrected]')
    end
    expect(uncorrected).to be_empty # Hence exit code 0.
  end

  it 'corrects only IndentationWidth without crashing' do
    source = <<~RUBY
      foo = if bar
        something
      elsif baz
        other_thing
      else
        raise
      end
    RUBY
    create_file('example.rb', source)
    expect(cli.run(%w[--only IndentationWidth --autocorrect-all])).to eq(0)
    corrected = <<~RUBY
      foo = if bar
              something
      elsif baz
        other_thing
      else
        raise
      end
    RUBY
    expect(File.read('example.rb')).to eq(corrected)
  end

  it 'honors Exclude settings in individual cops' do
    source = 'puts %x(ls)'
    create_file('example.rb', source)
    create_file('.rubocop.yml', <<~YAML)
      Style/CommandLiteral:
        Exclude:
          - example.rb
      Style/FrozenStringLiteralComment:
        Enabled: false
    YAML
    expect(cli.run(['--autocorrect-all'])).to eq(0)
    expect($stdout.string).to include('no offenses detected')
    expect(File.read('example.rb')).to eq("#{source}\n")
  end

  it 'corrects code with indentation problems' do
    create_file('example.rb', <<~RUBY)
      module Bar
      class Goo
        def something
          first call
            do_other 'things'
            if other > 34
              more_work
            end
        end
      end
      end

      module Foo
      class Bar

        STUFF = [
                  {
                    some: 'hash',
                  },
                       {
                    another: 'hash',
                    with: 'more'
                  },
                ].freeze
      end
      end
    RUBY
    expect(cli.run(['--autocorrect-all'])).to eq(1)
    expect(File.read('example.rb'))
      .to eq(<<~RUBY)
        # frozen_string_literal: true

        module Bar
          class Goo
            def something
              first call
              do_other 'things'
              return unless other > 34

              more_work
            end
          end
        end

        module Foo
          class Bar
            STUFF = [
              {
                some: 'hash'
              },
              {
                another: 'hash',
                with: 'more'
              }
            ].freeze
          end
        end
      RUBY
  end

  it 'can change block comments and indent them' do
    create_file('example.rb', <<~RUBY)
      module Foo
      class Bar
      =begin
      This is a nice long
      comment
      which spans a few lines
      =end
        def baz
          do_something
        end
      end
      end
    RUBY
    expect(cli.run(['--autocorrect-all'])).to eq(1)
    expect(File.read('example.rb'))
      .to eq(<<~RUBY)
        # frozen_string_literal: true

        module Foo
          class Bar
            # This is a nice long
            # comment
            # which spans a few lines
            def baz
              do_something
            end
          end
        end
      RUBY
  end

  it 'can correct two problems with blocks' do
    # {} should be do..end and space is missing.
    create_file('example.rb', <<~RUBY)
      (1..10).each{ |i|
        puts i
      }
    RUBY
    expect(cli.run(['--autocorrect-all'])).to eq(0)
    expect(File.read('example.rb'))
      .to eq(<<~RUBY)
        # frozen_string_literal: true

        (1..10).each do |i|
          puts i
        end
      RUBY
  end

  it 'corrects `Layout/ClassStructure` with `Layout/EmptyLinesAroundClassBody`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class Foo

        def self.bar
        end
        BAZ = 1
      end
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Layout/ClassStructure,Layout/EmptyLinesAroundClassBody']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      class Foo
        BAZ = 1
        def self.bar
        end
      end
    RUBY
  end

  it 'corrects `Layout/ClassStructure` with `Layout/EmptyLines`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class Foo
        def self.bar
        end


        def baz
        end
        def self.qux
        end
      end
    RUBY

    status = cli.run(['--autocorrect-all', '--only', 'Layout/ClassStructure,Layout/EmptyLines'])

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      class Foo
        def self.bar
        end

        def self.qux
        end
        def baz
        end
      end
    RUBY
  end

  it 'corrects `Layout/ClassStructure` with `EnforcedStyle: only_before` of `Layout/EmptyLinesAroundAccessModifier`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundAccessModifier:
        EnforcedStyle: only_before
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class Foo
        private

        def bar
        end
        BAZ = 1
      end
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Layout/ClassStructure,Layout/EmptyLinesAroundAccessModifier']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      class Foo
        private
        BAZ = 1
        def bar
        end
      end
    RUBY
  end

  it 'corrects `Layout/ClassStructure` with `Style/AccessModifierDeclarations`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class Foo
        private

        def x
          1
        end
        public def y
          2
        end
      end
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Layout/ClassStructure,Style/AccessModifierDeclarations']
    )

    expect(status).to eq(1)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      class Foo
        private

        def x
          1
        end
      public

      def y
          2
        end
      end
    RUBY
  end

  it 'corrects `Style/AccessorGrouping` with `Style/BisectedAttrAccessor`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class Foo
        attr_writer :y
        attr_reader :z
        attr_writer :z
      end
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Style/AccessorGrouping,Style/BisectedAttrAccessor']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      class Foo
        attr_writer :y
        attr_accessor :z
      end
    RUBY
  end

  it 'corrects `Layout/ClassStructure` with `Style/BisectedAttrAccessor`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/ClassStructure:
        Categories:
          attribute_macros:
            - attr_reader
            - attr_writer
        ExpectedOrder:
          - public_attribute_macros
          - public_methods
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class Foo
        attr_reader :x

        def a
          1
        end
        attr_writer :x
      end
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Layout/ClassStructure,Style/BisectedAttrAccessor']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      class Foo
        attr_accessor :x

        def a
          1
        end
      end
    RUBY
  end

  it 'corrects `Layout/ClassStructure` with `Style/RedundantInitialize`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class Foo
        def a
          1
        end
        def initialize; end
      end
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Layout/ClassStructure,Style/RedundantInitialize']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      class Foo
        def a
          1
        end
      end
    RUBY
  end

  # A case where two cops, EmptyLinesAroundBody and EmptyLines, try to
  # remove the same line in autocorrect.
  it 'can correct two empty lines at end of class body' do
    create_file('example.rb', <<~RUBY)
      class Test
        def f
        end


      end
    RUBY
    expect(cli.run(['--autocorrect-all'])).to eq(1)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      class Test
        def f; end
      end
    RUBY
  end

  # A case where WordArray's correction can be clobbered by
  # AccessModifierIndentation's correction.
  it 'can correct indentation and another thing' do
    create_file('example.rb', <<~RUBY)
      class Dsl
      private
        A = ["git", "path",]
      end
    RUBY
    exit_status = cli.run(
      %w[--autocorrect-all --format emacs --only] << %w[
        WordArray AccessModifierIndentation
        Documentation TrailingCommaInArrayLiteral
      ].join(',')
    )
    expect(exit_status).to eq(1)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      class Dsl
        private
        A = %w[git path]
      end
    RUBY
    e = abs('example.rb')
    expect($stdout.string).to eq(<<~RESULT)
      #{e}:1:1: C: Style/Documentation: Missing top-level documentation comment for `class Dsl`.
      #{e}:2:1: C: [Corrected] Layout/AccessModifierIndentation: Indent access modifiers like `private`.
      #{e}:3:7: C: [Corrected] Style/WordArray: Use `%w` or `%W` for an array of words.
      #{e}:3:21: C: [Corrected] Style/TrailingCommaInArrayLiteral: Avoid comma after the last item of an array.
    RESULT
  end

  # A case where the same cop could try to correct an offense twice in one
  # place.
  it 'can correct empty line inside special form of nested modules' do
    create_file('example.rb', <<~RUBY)
      module A module B

      end end
    RUBY
    expect(cli.run(['--autocorrect-all'])).to eq(1)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      module A
        module B
        end
      end
    RUBY
    uncorrected = $stdout.string.split($RS).select do |line|
      line.include?('example.rb:') && !line.include?('[Corrected]')
    end
    expect(uncorrected).not_to be_empty # Hence exit code 1.
  end

  it 'can correct single line methods' do
    create_file('.rubocop.yml', <<~YAML)
      Style/EndlessMethod:
        EnforcedStyle: disallow
    YAML
    create_file('example.rb', <<~RUBY)
      def func1; do_something end # comment
      def func2() do_1; do_2; end
    RUBY
    exit_status = cli.run(
      %w[--autocorrect-all --format offenses --only] << %w[
        SingleLineMethods Semicolon EmptyLineBetweenDefs
        DefWithParentheses TrailingWhitespace TrailingBodyOnMethodDefinition
        DefEndAlignment IndentationConsistency
      ].join(',')
    )
    expect(exit_status).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # comment
      def func1
        do_something
      end

      def func2
        do_1
        do_2
      end
    RUBY
    expect($stdout.string).to eq(<<~RESULT)

      4   Layout/TrailingWhitespace [Safe Correctable]
      3   Style/Semicolon [Safe Correctable]
      2   Layout/IndentationConsistency [Safe Correctable]
      2   Style/SingleLineMethods [Safe Correctable]
      1   Layout/DefEndAlignment [Safe Correctable]
      1   Layout/EmptyLineBetweenDefs [Safe Correctable]
      1   Style/DefWithParentheses [Safe Correctable]
      1   Style/TrailingBodyOnMethodDefinition [Safe Correctable]
      --
      15  Total in 1 file

    RESULT
  end

  # In this example, the autocorrection (changing "fail" to "raise")
  # creates a new problem (alignment of parameters), which is also
  # corrected automatically.
  it 'can correct a problem and the problem it creates' do
    create_file('example.rb', <<~RUBY)
      fail NotImplementedError,
           'Method should be overridden in child classes'
    RUBY
    expect(cli.run(['--autocorrect-all', '--only', 'SignalException,ArgumentAlignment'])).to eq(0)
    expect(File.read('example.rb'))
      .to eq(<<~RUBY)
        raise NotImplementedError,
              'Method should be overridden in child classes'
      RUBY
    expect($stdout.string).to eq(<<~RESULT)
      Inspecting 1 file
      C

      Offenses:

      example.rb:1:1: C: [Corrected] Style/SignalException: Always use raise to signal exceptions.
      fail NotImplementedError,
      ^^^^
      example.rb:2:6: C: [Corrected] Layout/ArgumentAlignment: Align the arguments of a method call if they span more than one line.
           'Method should be overridden in child classes'
           ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

      1 file inspected, 2 offenses detected, 2 offenses corrected
    RESULT
  end

  # Thanks to repeated autocorrection, we can get rid of the trailing
  # spaces, and then the extra empty line.
  it 'can correct two problems in the same place' do
    create_file('example.rb', ['# Example class.', 'class Klass', '  ', '  def f; end', 'end'])
    expect(cli.run(['--autocorrect-all', '--only',
                    'Layout/TrailingWhitespace,' \
                    'Layout/EmptyLinesAroundClassBody'])).to eq(0)
    expect(File.read('example.rb'))
      .to eq(<<~RUBY)
        # Example class.
        class Klass
          def f; end
        end
      RUBY
    expect($stderr.string).to eq('')
    expect($stdout.string).to eq(<<~RESULT)
      Inspecting 1 file
      C

      Offenses:

      example.rb:3:1: C: [Corrected] Layout/EmptyLinesAroundClassBody: Extra empty line detected at class body beginning.
      example.rb:3:1: C: [Corrected] Layout/TrailingWhitespace: Trailing whitespace detected.

      1 file inspected, 2 offenses detected, 2 offenses corrected
    RESULT
  end

  it 'can correct MethodDefParentheses and other offense' do
    create_file('example.rb', <<~RUBY)
      def primes limit
        1.upto(limit).select { |i| i.even? }
      end
    RUBY
    expect(cli.run(%w[-D --autocorrect-all
                      --only Style/MethodDefParentheses,Style/SymbolProc]))
      .to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def primes(limit)
        1.upto(limit).select(&:even?)
      end
    RUBY
    expect($stdout.string).to eq(<<~RESULT)
      Inspecting 1 file
      C

      Offenses:

      example.rb:1:12: C: [Corrected] Style/MethodDefParentheses: Use def with parentheses when there are parameters.
      def primes limit
                 ^^^^^
      example.rb:2:24: C: [Corrected] Style/SymbolProc: Pass &:even? as an argument to select instead of a block.
        1.upto(limit).select { |i| i.even? }
                             ^^^^^^^^^^^^^^^

      1 file inspected, 2 offenses detected, 2 offenses corrected
    RESULT
  end

  it 'can correct WordArray and SpaceAfterComma offenses' do
    create_file('example.rb', <<~RUBY)
      f(type: ['offline','offline_payment'],
        bar_colors: ['958c12','953579','ff5800','0085cc'])
    RUBY
    expect(cli.run(%w[-D --autocorrect-all --format o --only WordArray,SpaceAfterComma])).to eq(0)
    expect($stdout.string)
      .to eq(<<~RESULT)

        4  Layout/SpaceAfterComma [Safe Correctable]
        2  Style/WordArray [Safe Correctable]
        --
        6  Total in 1 file

      RESULT
    expect(File.read('example.rb'))
      .to eq(<<~RUBY)
        f(type: %w[offline offline_payment],
          bar_colors: %w[958c12 953579 ff5800 0085cc])
      RUBY
  end

  it 'corrects `Layout/SpaceAfterComma` with `Layout/SpaceBeforeSemicolon`' do
    create_file('example.rb', <<~RUBY)
      foo { |a, ; x|
      }
    RUBY
    expect(cli.run(%w[-a --only Layout/SpaceAfterComma,Layout/SpaceBeforeSemicolon])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo { |a,; x|
      }
    RUBY
  end

  it 'corrects `Layout/SpaceAfterSemicolon` with `Layout/SpaceBeforeSemicolon`' do
    create_file('example.rb', <<~RUBY)
      foo;;bar
    RUBY
    expect(cli.run(%w[-a --only Layout/SpaceAfterSemicolon,Layout/SpaceBeforeSemicolon])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo;; bar
    RUBY
  end

  it 'corrects `Style/MethodCallWithArgsParentheses` with `Style/Semicolon` after an omitted hash value' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
    YAML
    create_file('example.rb', <<~RUBY)
      obj.do_something foo, key:;
      bar
    RUBY

    expect(cli.run(%w[-a --only Style/MethodCallWithArgsParentheses,Style/Semicolon])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      obj.do_something(foo, key:)
      bar
    RUBY
  end

  it 'can correct SpaceAfterComma and HashSyntax offenses' do
    create_file('example.rb', "I18n.t('description',:property_name => property.name)")
    expect(cli.run(%w[-D --autocorrect-all --format emacs
                      --only SpaceAfterComma,HashSyntax])).to eq(0)
    expect($stdout.string)
      .to eq(["#{abs('example.rb')}:1:21: C: [Corrected] " \
              'Layout/SpaceAfterComma: Space missing after comma.',
              "#{abs('example.rb')}:1:22: C: [Corrected] " \
              'Style/HashSyntax: Use the new Ruby 1.9 hash syntax.',
              ''].join("\n"))
    expect(File.read('example.rb')).to eq(<<~RUBY)
      I18n.t('description', property_name: property.name)
    RUBY
  end

  it 'can correct HashSyntax and SpaceAroundOperators offenses' do
    create_file('example.rb', '{ :b=>1 }')
    expect(cli.run(%w[-D --autocorrect-all --format emacs
                      --only HashSyntax,SpaceAroundOperators])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      { b: 1 }
    RUBY
    expect($stdout.string)
      .to eq(<<~RESULT)
        #{abs('example.rb')}:1:3: C: [Corrected] Style/HashSyntax: Use the new Ruby 1.9 hash syntax.
        #{abs('example.rb')}:1:5: C: [Corrected] Layout/SpaceAroundOperators: Surrounding space missing for operator `=>`.
      RESULT
  end

  it 'can correct HashSyntax when --only is used' do
    create_file('example.rb', '{ :b=>1 }')
    expect(cli.run(%w[--autocorrect-all -f emacs --only Style/HashSyntax])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq("{ b: 1 }\n")
    expect($stdout.string)
      .to eq("#{abs('example.rb')}:1:3: C: [Corrected] Style/HashSyntax: " \
             "Use the new Ruby 1.9 hash syntax.\n")
  end

  it 'can correct TrailingEmptyLines and TrailingWhitespace offenses' do
    create_file('example.rb', ['# frozen_string_literal: true', '', '  ', '', ''])
    expect(cli.run(%w[--autocorrect-all --format emacs])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true
    RUBY
    expect($stdout.string).to eq(<<~RESULT)
      #{abs('example.rb')}:2:1: C: [Corrected] Layout/TrailingEmptyLines: 3 trailing blank lines detected.
      #{abs('example.rb')}:3:1: C: [Corrected] Layout/TrailingWhitespace: Trailing whitespace detected.
    RESULT
  end

  it 'can correct MethodCallWithoutArgsParentheses and EmptyLiteral offenses' do
    create_file('example.rb', 'Hash.new()')
    exit_status = cli.run(
      %w[--autocorrect-all --format emacs
         --only Style/MethodCallWithoutArgsParentheses,Style/EmptyLiteral]
    )
    expect(exit_status).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      {}
    RUBY
    expect($stdout.string).to eq(<<~RESULT)
      #{abs('example.rb')}:1:1: C: [Corrected] Style/EmptyLiteral: Use hash literal `{}` instead of `Hash.new()`.
      #{abs('example.rb')}:1:9: C: [Corrected] Style/MethodCallWithoutArgsParentheses: Do not use parentheses for method calls with no arguments.
    RESULT
  end

  it 'can correct IndentHash offenses with separator style' do
    create_file('example.rb', <<~RUBY)
      CONVERSION_CORRESPONDENCE = {
                    match_for_should: :match,
                match_for_should_not: :match_when_negated,
          failure_message_for_should: :failure_message,
      failure_message_for_should_not: :failure_message_when
      }
    RUBY
    create_file('.rubocop.yml', <<~YAML)
      Layout/HashAlignment:
        EnforcedColonStyle: separator
    YAML
    expect(cli.run(%w[--autocorrect-all])).to eq(0)
    expect(File.read('example.rb'))
      .to eq(<<~RUBY)
        # frozen_string_literal: true

        CONVERSION_CORRESPONDENCE = {
                        match_for_should: :match,
                    match_for_should_not: :match_when_negated,
              failure_message_for_should: :failure_message,
          failure_message_for_should_not: :failure_message_when
        }.freeze
      RUBY
  end

  it 'does not say [Corrected] if correction is not possible' do
    src = <<~RUBY
      func a do b end
      Signal.trap('TERM') { system(cmd); exit }
      def self.some_method(foo, bar: 1)
        log.debug(foo)
      end
    RUBY
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 2.7
      Style/Semicolon:
        AutoCorrect: disabled
    YAML
    create_file('example.rb', src)
    exit_status = cli.run(
      %w[-a -f simple
         --only Style/BlockDelimiters,Style/Semicolon,Lint/UnusedMethodArgument]
    )
    expect(exit_status).to eq(1)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(src)
    expect($stdout.string).to eq(<<~RESULT)
      == example.rb ==
      C:  1:  8: Style/BlockDelimiters: Prefer {...} over do...end for single-line blocks.
      C:  2: 34: Style/Semicolon: Do not use semicolons to terminate expressions.
      W:  3: 27: Lint/UnusedMethodArgument: Unused method argument - bar.

      1 file inspected, 3 offenses detected
    RESULT
  end

  it 'says [Correctable] if correction is unsafe' do
    src = <<~RUBY
      var = :false
      %w('foo', "bar")
    RUBY
    corrected = <<~RUBY
      var = :false
      %w('foo', "bar")
    RUBY
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 2.7
    YAML
    create_file('example.rb', src)
    exit_status = cli.run(%w[-a -f simple --only Lint/BooleanSymbol,Lint/PercentStringArray])
    expect(exit_status).to eq(1)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(corrected)
    expect($stdout.string).to eq(<<~RESULT)
      == example.rb ==
      W:  1:  7: [Correctable] Lint/BooleanSymbol: Symbol with a boolean name - you probably meant to use false.
      W:  2:  1: [Correctable] Lint/PercentStringArray: Within %w/%W, quotes and ',' are unnecessary and may be unwanted in the resulting strings.

      1 file inspected, 2 offenses detected, 2 more offenses can be corrected with `rubocop -A`
    RESULT
  end

  it 'does not hang SpaceAfterPunctuation and SpaceInsideParens' do
    create_file('example.rb', 'some_method(a, )')
    Timeout.timeout(10) { expect(cli.run(%w[--autocorrect-all])).to eq(0) }
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      some_method(a)
    RUBY
  end

  it 'does not hang SpaceAfterPunctuation and SpaceInsideArrayLiteralBrackets' do
    create_file('example.rb', 'puts [1, ]')
    Timeout.timeout(10) { expect(cli.run(%w[--autocorrect-all])).to eq(0) }
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      puts [1]
    RUBY
  end

  it 'can be disabled for any cop in configuration' do
    create_file('example.rb', 'puts "Hello", 123456')
    create_file('.rubocop.yml', <<~YAML)
      Style/StringLiterals:
        AutoCorrect: disabled
    YAML
    expect(cli.run(%w[--autocorrect-all])).to eq(1)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      puts "Hello", 123_456
    RUBY
  end

  it 'handles different SpaceInsideBlockBraces and SpaceInsideHashLiteralBraces' do
    create_file('example.rb', <<~RUBY)
      puts({foo: bar,
       bar: baz,})
      foo.each {bar;}
    RUBY
    create_file('.rubocop.yml', <<~YAML)
      Layout/SpaceInsideBlockBraces:
        EnforcedStyle: space
      Layout/SpaceInsideHashLiteralBraces:
        EnforcedStyle: no_space
      Style/TrailingCommaInHashLiteral:
        EnforcedStyleForMultiline: consistent_comma
    YAML
    expect(cli.run(%w[--autocorrect-all])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      puts({foo: bar,
            bar: baz,})
      foo.each { bar }
    RUBY
  end

  it 'corrects Style/BlockDelimiters offenses when specifying' \
     'Layout/SpaceInsideBlockBraces together' do
    create_file('example.rb', <<~RUBY)
      each {
      }
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/SpaceInsideBlockBraces:
        EnforcedStyle: space
      Style/BlockDelimiters:
        EnforcedStyle: line_count_based
    YAML

    expect(cli.run(%w[--autocorrect-all])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      each do
      end
    RUBY
  end

  it 'corrects `EnforcedStyle: semantic` of `Style/BlockDelimiters` with `EnforcedStyle: no_space` of ' \
     '`Layout/SpaceBeforeBlockBraces` without breaking the code' do
    create_file('example.rb', <<~RUBY)
      foo.each { |x| puts x }
      bar = baz.map { |x| x * 2 }
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/SpaceBeforeBlockBraces:
        EnforcedStyle: no_space
      Style/BlockDelimiters:
        EnforcedStyle: semantic
    YAML

    expect(cli.run(%w[--autocorrect-all --only
                      Style/BlockDelimiters,Layout/SpaceBeforeBlockBraces])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo.each do |x| puts x end
      bar = baz.map{ |x| x * 2 }
    RUBY
  end

  it 'corrects Style/BlockDelimiters offenses when specifying' \
     'Layout/SpaceBeforeBlockBraces with `EnforcedStyle: no_space` together' do
    create_file('example.rb', <<~RUBY)
      foo {
        bar
      }
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/SpaceBeforeBlockBraces:
        EnforcedStyle: no_space
    YAML

    expect(cli.run([
                     '--autocorrect-all',
                     '--only',
                     'Style/BlockDelimiters,Layout/SpaceBeforeBlockBraces'
                   ])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo do
        bar
      end
    RUBY
  end

  it 'corrects HeredocArgumentClosingParenthesis offenses and ' \
     'ignores TrailingCommaInArguments offense' do
    create_file('example.rb', <<~RUBY)
      result = foo(
        # comment
        <<~SQL.squish
          SELECT * FROM bar
        SQL
      )
    RUBY
    create_file('.rubocop.yml', <<~YAML)
      Layout/HeredocArgumentClosingParenthesis:
        Enabled: true
      Style/TrailingCommaInArguments:
        Enabled: true
        EnforcedStyleForMultiline: comma
    YAML

    expect(cli.run(%w[--autocorrect-all])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      foo(
        # comment
        <<~SQL.squish)
          SELECT * FROM bar
        SQL
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/HeredocArgumentClosingParenthesis` and ' \
     '`Layout/MultilineMethodCallBraceLayout` with a HEREDOC followed by another hash pair' do
    create_file('example.rb', <<~RUBY)
      foo(
        bar: <<~SQL,
          SELECT * FROM baz
        SQL
        qux: 1
      )
    RUBY
    create_file('.rubocop.yml', <<~YAML)
      Layout/HeredocArgumentClosingParenthesis:
        Enabled: true
    YAML

    expect(
      cli.run(
        %w[--autocorrect-all --only
           Layout/HeredocArgumentClosingParenthesis,Layout/MultilineMethodCallBraceLayout]
      )
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(
        bar: <<~SQL,
          SELECT * FROM baz
        SQL
        qux: 1
      )
    RUBY
  end

  it 'corrects `Style/InverseMethods` offenses when specifying `IncludeSemanticChanges: false` of ' \
     '`Style/NonNilCheck` and `EnforcedStyle: comparison` of `Style/NilComparison`' do
    create_file('example.rb', <<~RUBY)
      # frozen_string_literal: true

      !(foo == nil)
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Style/NilComparison:
        Enabled: true
        EnforcedStyle: comparison # alternative config

      Style/NonNilCheck:
        Enabled: true
        IncludeSemanticChanges: false # default config
    YAML

    expect(cli.run([
                     '--autocorrect-all',
                     '--only',
                     'Style/InverseMethods,Style/NonNilCheck,Style/NilComparison'
                   ])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      foo != nil
    RUBY
  end

  it 'corrects `Lint/AmbiguousRange` offenses and accepts Style/RedundantParentheses' do
    create_file('example.rb', <<~RUBY)
      x...(y || z)
    RUBY
    expect(
      cli.run(['--autocorrect-all', '--only', 'Lint/AmbiguousRange,Style/RedundantParentheses'])
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      x...(y || z)
    RUBY
  end

  it 'corrects Lint/ParenthesesAsGroupedExpression offenses and ' \
     'accepts Style/RedundantParentheses' do
    create_file('example.rb', <<~RUBY)
      do_something (argument)
    RUBY
    expect(
      cli.run(
        [
          '--autocorrect',
          '--only', 'Lint/ParenthesesAsGroupedExpression,Style/RedundantParentheses'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something(argument)
    RUBY
  end

  it 'corrects `Lint/ParenthesesAsGroupedExpression` with `Style/RedundantParentheses` when nested parentheses hold multiple statements' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.3
    YAML
    create_file('example.rb', <<~RUBY)
      obj.do_something ((foo; bar))
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Lint/ParenthesesAsGroupedExpression,Style/RedundantParentheses']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      obj.do_something((foo; bar))
    RUBY
  end

  it 'keeps a grouped conditional argument valid when converting it to modifier form' do
    create_file('example.rb', <<~RUBY)
      do_something (if bar
        baz
      end)
    RUBY

    cops = 'Lint/ParenthesesAsGroupedExpression,Style/IfUnlessModifier'
    expect(cli.run(['-A', '--only', cops])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something((baz if bar))
    RUBY
  end

  %w[Lint/ParenthesesAsGroupedExpression Style/MethodCallWithArgsParentheses].each do |cop|
    it "keeps a grouped loop argument valid when correcting `Style/WhileUntilModifier` with `#{cop}`" do
      create_file('example.rb', <<~RUBY)
        obj.do_something (until bar
          baz
        end)
      RUBY

      expect(cli.run(['-A', '--only', "#{cop},Style/WhileUntilModifier"])).to eq(0)
      expect(File.read('example.rb')).to eq(<<~RUBY)
        obj.do_something((baz until bar))
      RUBY
    end
  end

  it 'corrects `Style/TernaryParentheses` offenses and accepts `Lint/ParenthesesAsGroupedExpression`' do
    create_file('example.rb', <<~RUBY)
      json.asdf (foo || bar) ? 1 : 2
    RUBY
    expect(
      cli.run(
        [
          '--autocorrect',
          '--only', 'Lint/ParenthesesAsGroupedExpression,Style/TernaryParentheses'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      json.asdf foo || bar ? 1 : 2
    RUBY
  end

  %i[
    consistent_relative_to_receiver
    special_for_inner_method_call
    special_for_inner_method_call_in_parentheses
  ].each do |style|
    it 'does not crash `Layout/ArgumentAlignment` and accepts `Layout/FirstArgumentIndentation` ' \
       'when specifying `EnforcedStyle: with_fixed_indentation` of `Layout/ArgumentAlignment` ' \
       "and `EnforcedStyle: #{style}` of `Layout/FirstArgumentIndentation`" do
      create_file('example.rb', <<~RUBY)
        # frozen_string_literal: true

        expect(response).to redirect_to(path(
          obj1,
          id: obj2.id
        ))
      RUBY

      create_file('.rubocop.yml', <<~YAML)
        Layout/ArgumentAlignment:
          EnforcedStyle: with_fixed_indentation
        Layout/FirstArgumentIndentation:
          EnforcedStyle: #{style} # Not `EnforcedStyle: consistent`.
      YAML

      expect(cli.run([
                       '--autocorrect',
                       '--only',
                       'Layout/ArgumentAlignment,Layout/FirstArgumentIndentation'
                     ])).to eq(0)
      expect($stderr.string).to eq('')
      expect(File.read('example.rb')).to eq(<<~RUBY)
        # frozen_string_literal: true

        expect(response).to redirect_to(path(
          obj1,
          id: obj2.id
        ))
      RUBY
    end
  end

  it 'registers an offense and corrects when using `Layout/ArgumentAlignment`, `Layout/FirstArgumentIndentation`, and `Layout/FirstMethodArgumentLineBreak` ' \
     'and specifying `EnforcedStyle: with_fixed_indentation` of `Layout/ArgumentAlignment` ' \
     'and `EnforcedStyle: consistent` of `Layout/FirstArgumentIndentation`' do
    create_file('example.rb', <<~RUBY)
      # frozen_string_literal: true

      it do
          expect(do_something).to eq([
          'foo',
          'bar'
        ])
      end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ArgumentAlignment:
        EnforcedStyle: with_fixed_indentation
      Layout/FirstArgumentIndentation:
        EnforcedStyle: consistent
      Layout/FirstMethodArgumentLineBreak:
        Enabled: true
    YAML

    expect(cli.run(['--autocorrect', '--only', %w[
      Layout/ArgumentAlignment Layout/FirstArgumentIndentation Layout/FirstMethodArgumentLineBreak
      Layout/IndentationWidth
    ].join(',')])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      it do
        expect(do_something).to eq(
          [
            'foo',
            'bar'
          ])
      end
    RUBY
  end

  it 'corrects without an infinite loop when using `Layout/ArgumentAlignment`, ' \
     '`Layout/ClosingParenthesisIndentation`, `Layout/FirstArgumentIndentation`, and ' \
     '`Layout/FirstMethodArgumentLineBreak` with `AllowMultilineFinalElement: true` ' \
     'and specifying `EnforcedStyle: with_fixed_indentation` of `Layout/ArgumentAlignment`' do
    create_file('example.rb', <<~RUBY)
      # frozen_string_literal: true

      expect(execute_request(
               "some_url",
        :request_method => "PATCH"
      )).to be_throttled
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ArgumentAlignment:
        EnforcedStyle: with_fixed_indentation
      Layout/FirstMethodArgumentLineBreak:
        Enabled: true
        AllowMultilineFinalElement: true
    YAML

    expect(cli.run(['--autocorrect', '--only', %w[
      Layout/ArgumentAlignment Layout/ClosingParenthesisIndentation
      Layout/FirstArgumentIndentation Layout/FirstMethodArgumentLineBreak
    ].join(',')])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      expect(execute_request(
        "some_url",
        :request_method => "PATCH"
      )).to be_throttled
    RUBY
  end

  it 'does not cause an infinite loop for `Layout/FirstArgumentIndentation` with `Layout/FirstMethodArgumentLineBreak` in a method call chain that begins its line' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/FirstMethodArgumentLineBreak:
        Enabled: true
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo.bar(
        baz(:qux).quux(corge,
                       grault).garply
      )
    RUBY

    status = cli.run(['--autocorrect-all', '--only', %w[
      Layout/ArgumentAlignment Layout/FirstArgumentIndentation Layout/FirstMethodArgumentLineBreak
    ].join(',')])

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo.bar(
        baz(:qux).quux(
          corge,
          grault).garply
      )
    RUBY
  end

  it 'does not cause an infinite loop for `Layout/FirstArgumentIndentation` with `Layout/ArgumentAlignment` when the first argument is a multiline hash without braces' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/ArgumentAlignment:
        EnforcedStyle: with_fixed_indentation
      Layout/FirstMethodArgumentLineBreak:
        Enabled: true
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo(
        bar(
      baz: 1,
      qux: 2
        )
      )
    RUBY

    status = cli.run(['--autocorrect-all', '--only', %w[
      Layout/ArgumentAlignment Layout/FirstArgumentIndentation Layout/FirstMethodArgumentLineBreak
    ].join(',')])

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo(
        bar(
          baz: 1,
          qux: 2
        )
      )
    RUBY
  end

  it 'does not cause an infinite loop for `Layout/FirstArgumentIndentation` with `Layout/ArgumentAlignment` and `Layout/HashAlignment` when the first argument is a hash starting with a keyword splat' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/ArgumentAlignment:
        EnforcedStyle: with_fixed_indentation
      Layout/FirstMethodArgumentLineBreak:
        Enabled: true
      Layout/HashAlignment:
        EnforcedColonStyle: table
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo(
        **bar,
      baz: 1,
      quux: 2
      )
    RUBY

    status = cli.run(['--autocorrect-all', '--only', %w[
      Layout/ArgumentAlignment Layout/FirstArgumentIndentation Layout/FirstMethodArgumentLineBreak
      Layout/HashAlignment
    ].join(',')])

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo(
        **bar,
        baz:  1,
        quux: 2
      )
    RUBY
  end

  it 'corrects when specifying `EnforcedStyle: with_fixed_indentation` of `Layout/ArgumentAlignment` and ' \
     '`EnforcedStyle: consistent` of `Layout/FirstArgumentIndentation`' do
    create_file('example.rb', <<~RUBY)
            # frozen_string_literal: true

            def do_even_more_stuff
            foo = begin
      do_stuff(
                      a: 1,
                               b: 2,
                               c: 3
                              )
                                    rescue StandardError
                             nil
      end
        foo
      end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ArgumentAlignment:
        EnforcedStyle: with_fixed_indentation
      Layout/FirstArgumentIndentation:
        EnforcedStyle: consistent
    YAML

    expect(cli.run(['--autocorrect'])).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      def do_even_more_stuff
        do_stuff(
          a: 1,
          b: 2,
          c: 3
        )
      rescue StandardError
        nil
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/ArgumentAlignment` with `EnforcedStyle: with_fixed_indentation` and `Layout/MultilineOperationIndentation`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/ArgumentAlignment:
        EnforcedStyle: with_fixed_indentation
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo << {
               a: 1
             } <<
             {
               b: 2,
               c: 3
             }
    RUBY

    status = cli.run(
      %w[--autocorrect-all --only Layout/ArgumentAlignment,Layout/MultilineOperationIndentation]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo << {
               a: 1
             } <<
        {
          b: 2,
          c: 3
        }
    RUBY
  end

  it 'corrects when specifying `EnforcedStyle: with_fixed_indentation` of `Layout/ArgumentAlignment` and ' \
     '`Layout/HashAlignment`' do
    create_file('example.rb', <<~RUBY)
      update(foo: bar,
          baz: boo,
          pony: party)

      self&.update(foo: bar,
          baz: boo,
          pony: party)

      foo
       .do_something(foo: bar,
                     baz: qux)

      do_something.(foo: bar, baz: qux,
                    quux: corge)

      do_something(
        arg, foo: bar,
          baz: qux
      )

      do_something(
        **opts, foo: bar,
          baz: qux
      )
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ArgumentAlignment:
        EnforcedStyle: with_fixed_indentation
    YAML

    expect(
      cli.run(['--autocorrect', '--only', 'Layout/ArgumentAlignment,Layout/HashAlignment'])
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      update(foo: bar,
        baz: boo,
        pony: party)

      self&.update(foo: bar,
        baz: boo,
        pony: party)

      foo
       .do_something(foo: bar,
         baz: qux)

      do_something.(foo: bar, baz: qux,
        quux: corge)

      do_something(
        arg, foo: bar,
        baz: qux
      )

      do_something(
        **opts, foo: bar,
        baz: qux
      )
    RUBY
  end

  it 'corrects when specifying `EnforcedStyle: with_first_argument` of `Layout/ArgumentAlignment` and ' \
     '`EnforcedColonStyle: separator` of `Layout/HashAlignment`' do
    create_file('example.rb', <<~RUBY)
      attr_reader_with_default componentList: ['all'],
                         componentFileFilter: { 'all' => nil },
                             componentOption: { 'all' => { run_postinstall: true } },
                             descriptionList: {}
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ArgumentAlignment:
        EnforcedStyle: with_first_argument
      Layout/HashAlignment:
        EnforcedColonStyle: separator
    YAML

    expect(
      cli.run(['--autocorrect', '--only', 'Layout/ArgumentAlignment,Layout/HashAlignment'])
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      attr_reader_with_default componentList: ['all'],
                         componentFileFilter: { 'all' => nil },
                             componentOption: { 'all' => { run_postinstall: true } },
                             descriptionList: {}
    RUBY
  end

  it 'corrects when specifying `EnforcedStyle: with_first_argument` of `Layout/ArgumentAlignment` and ' \
     '`EnforcedColonStyle: separator` of `Layout/HashAlignment` (`EnforcedColonStyle` is array)' do
    create_file('example.rb', <<~RUBY)
      attr_reader_with_default componentList: ['all'],
                         componentFileFilter: { 'all' => nil },
                             componentOption: { 'all' => { run_postinstall: true } },
                             descriptionList: {}
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ArgumentAlignment:
        EnforcedStyle: with_first_argument
      Layout/HashAlignment:
        AllowMultipleStyles: true
        EnforcedColonStyle:
          - separator
    YAML

    expect(
      cli.run(['--autocorrect', '--only', 'Layout/ArgumentAlignment,Layout/HashAlignment'])
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      attr_reader_with_default componentList: ['all'],
                         componentFileFilter: { 'all' => nil },
                             componentOption: { 'all' => { run_postinstall: true } },
                             descriptionList: {}
    RUBY
  end

  it 'corrects when specifying `EnforcedStyle: with_first_argument` of `Layout/ArgumentAlignment` and ' \
     '`EnforcedHashRocketStyle: separator` of `Layout/HashAlignment`' do
    create_file('example.rb', <<~RUBY)
      attr_reader_with_default :componentList => ['all'],
                         :componentFileFilter => { 'all' => nil },
                             :componentOption => { 'all' => { run_postinstall: true } },
                             :descriptionList => {}
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ArgumentAlignment:
        EnforcedStyle: with_first_argument
      Layout/HashAlignment:
        EnforcedHashRocketStyle: separator
    YAML

    expect(
      cli.run(['--autocorrect', '--only', 'Layout/ArgumentAlignment,Layout/HashAlignment'])
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      attr_reader_with_default :componentList => ['all'],
                         :componentFileFilter => { 'all' => nil },
                             :componentOption => { 'all' => { run_postinstall: true } },
                             :descriptionList => {}
    RUBY
  end

  it 'corrects when specifying `ForceEqualSignAlignment: true` of `Layout/ExtraSpacing` and ' \
     '`Layout/SpaceAroundOperators`' do
    create_file('example.rb', <<~RUBY)
      aaaa = b
      e << f
      g += h
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ExtraSpacing:
        ForceEqualSignAlignment: true
    YAML

    expect(
      cli.run(['--autocorrect', '--only', 'Layout/ExtraSpacing,Layout/SpaceAroundOperators'])
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      aaaa = b
      e << f
      g += h
    RUBY
  end

  it 'corrects when specifying `EnforcedStyle: with_fixed_indentation` of `Layout/ArgumentAlignment` and ' \
     '`EnforcedColonStyle: separator` of `Layout/HashAlignment`' do
    create_file('example.rb', <<~RUBY)
      validates :foo,
                bar: 1,
                bazqux: 2
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ArgumentAlignment:
        EnforcedStyle: with_fixed_indentation
      Layout/HashAlignment:
        EnforcedColonStyle: separator
    YAML

    expect(
      cli.run(['--autocorrect', '--only', 'Layout/ArgumentAlignment,Layout/HashAlignment'])
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      validates :foo,
                bar: 1,
             bazqux: 2
    RUBY
  end

  it 'corrects when specifying `AllowSafeAssignment: false` of `Style/ParenthesesAroundCondition` and ' \
     '`Lint/AssignmentInCondition`' do
    create_file('example.rb', <<~RUBY)
      if (a = b)
        c
      end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Style/ParenthesesAroundCondition:
        AllowSafeAssignment: false
    YAML

    expect(
      cli.run(
        ['--autocorrect', '--only', 'Style/ParenthesesAroundCondition,Lint/AssignmentInCondition']
      )
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      if (a = b)
        c
      end
    RUBY
  end

  it 'corrects long lines with a trailing-space split point when specifying `SplitStrings: true` of ' \
     '`Layout/LineLength` with `Layout/LineEndStringConcatenationIndentation` and ' \
     '`Style/StringLiterals`' do
    create_file('example.rb', <<~'RUBY')
      foo("aaaaaaaaaaaaaaaaaaaaaaaa#{b} cc dd " \
          "ee")
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 40
        SplitStrings: true
    YAML

    expect(
      cli.run(
        ['--autocorrect', '--only',
         'Layout/LineLength,Layout/LineEndStringConcatenationIndentation,Style/StringLiterals']
      )
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~'RUBY')
      foo("aaaaaaaaaaaaaaaaaaaaaaaa#{b} cc " \
          'dd ' \
          'ee')
    RUBY
  end

  it 'corrects when specifying `EnforcedStyle: with_fixed_indentation` of `Layout/ArgumentAlignment` and ' \
     '`Layout/HashAlignment` and `Layout/FirstHashElementIndentation`' do
    create_file('example.rb', <<~RUBY)
      do_something(
        {
            foo: 'bar',
            baz: 'qux'
        }
      )

      do_something(
            foo: 'bar',
            baz: 'qux'
      )
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ArgumentAlignment:
        EnforcedStyle: with_fixed_indentation
    YAML

    expect(
      cli.run(
        [
          '--autocorrect',
          '--only',
          'Layout/ArgumentAlignment,Layout/HashAlignment,Layout/FirstHashElementIndentation'
        ]
      )
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something(
        {
          foo: 'bar',
          baz: 'qux'
        }
      )

      do_something(
        foo: 'bar',
        baz: 'qux'
      )
    RUBY
  end

  it 'corrects when specifying `EnforcedStyle: with_fixed_indentation` of `Layout/ArgumentAlignment` and ' \
     '`EnforcedStyle: consistent` of `Layout/FirstArgumentIndentation` and ' \
     '`Layout/HashAlignment`' do
    create_file('example.rb', <<~RUBY)
      do_something(
         **params,
        key:,
        other_key: value,
      )
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.1

      Layout/ArgumentAlignment:
        EnforcedStyle: with_fixed_indentation
      Layout/FirstArgumentIndentation:
        EnforcedStyle: consistent
    YAML

    expect(
      cli.run(
        [
          '--autocorrect',
          '--only',
          'Layout/ArgumentAlignment,Layout/FirstArgumentIndentation,Layout/HashAlignment'
        ]
      )
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something(
        **params,
        key:,
        other_key: value,
      )
    RUBY
  end

  it 'corrects when specifying `EnforcedStyle: with_fixed_indentation` of `Layout/ArrayAlignment` and ' \
     '`Layout/FirstArrayElementIndentation`' do
    create_file('example.rb', <<~RUBY)
      puts([
        'foo',
        'bar'
      ])
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ArrayAlignment:
        EnforcedStyle: with_fixed_indentation
    YAML

    expect(
      cli.run(
        ['--autocorrect', '--only', 'Layout/ArrayAlignment,Layout/FirstArrayElementIndentation']
      )
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      puts([
        'foo',
        'bar'
      ])
    RUBY
  end

  it 'corrects the indentation of array elements when specifying `EnforcedStyle: with_fixed_indentation` of ' \
     '`Layout/ArrayAlignment` and `Layout/FirstArrayElementIndentation`' do
    create_file('example.rb', <<~RUBY)
      foo bar: [
            'foo',
            'bar'
      ],
      baz: 'baz'
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ArrayAlignment:
        EnforcedStyle: with_fixed_indentation
    YAML

    expect(
      cli.run(
        ['--autocorrect', '--only', 'Layout/ArrayAlignment,Layout/FirstArrayElementIndentation']
      )
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo bar: [
        'foo',
        'bar'
      ],
      baz: 'baz'
    RUBY
  end

  it 'corrects method parameters when specifying `EnforcedStyle: with_fixed_indentation` of ' \
     '`Layout/ParameterAlignment` and `EnforcedStyle: align_parentheses` of ' \
     '`Layout/FirstParameterIndentation`' do
    create_file('example.rb', <<~RUBY)
      def foo(
               a,
               bb
      )
      end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ParameterAlignment:
        EnforcedStyle: with_fixed_indentation
      Layout/FirstParameterIndentation:
        EnforcedStyle: align_parentheses
    YAML

    expect(
      cli.run(
        ['--autocorrect', '--only', 'Layout/ParameterAlignment,Layout/FirstParameterIndentation']
      )
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(
        a,
        bb
      )
      end
    RUBY
  end

  it 'corrects the indentation of array elements when specifying ' \
     '`EnforcedStyle: with_fixed_indentation` of `Layout/ArrayAlignment` and ' \
     '`EnforcedStyle: consistent` of `Layout/FirstArrayElementIndentation`' do
    create_file('example.rb', <<~RUBY)
      foo bar: [
            'foo',
            'bar'
      ],
      baz: 'baz'
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/ArrayAlignment:
        EnforcedStyle: with_fixed_indentation
      Layout/FirstArrayElementIndentation:
        EnforcedStyle: consistent
    YAML

    expect(
      cli.run(
        ['--autocorrect', '--only', 'Layout/ArrayAlignment,Layout/FirstArrayElementIndentation']
      )
    ).to eq(0)
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo bar: [
        'foo',
        'bar'
      ],
      baz: 'baz'
    RUBY
  end

  it 'does not crash Lint/SafeNavigationWithEmpty and accepts Style/SafeNavigation ' \
     'when checking `foo&.empty?` in a conditional' do
    create_file('example.rb', <<~RUBY)
      do_something if ENV['VERSION'] && ENV['VERSION'].empty?
    RUBY
    expect(
      cli.run(
        [
          '--autocorrect',
          '--only', 'Lint/SafeNavigationWithEmpty,Style/SafeNavigation'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      do_something if ENV['VERSION'] && ENV['VERSION'].empty?
    RUBY
  end

  it 'does not crash when using Lint/SafeNavigationWithEmpty and Layout/EmptyLinesAroundBlockBody' do
    create_file('example.rb', <<~RUBY)
      FactoryBot.define do
        factory :model do
          name { 'value' }

          private { value }
        end
      end
    RUBY

    expect(
      cli.run(
        [
          '--autocorrect',
          '--only', 'Layout/EmptyLinesAroundAccessModifier,Layout/EmptyLinesAroundBlockBody'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      FactoryBot.define do
        factory :model do
          name { 'value' }

          private { value }
        end
      end
    RUBY
  end

  it 'corrects closing brace placement when last element has a trailing comma before an EOL comment' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      # frozen_string_literal: true

      CONFIG = {
        allowlist: { 'a' => true, # EOL A
                     'b' => true, # EOL B
        },
        blocklist: { 'c' => true }
      }.freeze

      my_hash = {
        'something'  => { :toto => ['titi'],
                        },
        'other'      => { :clone => 'yes',
                          :pp => ['no'],
                          :qq => 'yolo', # Alright this is valid
                        },
        'dry'        => { :ploup => ['plip'] },
      }
      puts my_hash
    RUBY

    status = cli.run(%w[--autocorrect])
    expect(source_file.read).to eq(<<~RUBY)
      # frozen_string_literal: true

      CONFIG = {
        allowlist: { 'a' => true, # EOL A
                     'b' => true }, # EOL B
        blocklist: { 'c' => true }
      }.freeze

      my_hash = {
        'something' => { toto: ['titi'] },
        'other' => { clone: 'yes',
                     pp: ['no'],
                     qq: 'yolo' }, # Alright this is valid
        'dry' => { ploup: ['plip'] }
      }
      puts my_hash
    RUBY
    expect(status).to eq(0)
  end

  it 'corrects an omitted hash value with `Style/MutableConstant` and `Style/HashSyntax` (`EnforcedShorthandSyntax: never`)' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.4
      Style/MutableConstant:
        EnforcedStyle: strict
        Recursive: true
      Style/HashSyntax:
        EnforcedShorthandSyntax: never
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      FOO = { bar:, baz: 1 }.freeze
    RUBY

    status = cli.run(['--autocorrect-all', '--only', 'Style/MutableConstant,Style/HashSyntax'])

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      FOO = { bar: (bar).freeze, baz: 1 }.freeze
    RUBY
  end

  it 'corrects `Recursive: true` of `Style/MutableConstant` with TrailingCommaIn(Array|Hash)Literal' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MutableConstant:
        Recursive: true
      Style/TrailingCommaInArrayLiteral:
        EnforcedStyleForMultiline: consistent_comma
      Style/TrailingCommaInHashLiteral:
        EnforcedStyleForMultiline: consistent_comma
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      FOO = [
        %w[a
           b]
      ].freeze
      BAR = {
        baz: %w[a
                b]
      }.freeze
    RUBY

    status = cli.run(
      [
        '--autocorrect-all', '--only',
        'Style/MutableConstant,Style/TrailingCommaInArrayLiteral,Style/TrailingCommaInHashLiteral'
      ]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      FOO = [
        %w[a
           b].freeze,
      ].freeze
      BAR = {
        baz: %w[a
                b].freeze,
      }.freeze
    RUBY
  end

  it 'corrects `Recursive: true` of `Style/MutableConstant` with `Style/HashAsLastArrayItem` (`EnforcedStyle: no_braces`)' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MutableConstant:
        Recursive: true
      Style/HashAsLastArrayItem:
        EnforcedStyle: no_braces
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      FOO = [bar, {baz: []}]
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Style/MutableConstant,Style/HashAsLastArrayItem']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      FOO = [bar, { baz: [].freeze }.freeze].freeze
    RUBY
  end

  it 'corrects `Recursive: true` of `Style/MutableConstant` with `Style/HashAsLastArrayItem` (`EnforcedStyle: braces`)' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MutableConstant:
        Recursive: true
      Style/HashAsLastArrayItem:
        EnforcedStyle: braces
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      FOO = [bar, baz: []]
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Style/MutableConstant,Style/HashAsLastArrayItem']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      FOO = [bar, {baz: [].freeze}.freeze].freeze
    RUBY
  end

  it 'corrects TrailingCommaIn(Array|Hash)Literal and Multiline(Array|Hash)BraceLayout offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArrayLiteral:
        EnforcedStyleForMultiline: consistent_comma
      Style/TrailingCommaInHashLiteral:
        EnforcedStyleForMultiline: consistent_comma
    YAML

    source_file = Pathname('example.rb')
    source = <<~RUBY
      [ 1,
        2
      ].to_s

      { foo: 1,
        bar: 2
      }.to_s
    RUBY
    create_file(source_file, source)

    status = cli.run(
      [
        '--autocorrect-all',
        '--only',
        [
          'Style/TrailingCommaInArrayLiteral',
          'Style/TrailingCommaInHashLiteral',
          'Layout/MultilineArrayBraceLayout',
          'Layout/MultilineHashBraceLayout'
        ].join(',')
      ]
    )
    expect(status).to eq(0)

    corrected = <<~RUBY
      [ 1,
        2,].to_s

      { foo: 1,
        bar: 2,}.to_s
    RUBY
    expect(source_file.read).to eq(corrected)
  end

  it 'corrects Layout/RedundantLineBreak and Layout/SingleLineBlockChain offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/RedundantLineBreak:
        Enabled: true
      Layout/SingleLineBlockChain:
        Enabled: true
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      example.select { |item| item.cond? && other }.join('-')
    RUBY

    expect(cli.run(['--autocorrect-all'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      # frozen_string_literal: true

      example.select { |item| item.cond? && other }
             .join('-')
    RUBY
  end

  it 'corrects `Layout/RedundantLineBreak` and `Style/SingleLineMethods` offenses' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 2.7
      Layout/RedundantLineBreak:
        Enabled: true
      Layout/SingleLineMethods:
        Enabled: true
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      x def self.y; z end
    RUBY

    expect(cli.run(['-a', '--only', 'Layout/RedundantLineBreak,Style/SingleLineMethods'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      x def self.y;#{' '}
          z#{' '}
        end
    RUBY
  end

  it 'corrects `Layout/RedundantLineBreak` with `Layout/LineLength` when expressions that each fit on a single line share a line' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 35
      Layout/RedundantLineBreak:
        Enabled: true
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      do_something(foo(a,
                       b) => bar(c,
                                 d))
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/LineLength,Layout/RedundantLineBreak'])).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      do_something(foo(a, b) => bar(c,
                                 d))
    RUBY
  end

  it 'does not cause an infinite loop for `Layout/RedundantLineBreak` with `Layout/ExtraSpacing` and `Layout/LineLength`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/ExtraSpacing:
        ForceEqualSignAlignment: true
      Layout/LineLength:
        Max: 40
      Layout/RedundantLineBreak:
        Enabled: true
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo ? something = [
        bar, baz
      ] : x = y
    RUBY

    status = cli.run(
      ['-A', '--only', 'Layout/ExtraSpacing,Layout/LineLength,Layout/RedundantLineBreak']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo ? something = [
        bar, baz
      ] : x           = y
    RUBY
  end

  it 'does not cause an infinite loop for `Layout/ExtraSpacing` with `Layout/RedundantLineBreak` and `Layout/LineLength` when aligning blocks joined into single lines' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/ExtraSpacing:
        ForceEqualSignAlignment: true
      Layout/RedundantLineBreak:
        Enabled: true
        InspectBlocks: true
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo do
        bar do
          obj.foobar('aaaaaaaaaaaaaaaaaaaa') do |value|
            hash[:aaaaaaaaa]  = do_something('aaaaaaaaaaaaaaaaaaa', value)
          end
          obj.foobar('aaaaaaaaaaa', 'aaaaaaaaaaaa', 'aaaaaaaaaaaaaaaaaa') do |value| hash[:cccc] = value end
          obj.foobar('aaaaaaaaaaaaaaaaaaaaa') do |value|
            hash[:bbbbbbbbbb] = do_something('aaaaaaaaaaaaaaaaaaaa', value)
          end
        end
      end
    RUBY

    status = cli.run(
      [
        '-A', '--only',
        'Layout/BlockAlignment,Layout/BlockEndNewline,Layout/ExtraSpacing,' \
        'Layout/IndentationWidth,Layout/LineLength,Layout/RedundantLineBreak'
      ]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo do
        bar do
          obj.foobar('aaaaaaaaaaaaaaaaaaaa') do |value| hash[:aaaaaaaaa]  = do_something('aaaaaaaaaaaaaaaaaaa', value) end
          obj.foobar('aaaaaaaaaaa', 'aaaaaaaaaaaa', 'aaaaaaaaaaaaaaaaaa') do |value| hash[:cccc] = value end
          obj.foobar('aaaaaaaaaaaaaaaaaaaaa') do |value| hash[:bbbbbbbbbb] = do_something('aaaaaaaaaaaaaaaaaaaa', value) end
        end
      end
    RUBY
  end

  it 'corrects `Layout/DotPosition` and `Layout/SingleLineBlockChain` offenses' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      example.select { |item| item.cond? }.
              join('-')
    RUBY

    expect(cli.run(['-a', '--only', 'Layout/DotPosition,Layout/SingleLineBlockChain'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      example.select { |item| item.cond? }
              .join('-')
    RUBY
  end

  it 'corrects `Layout/DotPosition` and `Style/RedundantSelf` offenses' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      var = self.
        do_something
    RUBY

    expect(cli.run(['-a', '--only', 'Layout/DotPosition,Style/RedundantSelf'])).to eq(0)

    expect(source_file.read).to eq("var = \n  do_something\n")
  end

  it 'corrects `Lint/RedundantStringCoercion` and `Style/RedundantSelf` offenses for `self.to_s` in an interpolation' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~'RUBY')
      def message
        "got: #{self.to_s}"
      end
    RUBY

    expect(cli.run(['-a', '--only', 'Lint/RedundantStringCoercion,Style/RedundantSelf'])).to eq(0)

    expect(source_file.read).to eq(<<~'RUBY')
      def message
        "got: #{self}"
      end
    RUBY
  end

  it 'corrects `Layout/DotPosition` with `EnforcedStyle: trailing` and `Style/MapToHash` offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/DotPosition:
        EnforcedStyle: trailing
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo.map { |k, v| [k, v] }
        .to_h
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/DotPosition,Style/MapToHash'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      foo.to_h { |k, v| [k, v] }
    RUBY
  end

  it 'corrects `Layout/DotPosition` with `EnforcedStyle: trailing` and `Style/HashLookupMethod` offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/DotPosition:
        EnforcedStyle: trailing
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo
        .fetch(bar)
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/DotPosition,Style/HashLookupMethod'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      foo[bar]
    RUBY
  end

  it 'corrects `Layout/DotPosition` with `EnforcedStyle: trailing` and `Style/RedundantSort` offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/DotPosition:
        EnforcedStyle: trailing
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo.sort
        .first
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/DotPosition,Style/RedundantSort'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      foo.min
    RUBY
  end

  it 'corrects `Style/RedundantSort` with an accessor kept on its own line and trailing comma cops' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: comma
      Style/TrailingCommaInArrayLiteral:
        EnforcedStyleForMultiline: comma
      Style/TrailingCommaInHashLiteral:
        EnforcedStyleForMultiline: comma
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo(
        obj.sort # comment
          .first
      )
      [
        obj.sort # comment
          .first
      ]
      {
        key: obj.sort # comment
          .first
      }
    RUBY

    expect(
      cli.run(
        [
          '-A', '--only',
          'Style/RedundantSort,Style/TrailingCommaInArguments,' \
          'Style/TrailingCommaInArrayLiteral,Style/TrailingCommaInHashLiteral'
        ]
      )
    ).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      foo(
        obj.min, # comment
      #{trailing_whitespace * 4}
      )
      [
        obj.min, # comment
      #{trailing_whitespace * 4}
      ]
      {
        key: obj.min, # comment
      #{trailing_whitespace * 4}
      }
    RUBY
  end

  it 'corrects `Style/RedundantSort` with an accessor kept on its own line and a trailing comma to remove' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      [
        obj.sort # comment
          .first,
      ]
    RUBY

    expect(
      cli.run(['-A', '--only', 'Style/RedundantSort,Style/TrailingCommaInArrayLiteral'])
    ).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      [
        obj.min # comment
      #{trailing_whitespace * 4}
      ]
    RUBY
  end

  it 'corrects `Layout/DotPosition` with `EnforcedStyle: trailing` and `Style/RedundantSort` offenses with a comment' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/DotPosition:
        EnforcedStyle: trailing
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      x = foo.sort # comment
        .first
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/DotPosition,Style/RedundantSort'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      x = foo.min # comment
      #{'  '}
    RUBY
  end

  it 'corrects `Layout/DotPosition` with `EnforcedStyle: leading` and `Style/SafeNavigation` offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/DotPosition:
        EnforcedStyle: leading
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo.
        bar if foo
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/DotPosition,Style/SafeNavigation'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      foo
        &.bar
    RUBY
  end

  it 'corrects `Layout/DotPosition` with `EnforcedStyle: trailing` and `Style/RedundantFreeze` offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/DotPosition:
        EnforcedStyle: trailing
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      FOO = 1
        .freeze
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/DotPosition,Style/RedundantFreeze'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      FOO = 1
    RUBY
  end

  it 'corrects `Layout/DotPosition` and `Lint/RedundantDirGlobSort` offenses with a comment after a trailing dot' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.0
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      Dir.glob(pattern). # comment
        sort.
        each { |file| file }
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/DotPosition,Lint/RedundantDirGlobSort'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      Dir.glob(pattern) # comment
        .each { |file| file }
    RUBY
  end

  it 'corrects `Layout/HeredocArgumentClosingParenthesis` with `Layout/MultilineMethodCallBraceLayout`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/HeredocArgumentClosingParenthesis:
        Enabled: true
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      do_something(<<~TEXT, 1
        foo
      TEXT
      )
    RUBY

    expect(
      cli.run(
        [
          '-A', '--only',
          'Layout/HeredocArgumentClosingParenthesis,Layout/MultilineMethodCallBraceLayout'
        ]
      )
    ).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      do_something(<<~TEXT, 1)
        foo
      TEXT
    RUBY
  end

  it 'does not correct Style/IfUnlessModifier offense disabled by a comment directive and ' \
     'does not fire Lint/RedundantCopDisableDirective offense even though that directive ' \
     'would make the modifier form too long' do
    create_file('.rubocop.yml', <<~YAML)
      Style/FrozenStringLiteralComment:
        Enabled: false
    YAML

    source_file = Pathname('example.rb')
    source = <<~RUBY
      if i > 1 # rubocop:disable Style/IfUnlessModifier
        raise '_______________________________________________________________________'
      end
    RUBY
    create_file(source_file, source)

    status = cli.run(['--autocorrect-all'])
    expect(status).to eq(0)
    expect(source_file.read).to eq(source)
  end

  it 'corrects indentation for a begin/rescue/else/ensure/end block properly' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def my_func
        puts 'do something outside block'
        begin
        puts 'do something error prone'
        rescue SomeException, SomeOther
         puts 'wrongly indented error handling'
        rescue StandardError
         puts 'another wrongly indented error handling'
        else
           puts 'wrongly indented normal case handling'
        ensure
            puts 'wrongly indented common handling'
        end
      end
    RUBY

    status = cli.run(
      [
        '--autocorrect',
        '--only',
        'Layout/IndentationWidth,Layout/RescueEnsureAlignment,Layout/ElseAlignment'
      ]
    )
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      def my_func
        puts 'do something outside block'
        begin
          puts 'do something error prone'
        rescue SomeException, SomeOther
          puts 'wrongly indented error handling'
        rescue StandardError
          puts 'another wrongly indented error handling'
        else
          puts 'wrongly indented normal case handling'
        ensure
          puts 'wrongly indented common handling'
        end
      end
    RUBY
  end

  it 'consistently quotes symbol keys in a hash using `Lint/SymbolConversion` ' \
     'with `EnforcedStyle: consistent` and `Style/QuotedSymbols`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      {
        a: 1,
        b: 2,
        'c-d': 3
      }
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Lint/SymbolConversion:
        EnforcedStyle: consistent
      Style/QuotedSymbols:
        EnforcedStyle: double_quotes
    YAML

    status = cli.run(['--autocorrect', '--only', 'Lint/SymbolConversion,Style/QuotedSymbols'])
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      {
        "a": 1,
        "b": 2,
        "c-d": 3
      }
    RUBY
  end

  it 'corrects `Style/SendWithLiteralMethodName` and `Layout/MultilineMethodArgumentLineBreaks` for a call without parentheses' do
    create_file('.rubocop.yml', <<~YAML)
      Style/SendWithLiteralMethodName:
        AllowSend: false
      Layout/MultilineMethodArgumentLineBreaks:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      obj.send :do_something, foo,
        bar
    RUBY

    expect(
      cli.run(
        ['-A', '--only', 'Style/SendWithLiteralMethodName,Layout/MultilineMethodArgumentLineBreaks']
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      obj.do_something foo,
        bar
    RUBY
  end

  it 'corrects `Style/FileWrite` with a heredoc argument followed by code and line break cops' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/MultilineArrayLineBreaks:
        Enabled: true
      Layout/MultilineMethodArgumentLineBreaks:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      foo(File.open(filename, 'w') do |f|
        f.write(<<~EOS)
          content
        EOS
      end, bar)
      [File.open(filename, 'w') do |f|
        f.write(<<~EOS)
          content
        EOS
      end, bar]
    RUBY

    expect(
      cli.run(
        [
          '-A', '--only',
          'Layout/MultilineArrayLineBreaks,Layout/MultilineMethodArgumentLineBreaks,Style/FileWrite'
        ]
      )
    ).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo(File.write(filename, <<~EOS),#{trailing_whitespace}
          content
        EOS
      bar)
      [File.write(filename, <<~EOS),#{trailing_whitespace}
          content
        EOS
      bar]
    RUBY
  end

  it 'corrects `Style/FileWrite` with a heredoc argument followed by a semicolon and `Style/Semicolon`' do
    create_file('example.rb', <<~RUBY)
      x = File.open(filename, 'w') do |f|
        f.write(<<~EOS)
          content
        EOS
      end; foo(x)
    RUBY

    expect(cli.run(['-A', '--only', 'Style/FileWrite,Style/Semicolon'])).to eq(1)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      x = File.write(filename, <<~EOS); foo(x)
          content
        EOS
    RUBY
  end

  it 'avoids adding extra spaces when both `Style/Semicolon` and `Style/SingleLineMethods`' \
     'both apply' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def foo(a) x(1); y(2); z(3); end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Style/Semicolon:
        AllowAsExpressionSeparator: false
    YAML

    status = cli.run(
      %w[--autocorrect --only] << %w[
        Semicolon SingleLineMethods TrailingBodyOnMethodDefinition
        DefEndAlignment TrailingWhitespace IndentationConsistency
      ].join(',')
    )
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      def foo(a)
        x(1)
        y(2)
        z(3)
      end
    RUBY
  end

  it 'does not double the closing parenthesis when `Style/Semicolon` and `Style/SuperWithArgsParentheses` both add parentheses' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        TargetRubyVersion: 3.1
      Style/SuperWithArgsParentheses:
        Enabled: true
    YAML
    create_file('example.rb', <<~RUBY)
      def foo(bar:)
        super bar:;
        baz
      end
    RUBY

    expect(cli.run(['-A', '--only', 'Style/Semicolon,Style/SuperWithArgsParentheses'])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~RUBY)
      def foo(bar:)
        super(bar:)
        baz
      end
    RUBY
  end

  it 'properly corrects when `Style/SoleNestedConditional` and one of ' \
     '`Style/NegatedIf` or `Style/NegatedUnless` detect offenses' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      if !foo?
        if bar?
          do_something
        end
      end

      unless !foo?
        if bar?
          do_something
        end
      end
    RUBY

    status = cli.run(
      %w[--autocorrect --only] << %w[
        NegatedIf NegatedUnless SoleNestedConditional
      ].join(',')
    )
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      if !foo? && bar?
          do_something
        end

      if !!foo? && bar?
          do_something
        end
    RUBY
  end

  it 'corrects properly when both `Style/MapToHash` and `Style/HashTransformKeys`' \
     'or `Style/HashTransformValues` registers' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      { foo: :bar }.map { |k, v| [k.to_s, v] }.to_h
      { foo: :bar }.map { |k, v| [k, v.to_s] }.to_h
    RUBY

    status = cli.run(
      %w[--autocorrect-all --only] << %w[
        Style/MapToHash Style/HashTransformKeys Style/HashTransformValues
      ].join(',')
    )
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      { foo: :bar }.transform_keys { |k| k.to_s }
      { foo: :bar }.transform_values { |v| v.to_s }
    RUBY
  end

  it 'corrects `Style/ConcatArrayLiterals` and `Style/MethodCallWithArgsParentheses` with `EnforcedStyle: omit_parentheses` offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      obj.concat([
        foo,
        bar
      ])
    RUBY

    status = cli.run(
      ['-A', '--only', 'Style/ConcatArrayLiterals,Style/MethodCallWithArgsParentheses']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      obj.push \\
        foo,
        bar

    RUBY
  end

  it 'corrects `Style/ConcatArrayLiterals` and `Style/TrailingCommaInArguments` with `EnforcedStyleForMultiline: diff_comma` offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArguments:
        EnforcedStyleForMultiline: diff_comma
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      obj.concat(
        [
          foo
        ]
      )
    RUBY

    status = cli.run(['-A', '--only', 'Style/ConcatArrayLiterals,Style/TrailingCommaInArguments'])

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      obj.push(
       #{trailing_whitespace}
          foo,
       #{trailing_whitespace}
      )
    RUBY
  end

  it 'does not double the comma between arrays when correcting a concat call' do
    create_file('.rubocop.yml', <<~YAML)
      Style/TrailingCommaInArrayLiteral:
        EnforcedStyleForMultiline: comma
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      arr.concat([
        a
      ], [b])
    RUBY

    cops = 'Style/ConcatArrayLiterals,Style/TrailingCommaInArrayLiteral'
    expect(cli.run(['-A', '--only', cops])).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      arr.push(
        a, b)
    RUBY
    expect(cli.run(['--only', cops])).to eq(0)
  end

  it 'corrects `Style/MapToHash` and `Layout/SingleLineBlockChain` offenses' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      obj.map { |i| foo(i) }.to_h
         .bar
    RUBY

    expect(cli.run(['-A', '--only', 'Style/MapToHash,Layout/SingleLineBlockChain'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      obj.to_h { |i| foo(i) }
         .bar
    RUBY
  end

  it 'corrects `Style/RedundantFilterChain` and `Layout/SingleLineBlockChain` offenses' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo(arr.select { |x| x > 1 }.empty?, bar)
    RUBY

    expect(
      cli.run(['-A', '--only', 'Style/RedundantFilterChain,Layout/SingleLineBlockChain'])
    ).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      foo(arr.none? { |x| x > 1 }, bar)
    RUBY
  end

  it 'corrects `EnforcedStyle: comparison` of `Style/NilComparison` and `Layout/SingleLineBlockChain` offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Style/NilComparison:
        EnforcedStyle: comparison
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      obj.find { |i| foo(i) }.nil?
    RUBY

    expect(cli.run(['-A', '--only', 'Style/NilComparison,Layout/SingleLineBlockChain'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      obj.find { |i| foo(i) } == nil
    RUBY
  end

  it 'corrects `Layout/SingleLineBlockChain` with `EnforcedStyle: right_coerce` of `Style/FloatDivision`' do
    create_file('.rubocop.yml', <<~YAML)
      Style/FloatDivision:
        EnforcedStyle: right_coerce
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      obj.count { |i| foo(i) }.to_f / bar
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/SingleLineBlockChain,Style/FloatDivision'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      obj.count { |i| foo(i) } / bar.to_f
    RUBY
  end

  it 'corrects `Layout/SingleLineBlockChain` with `Style/RedundantSort`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      x = obj.sort { |a, b| a <=> b }.first if foo
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/SingleLineBlockChain,Style/RedundantSort'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      x = obj.min { |a, b| a <=> b } if foo
    RUBY
  end

  it 'corrects `Layout/SingleLineBlockChain` with `Style/MapToSet`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo(obj.map { |x| x.do_something }.to_set, bar)
      obj.map { |x| x.do_something }.to_set | bar
    RUBY

    expect(cli.run(['-A', '--only', 'Layout/SingleLineBlockChain,Style/MapToSet'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      foo(obj.to_set { |x| x.do_something }, bar)
      obj.to_set { |x| x.do_something } | bar
    RUBY
  end

  it 'corrects `Layout/SingleLineBlockChain` with `Style/CollectionQuerying`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo(obj.count { |x| x.do_something }.positive?, bar)
      obj.count { |x| x.do_something }.positive? if baz
    RUBY

    expect(
      cli.run(['-A', '--only', 'Layout/SingleLineBlockChain,Style/CollectionQuerying'])
    ).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      foo(obj.any? { |x| x.do_something }, bar)
      obj.any? { |x| x.do_something } if baz
    RUBY
  end

  it 'corrects `Layout/SingleLineBlockChain` with `Style/HashTransformKeys`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo(obj.to_h.map { |k, v| [k.to_sym, v] }.to_h, bar)
    RUBY

    expect(
      cli.run(['-A', '--only', 'Layout/SingleLineBlockChain,Style/HashTransformKeys'])
    ).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      foo(obj.to_h.transform_keys { |k| k.to_sym }, bar)
    RUBY
  end

  it 'corrects `Layout/SingleLineBlockChain` with `Style/HashTransformValues`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo(obj.to_h.map { |k, v| [k, v.to_s] }.to_h, bar)
    RUBY

    expect(
      cli.run(['-A', '--only', 'Layout/SingleLineBlockChain,Style/HashTransformValues'])
    ).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      foo(obj.to_h.transform_values { |v| v.to_s }, bar)
    RUBY
  end

  it 'corrects `Style/BlockDelimiters` with `EnforcedStyle: braces_for_chaining` and `Style/RedundantBegin` offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Style/BlockDelimiters:
        EnforcedStyle: braces_for_chaining
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo.map do |v|
        begin
          v.call
        rescue StandardError
          baz
        end
      end.compact
    RUBY

    expect(cli.run(['-A', '--only', 'Style/BlockDelimiters,Style/RedundantBegin'])).to eq(0)

    expect(source_file.read).to eq(<<~RUBY)
      foo.map { |v|
        begin
          v.call
        rescue StandardError
          baz
        end
      }.compact
    RUBY
  end

  it 'corrects `Style/BlockDelimiters` with `EnforcedStyle: always_braces` and `Style/RescueStandardError` offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Style/BlockDelimiters:
        EnforcedStyle: always_braces
    YAML
    create_file('example.rb', <<~RUBY)
      foo do
      rescue
      end
    RUBY

    expect(cli.run(['-A', '--only', 'Style/BlockDelimiters,Style/RescueStandardError'])).to eq(0)

    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo {
      begin
      rescue StandardError
      end
      }
    RUBY
  end

  it 'does not crash when using `Layout/CaseIndentation` and `Layout/ElseAlignment`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      case thing
      when 3 then 1
      when 2 then 2
      else 3 end

      case thing
      when 3 then 1
      when 2 then 2 end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/BeginEndAlignment:
        EnforcedStyleAlignWith: start_of_line
        AutoCorrect: always

      Layout/CaseIndentation:
        EnforcedStyle: end
    YAML

    status = cli.run(
      %w[--autocorrect-all -d --only] << %w[
        Layout/CaseIndentation Layout/ElseAlignment
      ].join(',')
    )
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      case thing
      when 3 then 1
      when 2 then 2
      else 3 end

      case thing
      when 3 then 1
      when 2 then 2 end
    RUBY
  end

  it 'breaks line at the beginning of trailing class/module body without removing a semicolon in the body' \
     'when using `Style/TrailingBodyOnClass` and `Style/TrailingBodyOnModule`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class Foo def bar; end
      end
      class Foo bar
        a; b
      end

      module Foo def bar; end
      end
      module Foo bar
        a; b
      end
    RUBY

    status = cli.run(
      %w[--autocorrect --only] << %w[
        Style/TrailingBodyOnClass Style/TrailingBodyOnModule
      ].join(',')
    )
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      class Foo#{trailing_whitespace}
        def bar; end
      end
      class Foo#{trailing_whitespace}
        bar
        a; b
      end

      module Foo#{trailing_whitespace}
        def bar; end
      end
      module Foo#{trailing_whitespace}
        bar
        a; b
      end
    RUBY
  end

  it 'corrects `Naming/RescuedExceptionsVariableName` and `, `Style/RescueStandardError`' \
     'and `Lint/OverwriteByRescue` offenses' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      begin
        something
      rescue => StandardError
      end
    RUBY

    status = cli.run(
      %w[--autocorrect-all --only] << %w[
        Naming/RescuedExceptionsVariableName
        Style/RescueStandardError
        Lint/ConstantOverwrittenInRescue
      ].join(',')
    )
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      begin
        something
      rescue StandardError
      end
    RUBY
  end

  it 'indents the elements of a hash in hash based on the parent hash key ' \
     'when the parent hash is a method argument and has following other sibling pairs' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      desc 'Returns your public timeline.' do
        headers XAuthToken: {
          required: true,
          description: 'Validates your identity'
        },
                XOptionalHeader: {
                  required: false,
                  description: 'Not really needed'
                }
      end
      func x: [
        :a,
             :b
      ],
           y: [
        :c,
             :d
      ]
    RUBY

    status = cli.run(
      %w[--autocorrect --only] << %w[
        Layout/FirstHashElementIndentation
        Layout/FirstArrayElementIndentation
        Layout/HashAlignment
        Layout/ArrayAlignment
      ].join(',')
    )
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      desc 'Returns your public timeline.' do
        headers XAuthToken: {
                  required: true,
                  description: 'Validates your identity'
                },
                XOptionalHeader: {
                  required: false,
                  description: 'Not really needed'
                }
      end
      func x: [
             :a,
             :b
           ],
           y: [
             :c,
             :d
           ]
    RUBY
  end

  it 'properly autocorrects when `Style/TernaryParentheses` requires parentheses ' \
     'that `Style/RedundantParentheses` would otherwise remove' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo ? bar : baz
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Style/TernaryParentheses:
        EnforcedStyle: require_parentheses
      Style/RedundantParentheses:
        Enabled: true
    YAML

    status = cli.run(
      %w[--autocorrect-all --only] << %w[
        Style/TernaryParentheses
        Style/RedundantParentheses
      ].join(',')
    )
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      (foo) ? bar : baz
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/EmptyLinesAroundExceptionHandlingKeywords` and `Layout/EmptyLinesAroundBlockBody` with `EnforcedStyle: empty_lines`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundBlockBody:
        EnforcedStyle: empty_lines
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      do_something do
        foo
      rescue
      end
    RUBY

    status = cli.run(
      %w[--autocorrect-all --only
         Layout/EmptyLinesAroundExceptionHandlingKeywords,Layout/EmptyLinesAroundBlockBody]
    )
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      do_something do

        foo
      rescue

      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/EmptyLinesAroundExceptionHandlingKeywords` and `Layout/EmptyLinesAroundBlockBody` with `rescue` at the block body beginning' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundBlockBody:
        EnforcedStyle: empty_lines
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      do_something do
      rescue
        foo
      end
    RUBY

    status = cli.run(
      %w[
        --autocorrect-all --only
        Layout/EmptyLinesAroundExceptionHandlingKeywords,Layout/EmptyLinesAroundBlockBody
      ]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      do_something do

      rescue
        foo

      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/EmptyLinesAroundBlockBody` and `Layout/SpaceInsideBlockBraces` when the block arguments are on the line after `{`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundBlockBody:
        EnforcedStyle: empty_lines
      Layout/SpaceInsideBlockBraces:
        SpaceBeforeBlockParameters: false
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo {
      |bar| do_something }
    RUBY

    status = cli.run(
      %w[--autocorrect-all --only Layout/EmptyLinesAroundBlockBody,Layout/SpaceInsideBlockBraces]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo {|bar| do_something }
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/EmptyLineAfterMultilineCondition` and `Layout/EmptyLinesAroundArguments`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      case x
      when foo,
           bar then do_something(argument,
                                 other_argument)
      end
    RUBY

    status = cli.run(
      %w[--autocorrect-all --only
         Layout/EmptyLineAfterMultilineCondition,Layout/EmptyLinesAroundArguments]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      case x
      when foo,
           bar then do_something(argument,
                                 other_argument)
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/EmptyLineAfterMultilineCondition` and `Layout/EmptyLinesAroundBlockBody` when a statement follows the condition on the same line' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo do
        do_something if multiline &&
                        condition; do_something_else
      end
    RUBY

    status = cli.run(
      [
        '--autocorrect-all', '--only',
        'Layout/EmptyLineAfterMultilineCondition,Layout/EmptyLinesAroundBlockBody'
      ]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo do
        do_something if multiline &&
                        condition; do_something_else
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/EmptyLineAfterMultilineCondition` and `Layout/EmptyLinesAroundExceptionHandlingKeywords`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def foo
        do_something if multiline &&
                        condition
      rescue
        handle_error
      end
    RUBY

    status = cli.run(
      %w[
        --autocorrect-all
        --only
        Layout/EmptyLineAfterMultilineCondition,Layout/EmptyLinesAroundExceptionHandlingKeywords
      ]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      def foo
        do_something if multiline &&
                        condition
      rescue
        handle_error
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/SpaceInsideBlockBraces` with `EnforcedStyle: no_space` and `Layout/SpaceBeforeComment`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/SpaceInsideBlockBraces:
        EnforcedStyle: no_space
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo { # comment
        bar
      }
    RUBY

    status = cli.run(
      %w[--autocorrect-all --only Layout/SpaceInsideBlockBraces,Layout/SpaceBeforeComment]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo { # comment
        bar
      }
    RUBY
  end

  it 'does not cause an infinite loop error for `Style/MultilineTernaryOperator`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      do_something(arg
                     .foo ? bar : baz)
    RUBY

    status = cli.run(%w[--autocorrect-all --only Style/MultilineTernaryOperator])
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      do_something(arg
                     .foo ? bar : baz)
    RUBY
  end

  it 'respects `Lint/ConstantResolution` over `Style/RedundantConstantBase` when enabling`Lint/ConstantResolution`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      ::RSpec.configure do |config|
      end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Lint/ConstantResolution:
        Enabled: true
    YAML

    status = cli.run(
      %w[--autocorrect-all --only Lint/ConstantResolution,Style/RedundantConstantBase]
    )
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      ::RSpec.configure do |config|
      end
    RUBY
  end

  it 'respects `Style/RedundantConstantBase` over `Lint/ConstantResolution` when disabling`Lint/ConstantResolution`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      ::RSpec.configure do |config|
      end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Lint/ConstantResolution:
        Enabled: false
    YAML

    status = cli.run(
      %w[--autocorrect-all --only Lint/ConstantResolution,Style/RedundantConstantBase]
    )
    expect(status).to eq(1)
    expect(source_file.read).to eq(<<~RUBY)
      RSpec.configure do |config|
      end
    RUBY
  end

  it 'corrects `Lint/UselessAssignment` offenses when variables are assigned with chained assignment and unreferenced' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def some_method
        foo = bar = do_something
      end
    RUBY
    status = cli.run(%w[--autocorrect-all --only Lint/UselessAssignment])
    expect($stdout.string).to eq(<<~RESULT)
      Inspecting 1 file
      W

      Offenses:

      example.rb:2:3: W: [Corrected] Lint/UselessAssignment: Useless assignment to variable - bar.
        bar = do_something
        ^^^
      example.rb:2:3: W: [Corrected] Lint/UselessAssignment: Useless assignment to variable - foo.
        foo = bar = do_something
        ^^^

      1 file inspected, 2 offenses detected, 2 offenses corrected
    RESULT
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      def some_method
        do_something
      end
    RUBY
  end

  it 'corrects `Lint/ImplicitStringConcatenation` with `Lint/TripleQuotes` offenses' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      """string"""
    RUBY
    status = cli.run(%w[--autocorrect --only Lint/ImplicitStringConcatenation,Lint/TripleQuotes])
    expect($stdout.string).to eq(<<~RESULT)
      Inspecting 1 file
      W

      Offenses:

      example.rb:1:1: W: [Corrected] Lint/ImplicitStringConcatenation: Combine "" and "string" into a single string literal, rather than using implicit string concatenation.
      """string"""
      ^^^^^^^^^^
      example.rb:1:1: W: [Corrected] Lint/TripleQuotes: Delimiting a string with multiple quotes has no effect, use a single quote instead.
      """string"""
      ^^^^^^^^^^^^
      example.rb:1:3: W: [Corrected] Lint/ImplicitStringConcatenation: Combine "string" and "" into a single string literal, rather than using implicit string concatenation.
      """string"""
        ^^^^^^^^^^

      1 file inspected, 3 offenses detected, 3 offenses corrected
    RESULT
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      "string"
    RUBY
  end

  it 'corrects `Lint/ImplicitStringConcatenation` with `Lint/TripleQuotes` offenses for an empty string' do
    create_file('example.rb', <<~RUBY)
      foo("""""", bar)
    RUBY

    expect(
      cli.run(%w[--autocorrect --only Lint/ImplicitStringConcatenation,Lint/TripleQuotes])
    ).to eq(0)

    expect(File.read('example.rb')).to eq(<<~RUBY)
      foo("", bar)
    RUBY
  end

  context '`Style/AccessModifierDeclarations` offenses with multiple groupable access modifiers' do
    it 'corrects multiple methods' do
      source_file = Pathname('example.rb')
      create_file(source_file, <<~RUBY)
        class Test
          private def foo; end
          private def bar; end
          def baz; end
        end
      RUBY
      status = cli.run(%w[--autocorrect-all --only Style/AccessModifierDeclarations])
      expect($stdout.string).to eq(<<~RESULT)
        Inspecting 1 file
        C

        Offenses:

        example.rb:2:3: C: [Corrected] Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private def foo; end
          ^^^^^^^
        example.rb:3:3: C: [Corrected] Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private def bar; end
          ^^^^^^^

        1 file inspected, 2 offenses detected, 2 offenses corrected
      RESULT
      expect(status).to eq(0)
      expect(source_file.read).to eq(<<~RUBY)
        class Test
          def baz; end
        private

        def foo; end

        def bar; end
        end
      RUBY
    end

    it 'corrects when the first is a symbol list' do
      source_file = Pathname('example.rb')
      create_file(source_file, <<~RUBY)
        class Test
          private :bar, :baz
          private def foo; end
          def quux; end
        end
      RUBY
      status = cli.run(%w[--autocorrect-all --only Style/AccessModifierDeclarations])
      expect($stdout.string).to eq(<<~RESULT)
        Inspecting 1 file
        C

        Offenses:

        example.rb:3:3: C: [Corrected] Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private def foo; end
          ^^^^^^^

        1 file inspected, 1 offense detected, 1 offense corrected
      RESULT
      expect(status).to eq(0)
      expect(source_file.read).to eq(<<~RUBY)
        class Test
          private :bar, :baz
          def quux; end
        private

        def foo; end
        end
      RUBY
    end

    it 'corrects when the first is an attr list' do
      source_file = Pathname('example.rb')
      create_file(source_file, <<~RUBY)
        class Test
          private attr_reader :bar, :baz
          private def foo; end
          def quux; end
        end
      RUBY
      status = cli.run(%w[--autocorrect-all --only Style/AccessModifierDeclarations])
      expect($stdout.string).to eq(<<~RESULT)
        Inspecting 1 file
        C

        Offenses:

        example.rb:3:3: C: [Corrected] Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private def foo; end
          ^^^^^^^

        1 file inspected, 1 offense detected, 1 offense corrected
      RESULT
      expect(status).to eq(0)
      expect(source_file.read).to eq(<<~RUBY)
        class Test
          private attr_reader :bar, :baz
          def quux; end
        private

        def foo; end
        end
      RUBY
    end

    it 'corrects when the second is a symbol list' do
      source_file = Pathname('example.rb')
      create_file(source_file, <<~RUBY)
        class Test
          private def foo; end
          private :bar, :baz
          def quux; end
        end
      RUBY
      status = cli.run(%w[--autocorrect-all --only Style/AccessModifierDeclarations])
      expect($stdout.string).to eq(<<~RESULT)
        Inspecting 1 file
        C

        Offenses:

        example.rb:2:3: C: [Corrected] Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private def foo; end
          ^^^^^^^

        1 file inspected, 1 offense detected, 1 offense corrected
      RESULT
      expect(status).to eq(0)
      expect(source_file.read).to eq(<<~RUBY)
        class Test
          private :bar, :baz
          def quux; end
        private

        def foo; end
        end
      RUBY
    end

    it 'corrects when the second is an attr list' do
      source_file = Pathname('example.rb')
      create_file(source_file, <<~RUBY)
        class Test
          private def foo; end
          private attr_reader :bar, :baz
          def quux; end
        end
      RUBY
      status = cli.run(%w[--autocorrect-all --only Style/AccessModifierDeclarations])
      expect($stdout.string).to eq(<<~RESULT)
        Inspecting 1 file
        C

        Offenses:

        example.rb:2:3: C: [Corrected] Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private def foo; end
          ^^^^^^^

        1 file inspected, 1 offense detected, 1 offense corrected
      RESULT
      expect(status).to eq(0)
      expect(source_file.read).to eq(<<~RUBY)
        class Test
          private attr_reader :bar, :baz
          def quux; end
        private

        def foo; end
        end
      RUBY
    end

    it 'corrects when the first is a symbol list and `AllowModifiersOnSymbols` is false' do
      source_file = Pathname('example.rb')
      create_file('.rubocop.yml', <<~YAML)
        Style/AccessModifierDeclarations:
          AllowModifiersOnSymbols: false
      YAML
      create_file(source_file, <<~RUBY)
        class Test
          private :bar, :baz
          private def foo; end
          def quux; end
        end
      RUBY
      status = cli.run(%w[--autocorrect-all --only Style/AccessModifierDeclarations])
      expect($stdout.string).to eq(<<~RESULT)
        Inspecting 1 file
        C

        Offenses:

        example.rb:2:3: C: Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private :bar, :baz
          ^^^^^^^
        example.rb:3:3: C: [Corrected] Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private def foo; end
          ^^^^^^^

        1 file inspected, 2 offenses detected, 1 offense corrected
      RESULT
      expect(status).to eq(1)
      expect(source_file.read).to eq(<<~RUBY)
        class Test
          private :bar, :baz
          def quux; end
        private

        def foo; end
        end
      RUBY
    end

    it 'corrects a symbol list with defined methods and `AllowModifiersOnSymbols` is false' do
      source_file = Pathname('example.rb')
      create_file('.rubocop.yml', <<~YAML)
        Style/AccessModifierDeclarations:
          AllowModifiersOnSymbols: false
      YAML
      create_file(source_file, <<~RUBY)
        class Test
          private def foo; end
          private :bar, :baz
          def bar; end
          def baz; end
          def quux; end
        end
      RUBY
      status = cli.run(%w[--autocorrect-all --only Style/AccessModifierDeclarations])
      expect($stdout.string).to eq(<<~RESULT)
        Inspecting 1 file
        C

        Offenses:

        example.rb:2:3: C: [Corrected] Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private def foo; end
          ^^^^^^^
        example.rb:3:3: C: [Corrected] Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private :bar, :baz
          ^^^^^^^

        1 file inspected, 2 offenses detected, 2 offenses corrected
      RESULT
      expect(status).to eq(0)
      expect(source_file.read).to eq(<<~RUBY)
        class Test
          def quux; end
        private

        def foo; end

        def bar; end
        def baz; end
        end
      RUBY
    end

    it 'corrects when the first is an attr list and `AllowModifiersOnAttrs` is false' do
      source_file = Pathname('example.rb')
      create_file('.rubocop.yml', <<~YAML)
        Style/AccessModifierDeclarations:
          AllowModifiersOnAttrs: false
      YAML
      create_file(source_file, <<~RUBY)
        class Test
          private attr_reader :bar, :baz
          private def foo; end
          def quux; end
        end
      RUBY
      status = cli.run(%w[--autocorrect-all --only Style/AccessModifierDeclarations])
      expect($stdout.string).to eq(<<~RESULT)
        Inspecting 1 file
        C

        Offenses:

        example.rb:2:3: C: [Corrected] Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private attr_reader :bar, :baz
          ^^^^^^^
        example.rb:3:3: C: [Corrected] Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private def foo; end
          ^^^^^^^

        1 file inspected, 2 offenses detected, 2 offenses corrected
      RESULT
      expect(status).to eq(0)
      expect(source_file.read).to eq(<<~RUBY)
        class Test
          def quux; end
        private

        attr_reader :bar, :baz

        def foo; end
        end
      RUBY
    end

    it 'corrects a mix of symbols and attrs when both are disallowed' do
      source_file = Pathname('example.rb')
      create_file('.rubocop.yml', <<~YAML)
        Style/AccessModifierDeclarations:
          AllowModifiersOnAttrs: false
          AllowModifiersOnSymbols: false
      YAML
      create_file(source_file, <<~RUBY)
        class Test
          private :foo, :bar
          private attr_reader :baz, :quux
          def corge; end
        end
      RUBY
      status = cli.run(%w[--autocorrect-all --only Style/AccessModifierDeclarations])
      expect($stdout.string).to eq(<<~RESULT)
        Inspecting 1 file
        C

        Offenses:

        example.rb:2:3: C: Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private :foo, :bar
          ^^^^^^^
        example.rb:3:3: C: [Corrected] Style/AccessModifierDeclarations: private should not be inlined in method definitions.
          private attr_reader :baz, :quux
          ^^^^^^^

        1 file inspected, 2 offenses detected, 1 offense corrected
      RESULT
      expect(status).to eq(1)
      expect(source_file.read).to eq(<<~RUBY)
        class Test
          private :foo, :bar
          def corge; end
        private

        attr_reader :baz, :quux
        end
      RUBY
    end
  end

  it 'corrects `Layout/EndAlignment` when `end` is not aligned with beginning of a singleton class definition ' \
     'and EnforcedStyleAlignWith is set to `keyword` style' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class << self
        end
      puts 1; class << self
        end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/EndAlignment:
        EnforcedStyleAlignWith: keyword
    YAML

    status = cli.run(%w[--autocorrect --only Layout/EndAlignment])
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      class << self
      end
      puts 1; class << self
              end
    RUBY
  end

  it 'corrects `Layout/EndAlignment` when `end` is not aligned with beginning of a singleton class definition ' \
     'and EnforcedStyleAlignWith is set to `variable` style' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class << self
        end
      puts 1; class << self
        end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/EndAlignment:
        EnforcedStyleAlignWith: variable
    YAML

    status = cli.run(%w[--autocorrect --only Layout/EndAlignment])
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      class << self
      end
      puts 1; class << self
              end
    RUBY
  end

  it 'corrects `Layout/EndAlignment` when `end` is not aligned with beginning of a singleton class assignment ' \
     'and EnforcedStyleAlignWith is set to `variable` style' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def thing
        @thing ||= class << Object.new
          end
      end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/EndAlignment:
        EnforcedStyleAlignWith: variable
    YAML

    status = cli.run(%w[--autocorrect --only Layout/EndAlignment])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      def thing
        @thing ||= class << Object.new
        end
      end
    RUBY
  end

  it 'corrects `Layout/EndAlignment` when `end` is not aligned with start of line ' \
     'and EnforcedStyleAlignWith is set to `start_of_line` style' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class << self
        end
      puts 1; class << self
        end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/EndAlignment:
        EnforcedStyleAlignWith: start_of_line
    YAML

    status = cli.run(%w[--autocorrect --only Layout/EndAlignment])
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      class << self
      end
      puts 1; class << self
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/RedundantLineBreak` and `Style/SingleLineDoEndBlock`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      a do
        b
      end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/RedundantLineBreak:
        Enabled: true
        InspectBlocks: true

      Style/SingleLineDoEndBlock:
        Enabled: true
    YAML

    status = cli.run(%w[--autocorrect])
    expect(status).to eq(1)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      a { b }
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/SpaceAroundKeyword` and ' \
     '`Layout/SpaceBeforeBlockBraces` with `EnforcedStyle: no_space` for a `super` with a block' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def each
        super {|x| yield x.foo }
      end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/SpaceBeforeBlockBraces:
        EnforcedStyle: no_space
    YAML

    status = cli.run(
      ['--autocorrect', '--only', 'Layout/SpaceAroundKeyword,Layout/SpaceBeforeBlockBraces']
    )
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      def each
        super{|x| yield x.foo }
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/ExtraSpacing` with `ForceEqualSignAlignment: true` and ' \
     '`Layout/SpaceAroundOperators` when an assignment follows one behind a comparison' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/ExtraSpacing:
        ForceEqualSignAlignment: true
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def recently_walked?(transition)
        transitions = self
        if target && target != name && (target_transition = detect { |t| t.name == target })
          transitions = transitions[index(target_transition) + 1..]
        end
      end
    RUBY

    status = cli.run(%w[--autocorrect-all --only Layout/ExtraSpacing,Layout/SpaceAroundOperators])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      def recently_walked?(transition)
        transitions = self
        if target && target != name && (target_transition = detect { |t| t.name == target })
          transitions = transitions[index(target_transition) + 1..]
        end
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Style/MissingElse` and `Style/GuardClause` ' \
     'when the guard clause does not fit on a single line' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def type=(type)
        if defined?(@type) && type != @type
          raise ArgumentError, "incompatible type \#{type.inspect} (already set to \#{@type.inspect})"
        end

        @type = type
      end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Style/EmptyElse:
        EnforcedStyle: empty
      Style/MissingElse:
        Enabled: true
        EnforcedStyle: if
    YAML

    status = cli.run(
      ['--autocorrect-all', '--only',
       'Style/GuardClause,Style/MissingElse,Style/EmptyElse,Layout/LineLength']
    )
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      def type=(type)
        if defined?(@type) && type != @type
          raise ArgumentError, "incompatible type \#{type.inspect} (already set to \#{@type.inspect})"
        end

        @type = type
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/HashAlignment` with `EnforcedHashRocketStyle: separator` ' \
     'and `Layout/SpaceAroundOperators` when a key is too wide to right-align' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      request(
        'Action'                   => a,
        'RoleName'                 => b,
        'AssumeRolePolicyDocument' => c
      )
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/HashAlignment:
        EnforcedHashRocketStyle: separator
    YAML

    status = cli.run(
      ['--autocorrect', '--only', 'Layout/HashAlignment,Layout/SpaceAroundOperators']
    )
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      request(
        'Action'                   => a,
      'RoleName'                   => b,
        'AssumeRolePolicyDocument' => c
      )
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/SpaceInsideBlockBraces` and ' \
     '`Layout/BlockAlignment` when the block is a leading-dot chain' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/BlockAlignment:
        EnforcedStyleAlignWith: start_of_block
      Layout/SpaceInsideBlockBraces:
        EnforcedStyle: no_space
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      a
        .c {
      d
      }
    RUBY

    status = cli.run(['--autocorrect-all', '--only',
                      'Layout/BlockAlignment,Layout/SpaceInsideBlockBraces'])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      a
        .c {
      d
        }
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/SpaceInsideBlockBraces` and `Layout/BlockAlignment` when both correct the indentation of the closing brace' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/BlockAlignment:
        EnforcedStyleAlignWith: start_of_block
      Layout/SpaceInsideBlockBraces:
        EnforcedStyle: no_space
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo
         .bar {
        baz
       }
    RUBY

    status = cli.run(
      ['--autocorrect-all', '--only', 'Layout/BlockAlignment,Layout/SpaceInsideBlockBraces']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo
         .bar {
        baz
         }
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/EmptyLinesAroundBlockBody` and `Layout/BlockAlignment`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundBlockBody:
        EnforcedStyle: empty_lines
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      # frozen_string_literal: true

      outer do
        inner do
          baz
      end
      end
    RUBY

    status = cli.run(%w[--autocorrect-all])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      # frozen_string_literal: true

      outer do

        inner do

          baz

        end

      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/EmptyLinesAroundClassBody` and `Layout/EndAlignment`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundClassBody:
        EnforcedStyle: empty_lines
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      # frozen_string_literal: true

      module Outer
        # Doc.
        class Foo
          baz
      end
      end
    RUBY

    status = cli.run(%w[--autocorrect-all])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      # frozen_string_literal: true

      module Outer
        # Doc.
        class Foo

          baz

        end
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/IndentationConsistency` and `Layout/IndentationWidth`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/IndentationConsistency:
        EnforcedStyle: indented_internal_methods

      Layout/IndentationWidth:
        Width: 2
        EnforcedStyleAlignWith: start_of_line
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class Test
        def foo
        end

        private

        def example
          Model
            .some_scope
            .find_each do |record|
            record.do_something
            record.do_something_else
          end
        end
      end
    RUBY

    status = cli.run(%w[--autocorrect-all])
    expect(status).to eq(1)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      # frozen_string_literal: true

      class Test
        def foo; end

        private

          def example
            Model
              .some_scope
              .find_each do |record|
              record.do_something
              record.do_something_else
            end
          end
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/IndentationConsistency` and `Layout/IndentationWidth` ' \
     'with EnforcedStyleAlignWith: relative_to_receiver' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/IndentationConsistency:
        EnforcedStyle: indented_internal_methods

      Layout/IndentationWidth:
        Width: 2
        EnforcedStyleAlignWith: relative_to_receiver
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      class Test
        def foo
        end

        private

        def example
          Model
            .some_scope
            .find_each do |record|
            record.do_something
            record.do_something_else
          end
        end
      end
    RUBY

    status = cli.run(%w[--autocorrect-all])
    expect(status).to eq(1)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      # frozen_string_literal: true

      class Test
        def foo; end

        private

          def example
            Model
              .some_scope
              .find_each do |record|
                record.do_something
                record.do_something_else
            end
          end
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/IndentationConsistency` and `Layout/IndentationWidth` disabled on the first member line' do
    create_file('.rubocop.yml', <<~YAML)
      Style/ModuleFunction:
        EnforcedStyle: extend_self
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      module Foo
      module_function # rubocop:disable Layout/IndentationWidth

        def bar
        end
      end
    RUBY

    status = cli.run(
      %w[--autocorrect-all --only] << %w[
        Layout/IndentationConsistency
        Layout/IndentationWidth
        Style/ModuleFunction
      ].join(',')
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      module Foo
        extend self # rubocop:disable Layout/IndentationWidth

        def bar
        end
      end
    RUBY
  end

  it 'does not trigger `Style/SingleArgumentDig` when `Style/DigChain` is enabled and will correct' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      x.dig('foo').dig('bar')
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Style/SingleArgumentDig:
        Enabled: true

      Style/DigChain:
        Enabled: true
    YAML

    status = cli.run(%w[--only Style/SingleArgumentDig,Style/DigChain --autocorrect-all])
    expect(status).to eq(0)
    expect($stdout.string).to eq(<<~RESULT)
      Inspecting 1 file
      C

      Offenses:

      example.rb:1:3: C: [Corrected] Style/DigChain: Use dig('foo', 'bar') instead of chaining.
      x.dig('foo').dig('bar')
        ^^^^^^^^^^^^^^^^^^^^^

      1 file inspected, 1 offense detected, 1 offense corrected
    RESULT
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      x.dig('foo', 'bar')
    RUBY
  end

  it 'does not change the number of spaces when autocorrecting a combination of `Layout/LineEndStringConcatenationIndentation`' \
     'and `Style/StringLiterals` with newlines' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~'RUBY', retain_line_terminators: RuboCop::Platform.windows?)
      "    0:  4\n" \
      "    8: 12\n" \
      "   16: 20"
    RUBY

    status = cli.run(%w[
                       --autocorrect-all
                       --only Layout/LineContinuationLeadingSpace,Style/StringLiterals
                     ])
    expect(status).to eq(0)
    expect($stdout.string).to eq(<<~'RESULT')
      Inspecting 1 file
      C

      Offenses:

      example.rb:2:2: C: [Corrected] Layout/LineContinuationLeadingSpace: Move leading spaces to the end of the previous line.
      "    8: 12\n" \
       ^^^^
      example.rb:3:1: C: [Corrected] Style/StringLiterals: Prefer single-quoted strings when you don't need string interpolation or special symbols.
      "   16: 20"
      ^^^^^^^^^^^
      example.rb:3:2: C: [Corrected] Layout/LineContinuationLeadingSpace: Move leading spaces to the end of the previous line.
      "   16: 20"
       ^^^

      1 file inspected, 3 offenses detected, 3 offenses corrected
    RESULT
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~'RUBY')
      "    0:  4\n    " \
      "8: 12\n   " \
      '16: 20'
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/LineLength` and `Layout/LineContinuationLeadingSpace` when the limit falls inside a run of spaces' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 40
        SplitStrings: true
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      'aaaaaaaaaa bbbbbbbbbbbbbbbbbbbbbb          '
    RUBY

    status = cli.run(
      %w[
        --autocorrect-all
        --only Layout/LineLength,Layout/LineContinuationLeadingSpace
      ]
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      'aaaaaaaaaa ' \\
      'bbbbbbbbbbbbbbbbbbbbbb          '
    RUBY
  end

  it 'corrects `Style/RedundantRegexpEscape` with `Style/RegexpLiteral` changing the delimiters' do
    create_file('example.rb', <<~'RUBY')
      RE = /a([^\}]*)<\/b/
    RUBY
    expect(cli.run([
                     '--autocorrect-all',
                     '--only', 'Style/RedundantRegexpEscape,Style/RegexpLiteral'
                   ])).to eq(0)
    expect(File.read('example.rb')).to eq(<<~'RUBY')
      RE = /a([^}]*)<\/b/
    RUBY
  end

  it 'handles `Lint/LiteralInInterpolation`, `Lint/ArrayLiteralInRegexp`, `Style/RedundantRegexpCharacterClass`' \
     'and `Style/RedundantRegexpEscape` together' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~'RUBY')
      /#{%w[$ | ^ -]}/
      /#{%w[a]}/
    RUBY

    cops = %w[
      Lint/LiteralInInterpolation
      Lint/ArrayLiteralInRegexp
      Style/RedundantRegexpCharacterClass
      Style/RedundantRegexpEscape
    ]

    status = cli.run(%W[--autocorrect-all --only #{cops.join(',')}])
    expect(status).to eq(0)
    expect($stdout.string).to eq(<<~'RESULT')
      Inspecting 1 file
      W

      Offenses:

      example.rb:1:2: W: [Corrected] Lint/ArrayLiteralInRegexp: Use a character class instead of interpolating an array in a regexp.
      /#{%w[$ | ^ -]}/
       ^^^^^^^^^^^^^^
      example.rb:1:3: C: [Corrected] Style/RedundantRegexpEscape: Redundant escape inside regexp literal
      /[\$\|\^\-]/
        ^^
      example.rb:1:5: C: [Corrected] Style/RedundantRegexpEscape: Redundant escape inside regexp literal
      /[\$\|\^\-]/
          ^^
      example.rb:1:9: C: [Corrected] Style/RedundantRegexpEscape: Redundant escape inside regexp literal
      /[\$\|\^\-]/
              ^^
      example.rb:2:2: W: [Corrected] Lint/ArrayLiteralInRegexp: Use a character class instead of interpolating an array in a regexp.
      /#{%w[a]}/
       ^^^^^^^^
      example.rb:2:2: C: [Corrected] Style/RedundantRegexpCharacterClass: Redundant single-element character class, [a] can be replaced with a.
      /[a]/
       ^^^

      1 file inspected, 6 offenses detected, 6 offenses corrected
    RESULT
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~'RUBY')
      /[$|\^-]/
      /a/
    RUBY
  end

  it 'handles `Layout/EmptyLinesAroundAccessModifier` and `Layout/EmptyLinesAroundBlockBody` with `EnforcedStyle: no_empty_lines`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      block do
        def foo
        end

        private
      end
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/EmptyLinesAroundAccessModifier:
        EnforcedStyle: around

      Layout/EmptyLinesAroundBlockBody:
        EnforcedStyle: no_empty_lines
    YAML

    status = cli.run(%w[--autocorrect-all --only
                        Layout/EmptyLinesAroundAccessModifier,Layout/EmptyLinesAroundBlockBody])
    expect(status).to eq(1)
    expect($stdout.string).to eq(<<~RESULT)
      Inspecting 1 file
      C

      Offenses:

      example.rb:5:3: C: Layout/EmptyLinesAroundAccessModifier: Keep a blank line before and after private.
        private
        ^^^^^^^

      1 file inspected, 1 offense detected
    RESULT
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      block do
        def foo
        end

        private
      end
    RUBY
  end

  it 'does not create an infinite loop between `Layout/SpaceAroundOperators` and `Layout/HashAlignment` when `EnforcedHashRocketStyle`' \
     'is an array containing `table`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      {
        "one"   => 1,
        "two"   => {
        },
        "three" => {
        },
        "four"  => {
        }
      }
    RUBY

    create_file('.rubocop.yml', <<~YAML)
      Layout/SpaceAroundOperators:
        AllowForAlignment: true

      Layout/HashAlignment:
        EnforcedHashRocketStyle:
          - table
          - key
    YAML

    status = cli.run(%w[--autocorrect-all --only Layout/SpaceAroundOperators,Layout/HashAlignment])
    expect(status).to eq(0)
    expect($stdout.string).to eq(<<~RESULT)
      Inspecting 1 file
      .

      1 file inspected, no offenses detected
    RESULT
    expect($stderr.string).to eq('')
  end

  it 'registers an offense and corrects for `Style/RedundantRegexpEscape` when `NewCops: enable`' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        NewCops: enable
      Style/FrozenStringLiteralComment:
        Enabled: false
    YAML
    source = <<~'RUBY'
      /[\.-]/
    RUBY
    create_file('example.rb', source)
    expect(cli.run(['--autocorrect-all'])).to eq(0)
    expect($stdout.string).to eq(<<~'RESULT')
      Inspecting 1 file
      C

      Offenses:

      example.rb:1:3: C: [Corrected] Style/RedundantRegexpEscape: Redundant escape inside regexp literal
      /[\.-]/
        ^^

      1 file inspected, 1 offense detected, 1 offense corrected
    RESULT
    expect($stderr.string).to eq('')
    expect(File.read('example.rb')).to eq(<<~RUBY)
      /[.-]/
    RUBY
  end

  it 'does not cause infinite loop with Layout/IndentationWidth when autocorrecting mixed tabs and spaces in blocks' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/IndentationStyle:
        EnforcedStyle: tabs
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<-RUBY.gsub(/^    /, ''))
    class SomeClient
    \t conversation_request.get_messages(session_id, time_before).map do |message|
     \t\t\t\tConversationMessagesResponse.new message
          end
    end
    RUBY

    status = cli.run(['--autocorrect-all'])
    expect(status).to eq(1)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<-RUBY.gsub(/^    /, ''))
    # frozen_string_literal: true

    class SomeClient
    \tconversation_request.get_messages(session_id, time_before).map do |message|
    \t\tConversationMessagesResponse.new message
    \tend
    end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/BlockAlignment` and `Layout/IndentationStyle` with tabs' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/IndentationStyle:
        EnforcedStyle: tabs
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<-RUBY.gsub(/^    /, ''))
    class Foo
    \tdef bar
    \t\tapp.files.unshift(list.reject do |file|
    \t\t\tfile.match(exclude)
     end)
    \tend
    end
    RUBY

    status = cli.run(['--autocorrect-all', '--only',
                      'Layout/BlockAlignment,Layout/IndentationStyle'])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<-RUBY.gsub(/^    /, ''))
    class Foo
    \tdef bar
    \t\tapp.files.unshift(list.reject do |file|
    \t\t\tfile.match(exclude)
    \t\tend)
    \tend
    end
    RUBY
  end

  it 'does not cause infinite loop with Layout/DefEndAlignment when autocorrecting mixed tabs and spaces' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/IndentationStyle:
        EnforcedStyle: tabs
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<-RUBY.gsub(/^    /, ''))
    class MyClass
    \tdef my_method
    \t\tdo_something
    end
    end
    RUBY

    status = cli.run(['--autocorrect-all'])
    expect(status).to eq(1)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<-RUBY.gsub(/^    /, ''))
    # frozen_string_literal: true

    class MyClass
    \tdef my_method
    \t\tdo_something
    \tend
    end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/RescueEnsureAlignment` and `Layout/IndentationStyle` with tabs' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/IndentationStyle:
        EnforcedStyle: tabs
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<-RUBY.gsub(/^    /, ''))
    class Foo
    \tdef bar
    \t\tif x
    \t\t\tvalue = begin
    \t\t\t\tbaz
       rescue
    \t\t\t\tqux
    \t\t\tend
    \t\tend
    \tend
    end
    RUBY

    status = cli.run(['--autocorrect-all', '--only',
                      'Layout/RescueEnsureAlignment,Layout/IndentationStyle'])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<-RUBY.gsub(/^    /, ''))
    class Foo
    \tdef bar
    \t\tif x
    \t\t\tvalue = begin
    \t\t\t\tbaz
    \t\t\trescue
    \t\t\t\tqux
    \t\t\tend
    \t\tend
    \tend
    end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/CaseIndentation` and `Layout/IndentationStyle` with tabs' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/IndentationStyle:
        EnforcedStyle: tabs
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      a = case b
      when c
        d
      end
    RUBY

    status = cli.run(['--autocorrect-all', '--only',
                      'Layout/CaseIndentation,Layout/IndentationStyle'])
    expect(status).to eq(1)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<-RUBY.gsub(/^    /, ''))
    a = case b
    when c
    \td
    end
    RUBY
  end

  it 'does not autocorrect or loop with Layout/ArrayAlignment when tab indentation is enforced' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/IndentationStyle:
        EnforcedStyle: tabs
    YAML

    source = <<-RUBY.gsub(/^    /, '')
    foo = [1,
    \t2]
    RUBY
    source_file = Pathname('example.rb')
    create_file(source_file, source)

    status = cli.run(['--autocorrect-all', '--only', 'Layout/ArrayAlignment'])
    expect(status).to eq(1)
    expect($stderr.string).to eq('')

    # Aligning to an arbitrary column cannot be expressed with tabs, so the offense is reported
    # but left uncorrected instead of looping endlessly.
    expect(source_file.read).to eq(source)
  end

  it 'does not cause an infinite loop for Layout/LineLength with SplitStrings' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Enabled: true
        Max: 30
        SplitStrings: true
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      _const = '000000000000000 0000000000000000000000000000 000000000000000000000000000'
    RUBY

    status = cli.run(['--autocorrect-all'])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      # frozen_string_literal: true

      _const = '000000000000000 ' \\
      '00000000000000000000000000' \\
      '00 ' \\
      '000000000000000000000000000'
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/LineLength` with `SplitStrings: true` and ' \
     '`Layout/LineEndStringConcatenationIndentation` when a string starts with an interpolation' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 40
        SplitStrings: true
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~'RUBY')
      foo(Regexp.new("^#{aaaaaaaaaaaaaaaaaaaaaaaaaaaa}\s*$"))
    RUBY

    status = cli.run(%w[--autocorrect-all --only
                        Layout/LineLength,Layout/LineEndStringConcatenationIndentation])
    expect(status).to eq(1)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~'RUBY')
      foo(Regexp.new("^" \
                     "#{aaaaaaaaaaaaaaaaaaaaaaaaaaaa}\s*$"))
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/LineLength` with `SplitStrings: true` and ' \
     '`Layout/LineContinuationLeadingSpace` with `EnforcedStyle: leading`' do
    skip 'LineContinuationLeadingSpace does not handle CRLF' if RuboCop::Platform.windows?

    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 26
        SplitStrings: true
      Layout/LineContinuationLeadingSpace:
        EnforcedStyle: leading
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~'RUBY')
      foo = bar || "image #{index + 1}"
    RUBY

    status = cli.run(%w[--autocorrect-all --only] << %w[
      Layout/LineLength
      Layout/LineContinuationLeadingSpace
      Layout/LineEndStringConcatenationIndentation
    ].join(','))
    expect(status).to eq(1)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~'RUBY')
      foo = bar || "image" \
                   " #{index + 1}"
    RUBY
  end

  it 'does not cause an infinite loop between `Style/IfUnlessModifier` and `Layout/EndAlignment`, `Layout/IndentationWidth`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 100
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      def previous_or_next_page(page, text, classname)
        tag :li, link(text, page || '#'), class: [(classname[0..3] if @options[:page_links]), (classname if @options[:page_links]), ('disabled' unless page)].join(' ')
      end
    RUBY

    status = cli.run(['--autocorrect-all'])
    expect(status).to eq(1)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      # frozen_string_literal: true

      def previous_or_next_page(page, text, classname)
        tag :li, link(text, page || '#'),
            class: [(classname[0..3] if @options[:page_links]), (classname if @options[:page_links]), ('disabled' unless page)].join(' ')
      end
    RUBY
  end

  it 'corrects `Layout/MultilineMethodCallBraceLayout` and `Style/MethodCallWithArgsParentheses` ' \
     'with `EnforcedStyle: omit_parentheses` offenses' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo(:a,
        b: 1
      )
    RUBY

    status = cli.run(
      ['-A', '--only', 'Layout/MultilineMethodCallBraceLayout,Style/MethodCallWithArgsParentheses']
    )
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo :a,
        b: 1
    RUBY
  end

  context 'when a custom ruby extractor returns multiple processed sources for one file' do
    def with_ruby_extractor(ruby_extractor)
      RuboCop::Runner.ruby_extractors.unshift(ruby_extractor)
      yield
    ensure
      RuboCop::Runner.ruby_extractors.shift
    end

    it 'applies autocorrections for all extracted sources in one run' do
      path = 'example.rb'

      create_file(path, <<~RUBY.split("\n"))
        Hash.new()
        Hash.new()
        Hash.new()
      RUBY

      ruby_extractor = lambda do |_processed_source|
        offset = 0
        File.read(path).lines.map do |line|
          current_offset = offset
          offset += line.bytesize

          {
            offset: current_offset,
            processed_source: RuboCop::ProcessedSource.new(
              line,
              3.4,
              path,
              parser_engine:
              parser_engine
            )
          }
        end
      end

      with_ruby_extractor(ruby_extractor) do
        expect(cli.run(%w[--autocorrect-all --only Style/EmptyLiteral])).to eq(0)
        expect(File.read(path)).to eq(<<~RUBY)
          {}
          {}
          {}
        RUBY
        expect($stdout.string).to eq(<<~RESULT)
          Inspecting 1 file
          C

          Offenses:

          example.rb:1:1: C: [Corrected] Style/EmptyLiteral: Use hash literal {} instead of Hash.new().
          Hash.new()
          ^^^^^^^^^^
          example.rb:2:1: C: [Corrected] Style/EmptyLiteral: Use hash literal {} instead of Hash.new().
          Hash.new()
          ^^^^^^^^^^
          example.rb:3:1: C: [Corrected] Style/EmptyLiteral: Use hash literal {} instead of Hash.new().
          Hash.new()
          ^^^^^^^^^^

          1 file inspected, 3 offenses detected, 3 offenses corrected
        RESULT
      end
    end
  end

  it 'corrects `Style/MethodCallWithArgsParentheses` with `EnforcedStyle: omit_parentheses` and `Style/RedundantParentheses` offenses in a logical operand' do
    create_file('.rubocop.yml', <<~YAML)
      Style/MethodCallWithArgsParentheses:
        EnforcedStyle: omit_parentheses
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      if foo && (bar.baz(qux))
        do_something
      end
    RUBY

    status = cli.run(
      ['-A', '--only', 'Style/MethodCallWithArgsParentheses,Style/RedundantParentheses']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      if foo && (bar.baz qux)
        do_something
      end
    RUBY
  end

  it 'corrects `Style/MethodCallWithArgsParentheses` and `Style/TernaryParentheses` offenses for a ternary whose condition is a method call with unparenthesized arguments' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      x = (a.kind_of? String) ? 1 : 2
    RUBY

    status = cli.run(
      ['-A', '--only', 'Style/MethodCallWithArgsParentheses,Style/TernaryParentheses']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      x = a.kind_of?(String) ? 1 : 2
    RUBY
  end

  it 'does not cause an infinite loop between `Lint/AssignmentInCondition` and ' \
     '`Style/RedundantParentheses` with a setter in an empty `if`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      # frozen_string_literal: true

      if a[3] = 10
      end
    RUBY

    cli.run(%w[--autocorrect-all])
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      # frozen_string_literal: true

      if (a[3] = 10)
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Style/EmptyMethod` and `Layout/DefEndAlignment` ' \
     'with a multiline argument' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      # frozen_string_literal: true

      def foo(bar = {
        baz: 1
      })
      end
    RUBY

    status = cli.run(%w[--autocorrect-all])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      # frozen_string_literal: true

      def foo(bar = {
        baz: 1
      })
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Style/EmptyMethod` and `Layout/DefEndAlignment` ' \
     'with a `def` modifier after a line continuation' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~'RUBY')
      # frozen_string_literal: true

      # Foo.
      class Foo
        memoize \
        def do_something
        end
      end
    RUBY

    status = cli.run(%w[--autocorrect-all])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~'RUBY')
      # frozen_string_literal: true

      # Foo.
      class Foo
        memoize \
          def do_something; end
      end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/TrailingWhitespace` and ' \
     '`Lint/LiteralInInterpolation` with an ideographic space in a heredoc' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      # frozen_string_literal: true

      <<~X
        foo\u3000
      X
    RUBY

    status = cli.run(%w[--autocorrect-all])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read(encoding: Encoding::UTF_8)).to eq(<<~RUBY)
      # frozen_string_literal: true

      <<~X
        foo\#{'\u3000'}
      X
    RUBY
  end

  it 'does not cause an infinite loop between `Lint/AmbiguousOperatorPrecedence` and ' \
     '`Style/RedundantParentheses` with an operator method called with a dot' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        NewCops: enable
    YAML

    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      # frozen_string_literal: true

      1 + CONST.*
    RUBY

    status = cli.run(%w[--autocorrect-all])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      # frozen_string_literal: true

      1 + CONST.*
    RUBY
  end

  it 'corrects `Lint/AmbiguousOperatorPrecedence` with `Style/LineEndConcatenation`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      x = 'foo' +
          'bar' <<
          'baz'
    RUBY

    status = cli.run(
      ['-A', '--only', 'Lint/AmbiguousOperatorPrecedence,Style/LineEndConcatenation']
    )
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      x = ('foo' \\
          'bar') <<
          'baz'
    RUBY
  end

  it 'corrects `Style/ParenthesesAroundCondition` without turning a multi-line brace block in a `while` condition into `do`...`end`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      while (foo {
      })
        bar
      end
    RUBY

    status = cli.run(
      [
        '-A', '--only',
        'Style/BlockDelimiters,Style/ParenthesesAroundCondition,Style/RedundantParentheses'
      ]
    )

    expect(status).to eq(1)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      while foo {
      }
        bar
      end
    RUBY
  end

  context 'when a correction inserts new lines and `Layout/EndOfLine` expects CRLF' do
    before { allow(RuboCop::Platform).to receive(:windows?).and_return(true) }

    it 'treats the corrected source as if it had been written to disk and read back' do
      File.binwrite('example.rb', "puts 1\r\n")

      expect(cli.run(%w[--autocorrect-all
                        --only Style/FrozenStringLiteralComment,Layout/EndOfLine])).to eq(0)
      expect($stderr.string).to eq('')
      expect($stdout.string).not_to include('Layout/EndOfLine')
      expect(File.binread('example.rb')).to start_with('# frozen_string_literal: true')
    end
  end

  if RUBY_ENGINE == 'ruby' && !RuboCop::Platform.windows?
    it 'preserves the file permissions when autocorrecting' do
      create_file('example.rb', 'do_something( 1 )')
      File.chmod(0o755, 'example.rb')

      expect(cli.run(['--autocorrect', '--only', 'Layout/SpaceInsideParens'])).to eq(0)
      expect(File.read('example.rb')).to eq("do_something(1)\n")
      expect(File.stat('example.rb').mode & 0o777).to eq(0o755)
    end
  end

  it 'does not cause an infinite loop between `Style/RedundantBegin` and `Style/MultilineMemoization` with a multiline `||`' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo ||= begin
        bar ||
        baz
      end
    RUBY

    status = cli.run(%w[--autocorrect-all --only Style/RedundantBegin,Style/MultilineMemoization])
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo ||= bar ||
        baz

    RUBY
  end

  it 'corrects `Style/HashAsLastArrayItem` and `Layout/MultilineArrayBraceLayout` offenses ' \
     'for nested arrays ending with a hash' do
    create_file('.rubocop.yml', <<~YAML)
      Style/HashAsLastArrayItem:
        EnforcedStyle: no_braces
      Layout/MultilineArrayBraceLayout:
        EnforcedStyle: same_line
      Layout/FirstHashElementIndentation:
        EnforcedStyle: align_braces
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      {
        data: [
          {
            text: 1
          }
        ],
        includes: {
          users: [
            {
              m: {
              },
            }
          ]
        }
      }
    RUBY

    cops = %w[
      Style/HashAsLastArrayItem Layout/MultilineArrayBraceLayout
      Layout/FirstHashElementIndentation Layout/TrailingWhitespace
    ]
    status = cli.run(['--autocorrect-all', '--only', cops.join(',')])
    expect(status).to eq(0)
    expect(source_file.read).to eq(<<~RUBY)
      {
        data: [

            text: 1],
        includes: {
                    users: [

                        m: {
                           },]
                  }
      }
    RUBY
  end

  it 'does not cause an infinite loop when `Layout/SpaceInsideParens` pushes the statement joined by `Style/RedundantBegin` past `Layout/LineLength`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 19
      Layout/SpaceInsideParens:
        EnforcedStyle: space
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo ||=
        begin
          if qux
            bar_baz
          end
        end
    RUBY

    status = cli.run(
      [
        '--autocorrect-all',
        '--only',
        'Layout/LineLength,Layout/SpaceInsideParens,' \
        'Style/IfUnlessModifier,Style/MultilineMemoization,Style/RedundantBegin'
      ]
    )
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo ||=
        begin
          bar_baz if qux
        end
    RUBY
  end

  it 'does not cause an infinite loop when `Layout/SpaceInsideParens` pushes the modifier form made by `Style/IfUnlessModifier` past `Layout/LineLength`' do
    create_file('.rubocop.yml', <<~YAML)
      Layout/LineLength:
        Max: 19
      Layout/SpaceInsideParens:
        EnforcedStyle: space
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      foo ||=
        if qux
          bar_baz
        end
    RUBY

    status = cli.run(
      [
        '--autocorrect-all',
        '--only',
        'Layout/LineLength,Layout/SpaceInsideParens,' \
        'Style/IfUnlessModifier,Style/MultilineMemoization,Style/RedundantBegin'
      ]
    )
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      foo ||=
        if qux
          bar_baz
        end
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/LineContinuationSpacing` and ' \
     '`Layout/SpaceAroundOperators` with `EnforcedStyle: no_space`' do
    skip 'LineContinuationSpacing does not handle CRLF' if RuboCop::Platform.windows?

    create_file('.rubocop.yml', <<~YAML)
      Layout/LineContinuationSpacing:
        EnforcedStyle: no_space
    YAML
    source_file = Pathname('example.rb')
    create_file(source_file, <<~'RUBY')
      foo = \
        bar
    RUBY

    status = cli.run(
      %w[--autocorrect-all --only Layout/LineContinuationSpacing,Layout/SpaceAroundOperators]
    )
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~'RUBY')
      foo =\
        bar
    RUBY
  end

  it 'does not cause an infinite loop between `Layout/LineContinuationSpacing` and ' \
     '`Layout/SpaceInsideArrayLiteralBrackets`' do
    skip 'LineContinuationSpacing does not handle CRLF' if RuboCop::Platform.windows?

    source_file = Pathname('example.rb')
    create_file(source_file, <<~'RUBY')
      foo([ \
        1 ])
    RUBY

    status = cli.run(
      %w[-A --only Layout/LineContinuationSpacing,Layout/SpaceInsideArrayLiteralBrackets]
    )
    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~'RUBY')
      foo([ \
        1])
    RUBY
  end

  it 'corrects `Lint/UselessAssignment`, `Layout/ArrayAlignment` and `Layout/AssignmentIndentation` offenses for a list of values without brackets' do
    source_file = Pathname('example.rb')
    create_file(source_file, <<~RUBY)
      var =
           first,
          second
    RUBY

    status = cli.run(
      ['-A', '--only', 'Lint/UselessAssignment,Layout/ArrayAlignment,Layout/AssignmentIndentation']
    )

    expect(status).to eq(0)
    expect($stderr.string).to eq('')
    expect(source_file.read).to eq(<<~RUBY)
      [first,
       second]
    RUBY
  end
end
