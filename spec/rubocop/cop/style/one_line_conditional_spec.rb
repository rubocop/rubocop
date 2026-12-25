# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::OneLineConditional, :config do
  let(:config) { RuboCop::Config.new(config_data) }
  let(:config_data) { cop_config_data }
  let(:cop_config_data) do
    {
      'Style/OneLineConditional' => {
        'AlwaysCorrectToMultiline' => always_correct_to_multiline
      }
    }
  end

  context 'when AlwaysCorrectToMultiline is false' do
    let(:always_correct_to_multiline) { false }

    it 'registers and corrects an offense with ternary operator for if/then/else/end' do
      expect_offense(<<~RUBY)
        if cond then run else dont end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        cond ? run : dont
      RUBY
    end

    it 'does not register an offense for if/then/else/end with empty else' do
      expect_no_offenses('if cond then run else end')
    end

    it 'registers and corrects an offense with ternary operator for if/then/else/end when ' \
       '`then` without body' do
      expect_offense(<<~RUBY)
        if cond then else dont end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        cond ? nil : dont
      RUBY
    end

    it 'does not register an offense for if/then/end' do
      expect_no_offenses('if cond then run end')
    end

    it 'does not register an offense when using if/then/else/end with multiple expressions in the `then` body' do
      expect_no_offenses(<<~RUBY)
        if cond then x; y else z end
      RUBY
    end

    it 'registers and corrects an offense with ternary operator for unless/then/else/end' do
      expect_offense(<<~RUBY)
        unless cond then run else dont end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `unless/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        cond ? dont : run
      RUBY
    end

    it 'registers and corrects an offense with ternary operator for nested if/then/else/end' do
      expect_offense(<<~RUBY)
        if cond then foo else if cond2; bar else baz end; end
                              ^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        cond ? foo : (if cond2; bar else baz end)
      RUBY
    end

    it 'registers and corrects an offense when the else branch of a ternary operator has multiple expressions' do
      expect_offense(<<~RUBY)
        if cond; foo; else bar; baz; end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        if cond
          foo
        else
          bar; baz
        end
      RUBY
    end

    it 'does not register an offense for unless/then/else/end with empty else' do
      expect_no_offenses('unless cond then run else end')
    end

    it 'does not register an offense for unless/then/end' do
      expect_no_offenses('unless cond then run end')
    end

    %w[| ^ & <=> == === =~ > >= < <= << >> + - * / % ** ~ ! != !~ && ||].each do |operator|
      it 'registers and corrects an offense with ternary operator and adding parentheses ' \
         'when if/then/else/end is preceded by an operator' do
        expect_offense(<<~RUBY, operator: operator)
          a %{operator} if cond then run else dont end
            _{operator} ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
        RUBY

        expect_correction(<<~RUBY)
          a #{operator} (cond ? run : dont)
        RUBY
      end
    end

    shared_examples 'if/then/else/end with constructs changing precedence' do |expr|
      it 'registers and corrects an offense with ternary operator and adding parentheses inside ' \
         "for if/then/else/end with `#{expr}` constructs inside inner branches" do
        expect_offense(<<~RUBY, expr: expr)
          if %{expr} then %{expr} else %{expr} end
          ^^^^{expr}^^^^^^^{expr}^^^^^^^{expr}^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
        RUBY

        expect_correction(<<~RUBY)
          (#{expr}) ? (#{expr}) : (#{expr})
        RUBY
      end
    end

    it_behaves_like 'if/then/else/end with constructs changing precedence', 'puts 1'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'defined? :A'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'yield a'

    it_behaves_like 'if/then/else/end with constructs changing precedence', 'super b'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'not a'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'a and b'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'a or b'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'a = b'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'a ? b : c'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'a&.b c'

    context 'Ruby >= 3.0', :ruby30 do
      it_behaves_like 'if/then/else/end with constructs changing precedence', 'a in b'
    end

    it 'registers and corrects an offense with ternary operator and adding parentheses for ' \
       'if/then/else/end with modifiers and rightward pattern matching in the branches', :ruby30 do
      expect_offense(<<~RUBY)
        if cond then a += 1 while a < 3 else a => b end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
        if cond then a rescue b else c until d end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        cond ? (a += 1 while a < 3) : (a => b)
        cond ? (a rescue b) : (c until d)
      RUBY
    end

    it 'registers and corrects an offense with ternary operator and adding parentheses for if/then/else/end with post-condition loops in the branches' do
      expect_offense(<<~RUBY)
        if cond then begin foo end while bar else baz end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
        if cond then baz else begin foo end until bar end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        cond ? (begin foo end while bar) : baz
        cond ? baz : (begin foo end until bar)
      RUBY
    end

    it 'registers and corrects an offense with ternary operator and adding parentheses ' \
       'when if/then/else/end is the receiver of a method call' do
      expect_offense(<<~RUBY)
        x = if cond then 1 else 2 end.to_s
            ^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
        y = if cond then 1 else 2 end&.to_s
            ^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        x = (cond ? 1 : 2).to_s
        y = (cond ? 1 : 2)&.to_s
      RUBY
    end

    it 'registers and corrects an offense with ternary operator and adding parentheses when if/then/else/end is the scope of a constant' do
      expect_offense(<<~RUBY)
        x = if cond then Foo else Bar end::Baz
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
        if cond then Foo else Bar end::Baz = 1
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        x = (cond ? Foo : Bar)::Baz
        (cond ? Foo : Bar)::Baz = 1
      RUBY
    end

    it 'registers and corrects an offense with ternary operator without adding parentheses when if/then/else/end is the value of a constant assignment' do
      expect_offense(<<~RUBY)
        Foo::Baz = if cond then foo else bar end
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        Foo::Baz = cond ? foo : bar
      RUBY
    end

    it 'registers and corrects an offense with ternary operator and adding parentheses when if/then/else/end is the condition of a ternary operator' do
      expect_offense(<<~RUBY)
        x = if cond then foo else bar end ? baz : qux
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        x = (cond ? foo : bar) ? baz : qux
      RUBY
    end

    it 'registers and corrects an offense with ternary operator and adding parentheses for ' \
       'if/then/else/end that contains method calls with unparenthesized arguments' do
      expect_offense(<<~RUBY)
        if check 1 then run 2 else dont_run 3 end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        (check 1) ? (run 2) : (dont_run 3)
      RUBY
    end

    it 'parenthesizes negated calls with unparenthesized arguments in ternary branches' do
      expect_offense(<<~RUBY)
        if cond then !foo a else !bar.baz b end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        cond ? (!foo a) : (!bar.baz b)
      RUBY
    end

    it 'registers and corrects an offense with ternary operator without adding parentheses for ' \
       'if/then/else/end that contains method calls with parenthesized arguments' do
      expect_offense(<<~RUBY)
        if a(0) then puts(1) else yield(2) end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        a(0) ? puts(1) : yield(2)
      RUBY
    end

    it 'registers and corrects an offense with ternary operator without adding parentheses for ' \
       'if/then/else/end that contains unparenthesized operator method calls' do
      expect_offense(<<~RUBY)
        if 0 + 0 then 1 + 1 else 2 + 2 end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        0 + 0 ? 1 + 1 : 2 + 2
      RUBY
    end

    shared_examples 'if/then/else/end with keyword' do |keyword, options|
      it 'registers and corrects an offense with ternary operator when one of the branches of ' \
         "if/then/else/end contains `#{keyword}` keyword", *options do
        expect_offense(<<~RUBY, keyword: keyword)
          if true then %{keyword} else 7 end
          ^^^^^^^^^^^^^^{keyword}^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
        RUBY

        expect_correction(<<~RUBY)
          true ? #{keyword} : 7
        RUBY
      end
    end

    context 'Ruby <= 3.2', :ruby32, unsupported_on: :prism do
      it_behaves_like 'if/then/else/end with keyword', 'retry'
    end

    it_behaves_like 'if/then/else/end with keyword', 'break', [:ruby32, { unsupported_on: :prism }]

    it_behaves_like 'if/then/else/end with keyword', 'self'
    it_behaves_like 'if/then/else/end with keyword', 'raise'

    it 'registers and corrects an offense with ternary operator when one of the branches of ' \
       'if/then/else/end contains `next` keyword' do
      expect_offense(<<~RUBY)
        map { |line| if line.match(/^\s*#/) || line.strip.empty? then next else line end }
                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor the ternary operator (`?:`) over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        map { |line| (line.match(/^\s*#/) || line.strip.empty?) ? next : line }
      RUBY
    end

    it 'registers and corrects an offense with multi-line construct for if-then-elsif-then-end' do
      expect_offense(<<~RUBY)
        if cond1 then run elsif cond2 then maybe end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        if cond1
          run
        elsif cond2
          maybe
        end
      RUBY
    end

    it 'registers and corrects an offense with multi-line construct for ' \
       'if-then-elsif-then-else-end' do
      expect_offense(<<~RUBY)
        if cond1 then run elsif cond2 then maybe else dont end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        if cond1
          run
        elsif cond2
          maybe
        else
          dont
        end
      RUBY
    end

    it 'registers and corrects an offense with multi-line construct for ' \
       'if-then-elsif-then-elsif-then-else-end' do
      expect_offense(<<~RUBY)
        if cond1 then run elsif cond2 then maybe elsif cond3 then perhaps else dont end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        if cond1
          run
        elsif cond2
          maybe
        elsif cond3
          perhaps
        else
          dont
        end
      RUBY
    end
  end

  context 'when AlwaysCorrectToMultiline is true' do
    let(:always_correct_to_multiline) { true }

    it 'registers and corrects an offense with multi-line construct for if/then/else/end' do
      expect_offense(<<~RUBY)
        if cond then run else dont end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        if cond
          run
        else
          dont
        end
      RUBY
    end

    it 'does not register an offense for if/then/else/end with empty else' do
      expect_no_offenses('if cond then run else end')
    end

    it 'registers and corrects an offense with multi-line construct for if/then/else/end when ' \
       '`then` without body' do
      expect_offense(<<~RUBY)
        if cond then else dont end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        if cond
          nil
        else
          dont
        end
      RUBY
    end

    it 'does not register an offense for if/then/end' do
      expect_no_offenses('if cond then run end')
    end

    it 'registers and corrects an offense with multi-line construct for unless/then/else/end' do
      expect_offense(<<~RUBY)
        unless cond then run else dont end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `unless` over single-line `unless/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        unless cond
          run
        else
          dont
        end
      RUBY
    end

    it 'registers and corrects an offense with ternary operator for nested if/then/else/end' do
      expect_offense(<<~RUBY)
        if cond then foo else if cond2; bar else baz end; end
                              ^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        if cond
          foo
        else
          if cond2; bar else baz end
        end
      RUBY
    end

    it 'does not register an offense for unless/then/else/end with empty else' do
      expect_no_offenses('unless cond then run else end')
    end

    it 'does not register an offense for unless/then/end' do
      expect_no_offenses('unless cond then run end')
    end

    %w[| ^ & <=> == === =~ > >= < <= << >> + - * / % ** ~ ! != !~ && ||].each do |operator|
      it 'registers and corrects an offense with multi-line construct without adding parentheses ' \
         'when if/then/else/end is preceded by an operator' do
        expect_offense(<<~RUBY, operator: operator)
          a %{operator} if cond then run else dont end
            _{operator} ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
        RUBY

        expect_correction(<<~RUBY)
          a #{operator} if cond
            #{' ' * operator.length}   run
            #{' ' * operator.length} else
            #{' ' * operator.length}   dont
            #{' ' * operator.length} end
        RUBY
      end
    end

    shared_examples 'if/then/else/end with constructs changing precedence' do |expr|
      it 'registers and corrects an offense with multi-line construct without adding ' \
         "parentheses for if/then/else/end with `#{expr}` constructs inside inner branches" do
        expect_offense(<<~RUBY, expr: expr)
          if %{expr} then %{expr} else %{expr} end
          ^^^^{expr}^^^^^^^{expr}^^^^^^^{expr}^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
        RUBY

        expect_correction(<<~RUBY)
          if #{expr}
            #{expr}
          else
            #{expr}
          end
        RUBY
      end
    end

    it_behaves_like 'if/then/else/end with constructs changing precedence', 'puts 1'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'defined? :A'

    it_behaves_like 'if/then/else/end with constructs changing precedence', 'yield a'

    it_behaves_like 'if/then/else/end with constructs changing precedence', 'super b'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'not a'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'a and b'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'a or b'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'a = b'
    it_behaves_like 'if/then/else/end with constructs changing precedence', 'a ? b : c'

    it 'registers and corrects an offense with multi-line construct without adding parentheses ' \
       'for if/then/else/end that contains method calls with unparenthesized arguments' do
      expect_offense(<<~RUBY)
        if check 1 then run 2 else dont_run 3 end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        if check 1
          run 2
        else
          dont_run 3
        end
      RUBY
    end

    it 'registers and corrects an offense with multi-line construct without adding parentheses for ' \
       'if/then/else/end that contains method calls with parenthesized arguments' do
      expect_offense(<<~RUBY)
        if a(0) then puts(1) else yield(2) end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        if a(0)
          puts(1)
        else
          yield(2)
        end
      RUBY
    end

    it 'registers and corrects an offense with multi-line construct without adding parentheses for ' \
       'if/then/else/end that contains unparenthesized operator method calls' do
      expect_offense(<<~RUBY)
        if 0 + 0 then 1 + 1 else 2 + 2 end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        if 0 + 0
          1 + 1
        else
          2 + 2
        end
      RUBY
    end

    shared_examples 'if/then/else/end with keyword' do |keyword, options|
      it 'registers and corrects an offense with multi-line construct when one of the branches ' \
         "of if/then/else/end contains `#{keyword}` keyword", *options do
        expect_offense(<<~RUBY, keyword: keyword)
          if true then %{keyword} else 7 end
          ^^^^^^^^^^^^^^{keyword}^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
        RUBY

        expect_correction(<<~RUBY)
          if true
            #{keyword}
          else
            7
          end
        RUBY
      end
    end

    context 'Ruby <= 3.2', :ruby32, unsupported_on: :prism do
      it_behaves_like 'if/then/else/end with keyword', 'retry'
    end

    it_behaves_like 'if/then/else/end with keyword', 'break', [:ruby32, { unsupported_on: :prism }]

    it_behaves_like 'if/then/else/end with keyword', 'self'
    it_behaves_like 'if/then/else/end with keyword', 'raise'

    it 'registers and corrects an offense with multi-line construct when one of the branches of ' \
       'if/then/else/end contains `next` keyword' do
      expect_offense(<<~RUBY)
        map { |line| if line.match(/^\s*#/) || line.strip.empty? then next else line end }
                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        map { |line| if line.match(/^\s*#/) || line.strip.empty?
                       next
                     else
                       line
                     end }
      RUBY
    end

    it 'registers and corrects an offense with multi-line construct for ' \
       'if-then-elsif-then-else-end' do
      expect_offense(<<~RUBY)
        if cond1 then run elsif cond2 then maybe else dont end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        if cond1
          run
        elsif cond2
          maybe
        else
          dont
        end
      RUBY
    end

    it 'registers and corrects an offense with multi-line construct for ' \
       'if-then-elsif-then-elsif-then-else-end' do
      expect_offense(<<~RUBY)
        if cond1 then run elsif cond2 then maybe elsif cond3 then perhaps else dont end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
      RUBY

      expect_correction(<<~RUBY)
        if cond1
          run
        elsif cond2
          maybe
        elsif cond3
          perhaps
        else
          dont
        end
      RUBY
    end

    context 'when IndentationWidth differs from default' do
      let(:config_data) { cop_config_data.merge('Layout/IndentationWidth' => { 'Width' => 4 }) }

      it 'registers and corrects an offense with multi-line construct for if/then/else/end' do
        expect_offense(<<~RUBY)
          if cond then run else dont end
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Favor multi-line `if` over single-line `if/then/else/end` constructs.
        RUBY

        expect_correction(<<~RUBY)
          if cond
              run
          else
              dont
          end
        RUBY
      end
    end
  end
end
