# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Layout::ExtraSpacing, :config do
  shared_examples 'common behavior' do
    it 'registers an offense and corrects alignment with token not preceded by space' do
      # The = and the ( are on the same column, but this is not for alignment,
      # it's just a mistake.
      expect_offense(<<~RUBY)
        website("example.org")
        name   = "Jill"
            ^^ Unnecessary spacing detected.
      RUBY

      expect_correction(<<~RUBY)
        website("example.org")
        name = "Jill"
      RUBY
    end

    it 'accepts aligned values of an implicit hash literal' do
      expect_no_offenses(<<~RUBY)
        register(street1:    '1 Market',
                 street2:    '#200',
                 :city =>    'Some Town',
                 state:      'CA',
                 postal_code:'99999-1111')
      RUBY
    end

    it 'accepts space between key and value in a hash with hash rockets' do
      expect_no_offenses(<<~RUBY)
        ospf_h = {
          'ospfTest'    => {
            'foo'      => {
              area: '0.0.0.0', cost: 10, hello: 30, pass: true },
            'longname' => {
              area: '1.1.1.38', pass: false },
            'vlan101'  => {
              area: '2.2.2.101', cost: 5, hello: 20, pass: true }
          },
          'TestOspfInt' => {
            'x'               => {
              area: '0.0.0.19' },
            'vlan290'         => {
              area: '2.2.2.29', cost: 200, hello: 30, pass: true },
            'port-channel100' => {
              area: '3.2.2.29', cost: 25, hello: 50, pass: false }
          }
        }
      RUBY
    end

    context 'when spaces are present in a single-line hash literal' do
      it 'registers an offense and corrects hashes with symbol keys' do
        expect_offense(<<~RUBY)
          hash = {a:   1,  b:    2}
                    ^^ Unnecessary spacing detected.
                         ^ Unnecessary spacing detected.
                             ^^^ Unnecessary spacing detected.
        RUBY

        expect_correction(<<~RUBY)
          hash = {a: 1, b: 2}
        RUBY
      end

      it 'registers an offense and corrects hashes with hash rockets' do
        expect_offense(<<~RUBY)
          let(:single_line_hash) {
            {"a"   => "1", "b" => "2"}
                ^^ Unnecessary spacing detected.
          }
        RUBY

        expect_correction(<<~RUBY)
          let(:single_line_hash) {
            {"a" => "1", "b" => "2"}
          }
        RUBY
      end
    end

    it 'registers an offense and corrects extra space before a float' do
      expect_offense(<<~RUBY)
        {:a => "a",
         :b => [nil,  2.5]}
                    ^ Unnecessary spacing detected.
      RUBY

      expect_correction(<<~RUBY)
        {:a => "a",
         :b => [nil, 2.5]}
      RUBY
    end

    it 'registers an offense and corrects extra spacing before a unary plus in an argument list' do
      expect_offense(<<~RUBY)
        assert_difference(MyModel.count, +2,
                          3,  +3, # Extra spacing only here.
                            ^ Unnecessary spacing detected.
                          4,+4)
      RUBY

      expect_correction(<<~RUBY)
        assert_difference(MyModel.count, +2,
                          3, +3, # Extra spacing only here.
                          4,+4)
      RUBY
    end

    it 'registers an offense and corrects double extra spacing in variable assignment' do
      expect_offense(<<~RUBY)
        m    = "hello"
         ^^^ Unnecessary spacing detected.
      RUBY

      expect_correction(<<~RUBY)
        m = "hello"
      RUBY
    end

    it 'ignores whitespace at the beginning of the line' do
      expect_no_offenses('  m = "hello"')
    end

    it 'ignores whitespace inside a string' do
      expect_no_offenses('m = "hello   this"')
    end

    it 'ignores trailing whitespace' do
      expect_no_offenses(['      class Benchmarker < Performer     ', '      end'].join("\n"))
    end

    it 'registers an offense and corrects extra spacing in class inheritance' do
      expect_offense(<<~RUBY)
        class A   < String
               ^^ Unnecessary spacing detected.
        end
      RUBY

      expect_correction(<<~RUBY)
        class A < String
        end
      RUBY
    end
  end

  sources = {
    'right-aligning numeric operands of different widths' =>
      <<~RUBY,
        a =  1
           ^ Unnecessary spacing detected.
        b =  3
           ^ Unnecessary spacing detected.
        # Wider value
        c = 20
      RUBY

    'lining up assignments' =>
      <<~RUBY,
        website = "example.org"
        name    = "Jill"
            ^^^ Unnecessary spacing detected.
      RUBY

    'lining up assignments with empty lines and comments in between' =>
      <<~RUBY,
        a   += 1
         ^^ Unnecessary spacing detected.

        # Comment
        aa   = 2
          ^^ Unnecessary spacing detected.
        bb   = 3
          ^^ Unnecessary spacing detected.

        a  ||= 1
         ^ Unnecessary spacing detected.
      RUBY

    'aligning with the same character' =>
      <<~RUBY,
        y, m = (year * 12 + (mon - 1) + n).divmod(12)
        m,   = (m + 1)                    .divmod(1)
                      ^^^^^^^^^^^^^^^^^^^ Unnecessary spacing detected.
          ^^ Unnecessary spacing detected.
      RUBY

    'lining up different kinds of assignments' =>
      <<~RUBY,
        type_name ||= value.class.name if value
        type_name   = type_name.to_s   if type_name
                                    ^^ Unnecessary spacing detected.
                 ^^ Unnecessary spacing detected.

        type_name  = value.class.name if     value
                                        ^^^^ Unnecessary spacing detected.
                 ^ Unnecessary spacing detected.
        type_name += type_name.to_s   unless type_name
                                   ^^ Unnecessary spacing detected.
        a  += 1
         ^ Unnecessary spacing detected.
        aa -= 2
      RUBY

    'aligning comments on non-adjacent lines' =>
      <<~RUBY,
        include_examples 'aligned',   'var = until',  'test'
                                                    ^ Unnecessary spacing detected.
                                   ^^ Unnecessary spacing detected.

        include_examples 'unaligned', "var = if",     'test'
                                                 ^^^^ Unnecessary spacing detected.
      RUBY

    'aligning tokens with empty line between' =>
      <<~RUBY,
        unless nochdir
          Dir.chdir "/"    # Release old working directory.
                       ^^^ Unnecessary spacing detected.
        end

        File.umask 0000    # Ensure sensible umask.
                       ^^^ Unnecessary spacing detected.
      RUBY

    'aligning long assignment expressions that include line breaks' =>
      <<~RUBY,
        size_attribute_name    = FactoryGirl.create(:attribute,
                           ^^^ Unnecessary spacing detected.
                                                    name:   'Size',
                                                    values: %w{small large})
        carrier_attribute_name = FactoryGirl.create(:attribute,
                                                    name:   'Carrier',
                                                    values: %w{verizon})
      RUBY

    'aligning = on lines where there are trailing comments' =>
      <<~RUBY,
        a_long_var_name = 100 # this is 100
        short_name1     = 2
                   ^^^^ Unnecessary spacing detected.

        clear

        short_name2     = 2
                   ^^^^ Unnecessary spacing detected.
        a_long_var_name = 100 # this is 100

        clear

        short_name3     = 2 # this is 2
                   ^^^^ Unnecessary spacing detected.
        a_long_var_name = 100 # this is 100
      RUBY

    'aligning trailing comments' =>
      <<~RUBY
        a_long_var_name = 2   # this is 2
                           ^^ Unnecessary spacing detected.
        a_long_var_name = 100 # this is 100
      RUBY
  }.freeze

  corrections = {
    'right-aligning numeric operands of different widths' =>
      <<~RUBY,
        a = 1
        b = 3
        # Wider value
        c = 20
      RUBY

    'lining up assignments' =>
      <<~RUBY,
        website = "example.org"
        name = "Jill"
      RUBY

    'lining up assignments with empty lines and comments in between' =>
      <<~RUBY,
        a += 1

        # Comment
        aa = 2
        bb = 3

        a ||= 1
      RUBY

    'aligning with the same character' =>
      <<~RUBY,
        y, m = (year * 12 + (mon - 1) + n).divmod(12)
        m, = (m + 1) .divmod(1)
      RUBY

    'lining up different kinds of assignments' =>
      <<~RUBY,
        type_name ||= value.class.name if value
        type_name = type_name.to_s if type_name

        type_name = value.class.name if value
        type_name += type_name.to_s unless type_name
        a += 1
        aa -= 2
      RUBY

    'aligning comments on non-adjacent lines' =>
      <<~RUBY,
        include_examples 'aligned', 'var = until', 'test'

        include_examples 'unaligned', "var = if", 'test'
      RUBY

    'aligning tokens with empty line between' =>
      <<~RUBY,
        unless nochdir
          Dir.chdir "/" # Release old working directory.
        end

        File.umask 0000 # Ensure sensible umask.
      RUBY

    'aligning long assignment expressions that include line breaks' =>
      <<~RUBY,
        size_attribute_name = FactoryGirl.create(:attribute,
                                                    name: 'Size',
                                                    values: %w{small large})
        carrier_attribute_name = FactoryGirl.create(:attribute,
                                                    name: 'Carrier',
                                                    values: %w{verizon})
      RUBY

    'aligning = on lines where there are trailing comments' =>
      <<~RUBY,
        a_long_var_name = 100 # this is 100
        short_name1 = 2

        clear

        short_name2 = 2
        a_long_var_name = 100 # this is 100

        clear

        short_name3 = 2 # this is 2
        a_long_var_name = 100 # this is 100
      RUBY

    'aligning trailing comments' =>
      <<~RUBY
        a_long_var_name = 2 # this is 2
        a_long_var_name = 100 # this is 100
      RUBY
  }.freeze

  context 'when AllowForAlignment is true' do
    let(:cop_config) { { 'AllowForAlignment' => true, 'ForceEqualSignAlignment' => false } }

    it_behaves_like 'common behavior'

    context 'with extra spacing for alignment purposes' do
      sources.each do |reason, src|
        context "such as #{reason}" do
          it 'allows it' do
            src_without_annotations = src.gsub(/^ +\^.+\n/, '')
            expect_no_offenses(src_without_annotations)
          end
        end
      end
    end

    it 'registers an offense and corrects when a character is vertically aligned' do
      expect_offense(<<~RUBY)
        d_is_vertically_aligned  do
                               ^ Unnecessary spacing detected.
          _______________________d
        end
      RUBY

      expect_correction(<<~RUBY)
        d_is_vertically_aligned do
          _______________________d
        end
      RUBY
    end

    it 'corrects extra spacing before numeric command arguments' do
      expect_offense(<<~RUBY)
        puts  1
            ^ Unnecessary spacing detected.
        puts 20
      RUBY

      expect_correction(<<~RUBY)
        puts 1
        puts 20
      RUBY
    end

    it 'corrects padding when a statement interrupts the numeric column' do
      expect_offense(<<~RUBY)
        a =  1
           ^ Unnecessary spacing detected.
        log_something
        b = 20
      RUBY

      expect_correction(<<~RUBY)
        a = 1
        log_something
        b = 20
      RUBY
    end

    it 'registers offenses and corrects repeated extra spacing' do
      expect_offense(<<~RUBY)
        RSpec.describe 'Test' do
          let(:low_group)   { create(:low_group) }
                         ^^ Unnecessary spacing detected.
          let(:medium_group)   { create(:medium_group) }
                            ^^ Unnecessary spacing detected.
          let(:normal_group)   { create(:normal_group) }
                            ^^ Unnecessary spacing detected.
        end
      RUBY

      expect_correction(<<~RUBY)
        RSpec.describe 'Test' do
          let(:low_group) { create(:low_group) }
          let(:medium_group) { create(:medium_group) }
          let(:normal_group) { create(:normal_group) }
        end
      RUBY
    end

    it 'accepts extra spacing that aligns repeated tokens' do
      expect_no_offenses(<<~RUBY)
        RSpec.describe 'Test' do
          let(:low_group)      { create(:low_group) }
          let(:medium_group)   { create(:medium_group) }
          let(:normal_group)   { create(:normal_group) }
        end
      RUBY
    end

    it 'registers offenses when a differently spaced token is beyond a blank line' do
      expect_offense(<<~RUBY)
        foo(:a)   { bar }
               ^^ Unnecessary spacing detected.
        foo(:b)   { bar }
               ^^ Unnecessary spacing detected.

        foo(:abc) { bar }
      RUBY

      expect_correction(<<~RUBY)
        foo(:a) { bar }
        foo(:b) { bar }

        foo(:abc) { bar }
      RUBY
    end

    it 'registers offenses when a differently spaced token is beyond a method definition' do
      expect_offense(<<~RUBY)
        foo(:a)   { bar }
               ^^ Unnecessary spacing detected.
        foo(:b)   { bar }
               ^^ Unnecessary spacing detected.
        def unrelated
          bar
        end
        foo(:abc) { bar }
      RUBY

      expect_correction(<<~RUBY)
        foo(:a) { bar }
        foo(:b) { bar }
        def unrelated
          bar
        end
        foo(:abc) { bar }
      RUBY
    end

    it 'registers offenses when unrelated aligned code follows repeated extra spacing' do
      expect_offense(<<~RUBY)
        foo(:a)   { bar }
               ^^ Unnecessary spacing detected.
        foo(:b)   { bar }
               ^^ Unnecessary spacing detected.
        xy    = 1
        abcde = 2
      RUBY

      expect_correction(<<~RUBY)
        foo(:a) { bar }
        foo(:b) { bar }
        xy    = 1
        abcde = 2
      RUBY
    end

    it 'accepts uniformly padded tokens when another column on the same lines varies' do
      expect_no_offenses(<<~RUBY)
        it_behaves_like 'foo', 'var = if',     'test',  'end'
        it_behaves_like 'foo', 'var = unless', 'test',  'end'
      RUBY
    end

    it 'accepts uniformly padded tokens aligned with differently spaced tokens in the same column' do
      expect_no_offenses(<<~RUBY)
        def create(
          features: DEFAULTS,
          dummy:    nil,
          async:    false,
          admin:    nil
        )
        end
      RUBY
    end

    it 'accepts uniformly padded command arguments aligned with differently spaced tokens' do
      expect_no_offenses(<<~RUBY)
        call_long DEFAULTS
        bar       nil
        baz       nil
      RUBY
    end

    it 'registers offenses and corrects extra spacing before interpolated strings' do
      expect_offense(<<~'RUBY')
        result << "class: #{self.class}\n"
        result <<  "task needed: #{needed?}\n"
                 ^ Unnecessary spacing detected.
        result <<  "timestamp: #{timestamp}\n"
                 ^ Unnecessary spacing detected.
        result << "pre-requisites: \n"
      RUBY

      expect_correction(<<~'RUBY')
        result << "class: #{self.class}\n"
        result << "task needed: #{needed?}\n"
        result << "timestamp: #{timestamp}\n"
        result << "pre-requisites: \n"
      RUBY
    end

    it 'accepts extra spacing that aligns tokens of different kinds' do
      expect_no_offenses(<<~RUBY)
        register(:a,    1)
        register(:bb,   :s)
        register(:ccc,  2)
      RUBY
    end

    it 'registers an offense and corrects when the only vertically aligned line is in a preceding sibling block' do
      expect_offense(<<~RUBY)
        foo do
          bar(:abcd) { it.qux }
        end

        foo do
          bar(:b) {  it }
                   ^ Unnecessary spacing detected.
        end
      RUBY

      expect_correction(<<~RUBY)
        foo do
          bar(:abcd) { it.qux }
        end

        foo do
          bar(:b) { it }
        end
      RUBY
    end

    it 'registers an offense and corrects when an assignment is aligned only with one in a preceding sibling block' do
      expect_offense(<<~RUBY)
        if foo
          aaa  = 1
             ^ Unnecessary spacing detected.
        end
        if bar
          bbb  = 1
             ^ Unnecessary spacing detected.
        end
      RUBY

      expect_correction(<<~RUBY)
        if foo
          aaa = 1
        end
        if bar
          bbb = 1
        end
      RUBY
    end

    it 'allows extra spacing when aligned with an assignment beyond a nested multiline entry' do
      expect_no_offenses(<<~RUBY)
        foo  = {
                 a: 1
               }
        bar  = 2
      RUBY
    end
  end

  context 'when AllowForAlignment is false' do
    let(:cop_config) { { 'AllowForAlignment' => false, 'ForceEqualSignAlignment' => false } }

    it_behaves_like 'common behavior'

    context 'with extra spacing for alignment purposes' do
      sources.each do |reason, src|
        context "such as #{reason}" do
          it 'registers offense(s)' do
            expect_offense(src)

            expect_correction(corrections[reason])
          end
        end
      end
    end
  end

  context 'when AllowBeforeTrailingComments is' do
    let(:allow_alignment) { false }
    let(:cop_config) do
      { 'AllowForAlignment' => allow_alignment,
        'AllowBeforeTrailingComments' => allow_comments }
    end

    context 'true' do
      let(:allow_comments) { true }

      it 'allows it' do
        expect_no_offenses(<<~RUBY)
          object.method(argument)  # this is a comment
        RUBY
      end

      context "doesn't interfere with AllowForAlignment" do
        context 'being true' do
          let(:allow_alignment) { true }

          sources.each do |reason, src|
            context "such as #{reason}" do
              it 'allows it' do
                src_without_annotations = src.gsub(/^ +\^.+\n/, '')
                expect_no_offenses(src_without_annotations)
              end
            end
          end
        end

        context 'being false' do
          sources.each do |reason, src|
            context "such as #{reason}" do
              # In these specific test cases, the extra space in question
              # is to align comments, so it would be allowed by EITHER ONE
              # being true.  Yes, that means technically it interferes a bit,
              # but specifically in the way it was intended to.
              if ['aligning tokens with empty line between',
                  'aligning trailing comments'].include?(reason)
                it 'does not register an offense' do
                  src_without_annotations = src.gsub(/^ +\^.+\n/, '')
                  expect_no_offenses(src_without_annotations)
                end
              else
                it 'registers offense(s)' do
                  expect_offense(src)

                  expect_correction(corrections[reason])
                end
              end
            end
          end
        end
      end
    end

    context 'false' do
      let(:allow_comments) { false }

      it 'registers an offense' do
        expect_offense(<<~RUBY)
          object.method(argument)  # this is a comment
                                 ^ Unnecessary spacing detected.
        RUBY

        expect_correction(<<~RUBY)
          object.method(argument) # this is a comment
        RUBY
      end

      it 'does not trigger on only one space before comment' do
        expect_no_offenses(<<~RUBY)
          object.method(argument) # this is a comment
        RUBY
      end
    end
  end

  context 'when ForceEqualSignAlignment is true' do
    let(:cop_config) { { 'AllowForAlignment' => true, 'ForceEqualSignAlignment' => true } }

    it 'does not register offenses for multiple complex nested assignments' do
      expect_no_offenses(<<~RUBY)
        def batch
          @areas   = params[:param].map {
                       var_1      = 123_456
                       variable_2 = 456_123 }
          @another = params[:param].map {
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
                       var_2  = 456_123 }

          render json: @areas
        end
      RUBY
    end

    it 'does not register an offense if assignments are separated by blanks' do
      expect_no_offenses(<<~RUBY)
        a = 1

        bb = 2

        ccc = 3
      RUBY
    end

    it 'does not register an offense if assignments are aligned' do
      expect_no_offenses(<<~RUBY)
        a   = 1
        bb  = 2
        ccc = 3
      RUBY
    end

    it 'aligns the first assignment with the following assignment' do
      expect_no_offenses(<<~RUBY)
        # comment
        a   = 1
        bb  = 2
      RUBY
    end

    it 'does not register alignment errors on outdented lines' do
      expect_no_offenses(<<~RUBY)
        @areas = params[:param].map do |ca_params|
                   ca_params = ActionController::Parameters.new(stuff)
                 end
      RUBY
    end

    it 'does not register an offense when assignments are separated by a line ' \
       'with another alignable operator' do
      expect_no_offenses(<<~RUBY)
        aaaa = b
        e << f
        g += h
      RUBY
    end

    it 'does not register an offense when assignments are separated by a comparison' do
      expect_no_offenses(<<~RUBY)
        aaaa = b
        raise if e == f
        g += h
      RUBY
    end

    it 'does not register an offense for an assignment followed by one behind a comparison' do
      expect_no_offenses(<<~RUBY)
        transitions = self
        if target && target != name && (target_transition = detect { |t| t.name == target })
          transitions = transitions[index(target_transition) + 1..]
        end
      RUBY
    end

    it 'registers an offense and corrects an assignment followed by one before a comparison' do
      expect_offense(<<~RUBY)
        transitions = self
        found = target != name
              ^ `=` is not aligned with the preceding assignment.
      RUBY

      expect_correction(<<~RUBY)
        transitions = self
        found       = target != name
      RUBY
    end

    it 'registers an offense and corrects consecutive assignments that are not aligned' do
      expect_offense(<<~RUBY)
        a = 1
        bb = 2
           ^ `=` is not aligned with the preceding assignment.
        ccc = 3
            ^ `=` is not aligned with the preceding assignment.

        abcde        = 1
        a                 = 2
                          ^ `=` is not aligned with the preceding assignment.
        abc = 3
            ^ `=` is not aligned with the preceding assignment.
      RUBY

      expect_correction(<<~RUBY)
        a   = 1
        bb  = 2
        ccc = 3

        abcde = 1
        a     = 2
        abc   = 3
      RUBY
    end

    it 'registers offenses and correct consecutive operator assignments which are not aligned' do
      expect_offense(<<~RUBY)
        a += 1
        bb = 2
        ccc <<= 3
            ^^^ `=` is not aligned with the preceding assignment.

        abcde        = 1
        a                 *= 2
                          ^^ `=` is not aligned with the preceding assignment.
        abc ||= 3
            ^^^ `=` is not aligned with the preceding assignment.
      RUBY

      expect_correction(<<~RUBY)
        a    += 1
        bb    = 2
        ccc <<= 3

        abcde = 1
        a    *= 2
        abc ||= 3
      RUBY
    end

    it 'registers an offense and corrects consecutive aref assignments which are not aligned' do
      expect_offense(<<~RUBY)
        a[1] = 1
        bb[2,3] = 2
                ^ `=` is not aligned with the preceding assignment.
        ccc[:key] = 3
                  ^ `=` is not aligned with the preceding assignment.

        abcde[0]        = 1
        a                 = 2
                          ^ `=` is not aligned with the preceding assignment.
        abc += 3
            ^^ `=` is not aligned with the preceding assignment.
      RUBY

      expect_correction(<<~RUBY)
        a[1]      = 1
        bb[2,3]   = 2
        ccc[:key] = 3

        abcde[0] = 1
        a        = 2
        abc     += 3
      RUBY
    end

    it 'registers offenses and correct consecutive attribute assignments which are not aligned' do
      expect_offense(<<~RUBY)
        a.attr = 1
        bb &&= 2
           ^^^ `=` is not aligned with the preceding assignment.
        ccc.s = 3
              ^ `=` is not aligned with the preceding assignment.

        abcde.blah        = 1
        a.attribute_name              = 2
                                      ^ `=` is not aligned with the preceding assignment.
        abc[1] = 3
               ^ `=` is not aligned with the preceding assignment.
      RUBY

      expect_correction(<<~RUBY)
        a.attr = 1
        bb   &&= 2
        ccc.s  = 3

        abcde.blah       = 1
        a.attribute_name = 2
        abc[1]           = 3
      RUBY
    end

    it 'registers offenses and correct complex nested assignments' do
      expect_offense(<<~RUBY)
        def batch
          @areas = params[:param].map {
                       var_1 = 123_456
                       variable_2 = 456_123 }
                                  ^ `=` is not aligned with the preceding assignment.
          @another = params[:param].map {
                   ^ `=` is not aligned with the preceding assignment.
                       char_1 = begin
                                  variable_1_1     = 'a'
                                  variable_1_20  = 'b'
                                                 ^ `=` is not aligned with the preceding assignment.

                                  variable_1_300    = 'c'
                                  # A Comment
                                  variable_1_4000      = 'd'
                                                       ^ `=` is not aligned with the preceding assignment.

                                  variable_1_50000     = 'e'
                                  puts 'a non-assignment statement without a blank line'
                                  some_other_length_variable     = 'f'
                                                                 ^ `=` is not aligned with the preceding assignment.
                                end
                       var_2 = 456_123 }
                             ^ `=` is not aligned with the preceding assignment.

          render json: @areas
        end
      RUBY

      expect_correction(<<~RUBY, loop: false)
        def batch
          @areas   = params[:param].map {
                       var_1      = 123_456
                       variable_2 = 456_123 }
          @another = params[:param].map {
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
                       var_2  = 456_123 }

          render json: @areas
        end
      RUBY
    end

    it 'does not register an offense when optarg equals is not aligned with ' \
       'assignment equals sign' do
      expect_no_offenses(<<~RUBY)
        def method(arg = 1)
          var = arg
        end
      RUBY
    end

    it 'registers an offense and corrects when there is = in a string after assignment' do
      expect_offense(<<~RUBY)
        e, f = val.split('=')
        opt.ssh_config[e] = f
                          ^ `=` is not aligned with the preceding assignment.
      RUBY

      expect_correction(<<~RUBY)
        e, f              = val.split('=')
        opt.ssh_config[e] = f
      RUBY
    end

    it 'registers an offense and corrects with op-asgn when there is = in a string after assignment' do
      expect_offense(<<~RUBY)
        xy &&= val.split('=')
        opt.ssh_config[e] = f
                          ^ `=` is not aligned with the preceding assignment.
      RUBY

      expect_correction(<<~RUBY)
        xy              &&= val.split('=')
        opt.ssh_config[e] = f
      RUBY
    end

    context 'when `Layout/LineLength` is enabled' do
      let(:other_cops) { { 'Layout/LineLength' => { 'Enabled' => true, 'Max' => 20 } } }

      it 'registers an offense and corrects when aligning keeps lines within `Max`' do
        expect_offense(<<~RUBY)
          a = do_something
          bbbbb = foo
                ^ `=` is not aligned with the preceding assignment.
        RUBY

        expect_correction(<<~RUBY)
          a     = do_something
          bbbbb = foo
        RUBY
      end

      it 'does not register an offense when aligning would make a line exceed `Max`' do
        expect_no_offenses(<<~RUBY)
          a = do_something
          bbbbbb = foo
        RUBY
      end

      it 'registers an offense and corrects when a line exceeding `Max` needs no padding' do
        expect_offense(<<~RUBY)
          a = foo
          bbbbbb = do_something
                 ^ `=` is not aligned with the preceding assignment.
        RUBY

        expect_correction(<<~RUBY)
          a      = foo
          bbbbbb = do_something
        RUBY
      end
    end

    context 'when `Layout/LineLength` is disabled' do
      let(:other_cops) { { 'Layout/LineLength' => { 'Enabled' => false, 'Max' => 20 } } }

      it 'registers an offense and corrects when aligning makes a line exceed `Max`' do
        expect_offense(<<~RUBY)
          a = do_something
          bbbbbb = foo
                 ^ `=` is not aligned with the preceding assignment.
        RUBY

        expect_correction(<<~RUBY)
          a      = do_something
          bbbbbb = foo
        RUBY
      end
    end

    context 'endless methods', :ruby30 do
      it 'does not register an offense when not aligned' do
        expect_no_offenses(<<~RUBY)
          def deleted = do_something
          def updated = do_something
          def added = do_something
        RUBY
      end

      it 'does not register an offense with optional values' do
        expect_no_offenses(<<~RUBY)
          def deleted(x = true) = do_something(x)
          def updated(x = true) = do_something(x)
          def added(x = true) = do_something(x)
        RUBY
      end
    end
  end

  context 'when exactly two comments have extra spaces' do
    context 'and they are aligned' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          one  # comment one
          two  # comment two
        RUBY
      end
    end

    context 'and they are not aligned' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          one  # comment one
             ^ Unnecessary spacing detected.
          two   # comment two
             ^^ Unnecessary spacing detected.
        RUBY

        expect_correction(<<~RUBY)
          one # comment one
          two # comment two
        RUBY
      end
    end
  end

  context 'when multiple comments have extra spaces' do
    it 'registers offenses for all comments' do
      expect_offense(<<~RUBY)
        class Foo
          def require(p)  # rubocop:disable Naming/MethodParameterName
                        ^ Unnecessary spacing detected.
          end

          def load(p)  # rubocop:disable Naming/MethodParameterName
                     ^ Unnecessary spacing detected.
          end

          def join(*ps)  # rubocop:disable Naming/MethodParameterName
                       ^ Unnecessary spacing detected.
          end

          def exist?(*ps)  # rubocop:disable Naming/MethodParameterName
                         ^ Unnecessary spacing detected.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          def require(p) # rubocop:disable Naming/MethodParameterName
          end

          def load(p) # rubocop:disable Naming/MethodParameterName
          end

          def join(*ps) # rubocop:disable Naming/MethodParameterName
          end

          def exist?(*ps) # rubocop:disable Naming/MethodParameterName
          end
        end
      RUBY
    end
  end
end
