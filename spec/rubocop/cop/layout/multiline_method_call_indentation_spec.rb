# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Layout::MultilineMethodCallIndentation, :config do
  let(:config) do
    merged = RuboCop::ConfigLoader
             .default_configuration['Layout/MultilineMethodCallIndentation']
             .merge(cop_config)
             .merge('IndentationWidth' => cop_indent)
    RuboCop::Config
      .new('Layout/MultilineMethodCallIndentation' => merged,
           'Layout/IndentationWidth' => { 'Width' => indentation_width })
  end
  let(:indentation_width) { 2 }
  let(:cop_indent) { nil } # use indentation width from Layout/IndentationWidth

  shared_examples 'common' do
    it 'accepts indented methods in LHS of []= assignment' do
      expect_no_offenses(<<~RUBY)
        a
          .b[c] = 0
      RUBY
    end

    it 'accepts indented methods inside and outside a block' do
      expect_no_offenses(<<~RUBY)
        a = b.map do |c|
          c
            .b
            .d do
              x
                .y
            end
        end
      RUBY
    end

    it 'accepts indentation relative to first receiver' do
      expect_no_offenses(<<~RUBY)
        node
          .children.map { |n| string_source(n) }.compact
          .any? { |s| preferred.any? { |d| s.include?(d) } }
      RUBY
    end

    it 'accepts indented methods in ordinary statement' do
      expect_no_offenses(<<~RUBY)
        a.
          b
      RUBY
    end

    it 'accepts no extra indentation of third line' do
      expect_no_offenses(<<~RUBY)
        a.
          b.
          c
      RUBY
    end

    it 'accepts indented methods in for body' do
      expect_no_offenses(<<~RUBY)
        for x in a
          something.
            something_else
        end
      RUBY
    end

    it 'accepts alignment inside a grouped expression' do
      expect_no_offenses(<<~RUBY)
        (a.
         b)
      RUBY
    end

    it 'accepts arithmetic operation with block inside a grouped expression' do
      expect_no_offenses(<<~RUBY)
        (
          a * b do
          end
        )
          .c
      RUBY
    end

    it 'accepts an expression where the first method spans multiple lines' do
      expect_no_offenses(<<~RUBY)
        subject.each do |item|
          result = resolve(locale) and return result
        end.a
      RUBY
    end

    it 'accepts any indentation of parameters to #[]' do
      expect_no_offenses(<<~RUBY)
        payment = Models::IncomingPayments[
                id:      input['incoming-payment-id'],
                   user_id: @user[:id]]
      RUBY
    end

    it 'accepts aligned methods when multiline method chain with a block argument and method chain' do
      expect_no_offenses(<<~RUBY)
        a(b)
          .c(
            d do
            end.f
          )
      RUBY
    end

    it "doesn't crash on unaligned multiline lambdas" do
      expect_no_offenses(<<~RUBY)
        MyClass.(my_args)
          .my_method
      RUBY
    end

    it 'does not register an offense when a keyword argument value is a method call with a block' do
      expect_no_offenses(<<~RUBY)
        Foo
          .do_something(
            key: value do
            end
          )
      RUBY
    end

    it 'accepts alignment of method with assignment and operator-like method' do
      expect_no_offenses(<<~RUBY)
        query = x.|(
          foo,
          bar
        )
      RUBY
    end

    it 'accepts method call chain starting with implicit receiver' do
      expect_no_offenses(<<~RUBY)
        def slugs(type, path_prefix)
          expanded_links_item(type)
            .reject { |item| item["base_path"].nil? }
            .map { |item| item["base_path"].gsub(%r{^#\{path_prefix}}, "") }
        end
      RUBY
    end

    it 'accepts method chain with multiline parenthesized receiver' do
      expect_no_offenses(<<~RUBY)
        (a +
         b)
          .foo
          .bar
      RUBY
    end

    it 'accepts a method chain nested inside a parenthesized argument list within a hash pair value' do
      expect_no_offenses(<<~RUBY)
        foo(
          key => Model.joins(
            Other
              .arel_table
              .join_sources
          )
        )
      RUBY
    end

    it 'accepts a method chain nested inside a grouped expression within a hash pair value' do
      expect_no_offenses(<<~RUBY)
        foo(
          key => (Other
                    .arel_table
                    .join_sources)
        )
      RUBY
    end

    it 'accepts a method chain inside a lambda body within a hash pair value' do
      expect_no_offenses(<<~RUBY)
        {
          key: -> do
            client
              .beta
              .messages
          end
        }
      RUBY
    end

    it 'accepts a method chain inside a block body within a hash pair value' do
      expect_no_offenses(<<~RUBY)
        {
          key: proc { |request|
            request
              .params
              .fetch(:page)
          }
        }
      RUBY
    end

    it 'accepts a method chain inside a `begin` body within a hash pair value' do
      expect_no_offenses(<<~RUBY)
        {
          key: begin
            settings
              .fetch(:connection)
              .fetch(:retries)
          end
        }
      RUBY
    end

    it 'accepts a method chain inside an `if` body within a hash pair value' do
      expect_no_offenses(<<~RUBY)
        {
          key: if condition
            client
              .beta
          else
            other
              .beta
          end
        }
      RUBY
    end

    it 'accepts a method chain inside a `while` body within a hash pair value' do
      expect_no_offenses(<<~RUBY)
        {
          key: while condition
            client
              .beta
          end
        }
      RUBY
    end
  end

  shared_examples 'common for aligned and indented' do
    it 'accepts even indentation of consecutive lines in typical RSpec code' do
      expect_no_offenses(<<~RUBY)
        expect { Foo.new }.
          to change { Bar.count }.
          from(1).to(2)
      RUBY
    end

    it 'registers an offense and corrects no indentation of second line' do
      expect_offense(<<~RUBY)
        a.
        b
        ^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        a.
          b
      RUBY
    end

    it 'registers an offense and corrects 3 spaces indentation of 2nd line' do
      expect_offense(<<~RUBY)
        a.
           b
           ^ Use 2 (not 3) spaces for indenting an expression spanning multiple lines.
        c.
           d
           ^ Use 2 (not 3) spaces for indenting an expression spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        a.
          b
        c.
          d
      RUBY
    end

    it 'registers an offense and corrects extra indentation of third line' do
      expect_offense(<<~RUBY)
        a.
          b.
            c
            ^ Use 2 (not 4) spaces for indenting an expression spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        a.
          b.
          c
      RUBY
    end

    it 'registers an offense and corrects the emacs ruby-mode 1.1 ' \
       'indentation of an expression in an array' do
      expect_offense(<<~RUBY)
        [
         a.
         b
         ^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
        ]
      RUBY

      expect_correction(<<~RUBY)
        [
         a.
           b
        ]
      RUBY
    end

    it 'registers an offense and corrects extra indentation of 3rd line in typical RSpec code' do
      expect_offense(<<~RUBY)
        expect { Foo.new }.
          to change { Bar.count }.
              from(1).to(2)
              ^^^^ Use 2 (not 6) spaces for indenting an expression spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        expect { Foo.new }.
          to change { Bar.count }.
          from(1).to(2)
      RUBY
    end

    it 'registers an offense and corrects proc call without a selector' do
      expect_offense(<<~RUBY)
        a
         .(args)
         ^^ Use 2 (not 1) spaces for indenting an expression spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        a
          .(args)
      RUBY
    end

    it 'registers an offense and corrects one space indentation of 2nd line' do
      expect_offense(<<~RUBY)
        a
         .b
         ^^ Use 2 (not 1) spaces for indenting an expression spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        a
          .b
      RUBY
    end

    context 'when using safe navigation operator' do
      it 'registers an offense and corrects no indentation of second line' do
        expect_offense(<<~RUBY)
          a&.
          b
          ^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
        RUBY

        expect_correction(<<~RUBY)
          a&.
            b
        RUBY
      end

      it 'registers an offense and corrects 3 spaces indentation of 2nd line' do
        expect_offense(<<~RUBY)
          a&.
             b
             ^ Use 2 (not 3) spaces for indenting an expression spanning multiple lines.
          c&.
             d
             ^ Use 2 (not 3) spaces for indenting an expression spanning multiple lines.
        RUBY

        expect_correction(<<~RUBY)
          a&.
            b
          c&.
            d
        RUBY
      end

      it 'registers an offense and corrects extra indentation of third line' do
        expect_offense(<<~RUBY)
          a&.
            b&.
              c
              ^ Use 2 (not 4) spaces for indenting an expression spanning multiple lines.
        RUBY

        expect_correction(<<~RUBY)
          a&.
            b&.
            c
        RUBY
      end

      it 'registers an offense and corrects the emacs ruby-mode 1.1 ' \
         'indentation of an expression in an array' do
        expect_offense(<<~RUBY)
          [
           a&.
           b
           ^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
          ]
        RUBY

        expect_correction(<<~RUBY)
          [
           a&.
             b
          ]
        RUBY
      end

      it 'registers an offense and corrects extra indentation of 3rd line in typical RSpec code' do
        expect_offense(<<~RUBY)
          expect { Foo.new }&.
            to change { Bar.count }&.
                from(1)&.to(2)
                ^^^^ Use 2 (not 6) spaces for indenting an expression spanning multiple lines.
        RUBY

        expect_correction(<<~RUBY)
          expect { Foo.new }&.
            to change { Bar.count }&.
            from(1)&.to(2)
        RUBY
      end

      it 'registers an offense and corrects proc call without a selector' do
        expect_offense(<<~RUBY)
          a
           &.(args)
           ^^^ Use 2 (not 1) spaces for indenting an expression spanning multiple lines.
        RUBY

        expect_correction(<<~RUBY)
          a
            &.(args)
        RUBY
      end

      it 'registers an offense and corrects one space indentation of 2nd line' do
        expect_offense(<<~RUBY)
          a
           &.b
           ^^^ Use 2 (not 1) spaces for indenting an expression spanning multiple lines.
        RUBY

        expect_correction(<<~RUBY)
          a
            &.b
        RUBY
      end

      it 'accepts aligned methods when multiline method chain with a block argument and method chain' do
        expect_no_offenses(<<~RUBY)
          a&.(b)
            .c(
              d do
              end.f
            )
        RUBY
      end

      it "doesn't crash on multiline method calls with safe navigation and assignment" do
        expect_offense(<<~RUBY)
          MyClass.
          foo&.bar = 'baz'
          ^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
        RUBY

        expect_correction(<<~RUBY)
          MyClass.
            foo&.bar = 'baz'
        RUBY
      end
    end

    it 'registers an offense for misaligned method chain after parenthesized expression' do
      expect_offense(<<~RUBY)
        def run
          (date_columns + candidate_columns).uniq
                                            .select { |column_name|
                                            ^^^^^^^ Use 2 (not 34) spaces for indenting an expression spanning multiple lines.
              castable?(column_name)
            }
            .each { |column_name|
              cast(column_name)
            }
        end
      RUBY

      expect_correction(<<~RUBY)
        def run
          (date_columns + candidate_columns).uniq
            .select { |column_name|
              castable?(column_name)
            }
            .each { |column_name|
              cast(column_name)
            }
        end
      RUBY
    end
  end

  context 'when EnforcedStyle is aligned' do
    let(:cop_config) { { 'EnforcedStyle' => 'aligned' } }

    it_behaves_like 'common'
    it_behaves_like 'common for aligned and indented'

    it 'registers an offense for a misindented method chain inside a lambda body within a hash pair value' do
      expect_offense(<<~RUBY)
        {
          key: -> do
            client
            .beta
            ^^^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
          end
        }
      RUBY

      expect_correction(<<~RUBY)
        {
          key: -> do
            client
              .beta
          end
        }
      RUBY
    end

    it "doesn't fail on unary operators" do
      expect_offense(<<~RUBY)
        def foo
          !0
          .nil?
          ^^^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          !0
            .nil?
        end
      RUBY
    end

    # We call it semantic alignment when a dot is aligned with the first dot in
    # a chain of calls, and that first dot does not begin its line.
    context 'for semantic alignment' do
      context 'when inside a hash pair without block receiver' do
        it 'accepts dot-aligned method chain inside hash pair' do
          expect_no_offenses(<<~RUBY)
            {
              key: Foo.bar
                      .baz
            }
          RUBY
        end

        it 'registers an offense and corrects a method chain after an implicit `call` inside hash pair' do
          expect_offense(<<~RUBY)
            {
              key: foo.(bar)
                .baz
                ^^^^ Align `.baz` with `.(` on line 2.
            }
          RUBY

          expect_correction(<<~RUBY)
            {
              key: foo.(bar)
                      .baz
            }
          RUBY
        end

        it 'registers an offense and corrects a method chain after an implicit `call` on a hash inside hash pair' do
          expect_offense(<<~RUBY)
            {
              key: {}.(bar)
                .baz
                ^^^^ Align `.baz` with `.(` on line 2.
            }
          RUBY

          expect_correction(<<~RUBY)
            {
              key: {}.(bar)
                     .baz
            }
          RUBY
        end

        it 'registers an offense and corrects a method chain after an implicit `call` on a multiline block inside hash pair' do
          expect_offense(<<~RUBY)
            {
              key: foo.bar do
              end.(baz)
                .qux
                ^^^^ Align `.qux` with `.(` on line 3.
            }
          RUBY

          expect_correction(<<~RUBY)
            {
              key: foo.bar do
              end.(baz)
                 .qux
            }
          RUBY
        end

        it 'accepts dot-aligned method chain with multiple chains inside hash pair' do
          expect_no_offenses(<<~RUBY)
            {
              key: Foo.bar
                      .baz
                      .qux
            }
          RUBY
        end

        it 'accepts method chain inside nested hash pair' do
          expect_no_offenses(<<~RUBY)
            {
              outer: {
                inner: Foo.bar
                          .baz
              }
            }
          RUBY
        end

        it 'accepts method chain in hash pair passed to method' do
          expect_no_offenses(<<~RUBY)
            method_call(
              key: Foo.bar
                      .baz
            )
          RUBY
        end

        it 'accepts method chain in hash pair passed to method with non-constant receiver' do
          expect_no_offenses(<<~RUBY)
            method(key: value.foo.bar
                             .baz)
          RUBY
        end

        it 'accepts method chain in hash literal with non-constant receiver' do
          expect_no_offenses(<<~RUBY)
            {
              key: value.foo.bar
                        .baz
            }
          RUBY
        end

        it 'accepts safe navigation method chain in hash pair' do
          expect_no_offenses(<<~RUBY)
            method(key: value&.foo&.bar
                             &.baz)
          RUBY
        end

        it 'registers an offense for misaligned multi-dot chain in hash pair' do
          expect_offense(<<~RUBY)
            method(key: value.foo.bar
                          .baz)
                          ^^^^ Align `.baz` with `.foo` on line 1.
          RUBY

          expect_correction(<<~RUBY)
            method(key: value.foo.bar
                             .baz)
          RUBY
        end

        it 'registers an offense for trailing dot multi-dot chain in hash pair' do
          expect_offense(<<~RUBY)
            method(key: value.foo.bar.
                             baz)
                             ^^^ Align `baz` with `value.foo.bar.` on line 1.
          RUBY

          expect_correction(<<~RUBY)
            method(key: value.foo.bar.
                        baz)
          RUBY
        end

        it 'registers an offense for misaligned method chain in hash pair' do
          expect_offense(<<~RUBY)
            {
              key: Foo.bar
                   .baz
                   ^^^^ Align `.baz` with `.bar` on line 2.
            }
          RUBY

          expect_correction(<<~RUBY)
            {
              key: Foo.bar
                      .baz
            }
          RUBY
        end
      end

      context 'when inside a hash pair in a multiline chain method call' do
        it 'accepts method chain inside hash pair passed to a chained method' do
          expect_no_offenses(<<~RUBY)
            @foo = Foo
                   .where(id: Bar.select(:id)
                     .joins(:bar)
                     .where.not(bar: { id: 123 }))
          RUBY
        end

        it 'accepts method chain inside hash pair passed to a chained method with safe navigation' do
          expect_no_offenses(<<~RUBY)
            @foo = Foo
                   &.where(id: Bar.select(:id)
                     &.joins(:bar))
          RUBY
        end

        it 'accepts method chain inside hash pair when outer chain uses trailing dot' do
          expect_no_offenses(<<~RUBY)
            @foo = Foo.
                   where(id: Bar.select(:id)
                     .joins(:bar))
          RUBY
        end

        it 'accepts multiple hash pairs with chains in the same multiline chain call' do
          expect_no_offenses(<<~RUBY)
            Foo
              .where(id: Bar.select(:id)
                .joins(:bar),
                     name: Car.find(:name)
                .strip)
          RUBY
        end

        it 'accepts method chain inside hash pair with explicit hash braces in multiline chain' do
          expect_no_offenses(<<~RUBY)
            Foo
              .where({id: Bar.select(:id)
                .joins(:bar)})
          RUBY
        end

        it 'accepts chaining after a multiline chain call with hash pair' do
          expect_no_offenses(<<~RUBY)
            Foo
              .where(id: Bar.select(:id)
                .joins(:bar))
              .order(:name)
          RUBY
        end

        it 'still registers an offense for same-line chain with hash pair' do
          expect_offense(<<~RUBY)
            Foo.where(id: Bar.select(:id)
                                    .joins(:bar))
                                    ^^^^^^ Align `.joins` with `.select` on line 1.
          RUBY

          expect_correction(<<~RUBY)
            Foo.where(id: Bar.select(:id)
                             .joins(:bar))
          RUBY
        end

        it 'accepts dot-aligned chain inside hash pair in same-line method call' do
          expect_no_offenses(<<~RUBY)
            timeseries.push(
              {
                value: timeseries_snapshots.pluck(:membership_gross_value)
                                           .compact_sum
                                           .to_f,
              },
            )
          RUBY
        end

        it 'accepts dot-aligned chain inside hash pair in standalone hash' do
          expect_no_offenses(<<~RUBY)
            {
              alpha_beta_count: @handler.retrieve_all_by(alpha: alpha)
                                        .authorized.count,
              beta_count: @handler.retrieve_all.authorized.count
            }
          RUBY
        end

        it 'accepts dot-aligned chain in hash pair inside lambda' do
          expect_no_offenses(<<~RUBY)
            filter :season, apply: lambda { |records, values, _options|
              return records if values.blank?

              records.joins(:match)
                     .where(matches: { season_id: values })
            }
          RUBY
        end
      end

      context 'when inside a hash pair with block receiver' do
        it 'accepts method chain after block inside hash pair' do
          expect_no_offenses(<<~RUBY)
            {
              key: Foo.bar { |x| x }
                      .baz
            }
          RUBY
        end

        it 'accepts method chain after do-end block inside hash pair' do
          expect_no_offenses(<<~RUBY)
            {
              key: Foo.bar do |x|
                x
              end.baz
                 .qux
            }
          RUBY
        end

        it 'registers an offense for misaligned method chain after do-end block in hash pair' do
          expect_offense(<<~RUBY)
            {
              key: Foo.bar do |x|
                x
              end.baz
                    .qux
                    ^^^^ Align `.qux` with `.baz` on line 4.
            }
          RUBY

          expect_correction(<<~RUBY)
            {
              key: Foo.bar do |x|
                x
              end.baz
                 .qux
            }
          RUBY
        end
      end

      it 'accepts method being aligned with method' do
        expect_no_offenses(<<~RUBY)
          User.all.first
              .age.to_s
        RUBY
      end

      it 'accepts methods being aligned with method that is an argument' do
        expect_no_offenses(<<~RUBY)
          authorize scope.includes(:user)
                         .where(name: 'Bob')
                         .order(:name)
        RUBY
      end

      it 'accepts methods being aligned with safe navigation method call that is an argument' do
        expect_no_offenses(<<~RUBY)
          do_something obj.foo(key: value)
                          &.bar(arg)
        RUBY
      end

      context '>= Ruby 2.7', :ruby27 do
        it 'accepts methods being aligned with method that is an argument' \
           'when using numbered parameter' do
          expect_no_offenses(<<~RUBY)
            File.read('data.yml')
                .then { YAML.safe_load _1 }
                .transform_values(&:downcase)
          RUBY
        end
      end

      context '>= Ruby 3.4', :ruby34 do
        it 'accepts methods being aligned with method that is an argument' \
           'when using `it` parameter' do
          expect_no_offenses(<<~RUBY)
            File.read('data.yml')
                .then { YAML.safe_load it }
                .transform_values(&:downcase)
          RUBY
        end
      end

      it 'accepts methods being aligned with method that is an argument in assignment' do
        expect_no_offenses(<<~RUBY)
          user = authorize scope.includes(:user)
                                .where(name: 'Bob')
                                .order(:name)
        RUBY
      end

      it 'accepts method being aligned with method in assignment' do
        expect_no_offenses(<<~RUBY)
          age = User.all.first
                    .age.to_s
        RUBY
      end

      it 'accepts aligned method even when an aref is in the chain' do
        expect_no_offenses(<<~RUBY)
          foo = '123'.a
                     .b[1]
                     .c
        RUBY
      end

      it 'accepts aligned method even when an aref is first in the chain' do
        expect_no_offenses(<<~RUBY)
          foo = '123'[1].a
                        .b
                        .c
        RUBY
      end

      it "doesn't fail on a chain of aref calls" do
        expect_no_offenses('a[1][2][3]')
      end

      it 'accepts aligned method with blocks in operation assignment' do
        expect_no_offenses(<<~RUBY)
          @comment_lines ||=
            src.comments
               .select { |c| begins_its_line?(c) }
               .map { |c| c.loc.line }
        RUBY
      end

      it 'accepts key access to hash' do
        expect_no_offenses(<<~RUBY)
          hash[key] { 10 / 0 }
            .fmap { |x| x * 3 }
        RUBY
      end

      it 'accepts 3 aligned methods' do
        expect_no_offenses(<<~RUBY)
          a_class.new(severity, location, 'message', 'CopName')
                 .severity
                 .level
        RUBY
      end

      it 'registers an offense and corrects unaligned methods' do
        expect_offense(<<~RUBY)
          User.a
            .b
            ^^ Align `.b` with `.a` on line 1.
           .c
           ^^ Align `.c` with `.a` on line 1.
        RUBY

        expect_correction(<<~RUBY)
          User.a
              .b
              .c
        RUBY
      end

      it 'registers an offense and corrects unaligned method in block body' do
        expect_offense(<<~RUBY)
          a do
            b.c
              .d
              ^^ Align `.d` with `.c` on line 2.
          end
        RUBY

        expect_correction(<<~RUBY)
          a do
            b.c
             .d
          end
        RUBY
      end

      it 'accepts nested method calls' do
        expect_no_offenses(<<~RUBY)
          expect { post :action, params: params, format: :json }.to change { Foo.bar }.by(0)
                                                                .and change { Baz.quux }.by(0)
                                                                .and raise_error(StandardError)
        RUBY
      end
    end

    it 'accepts correctly aligned methods in operands' do
      expect_no_offenses(<<~RUBY)
        1 + a
            .b
            .c + d.
                 e
      RUBY
    end

    it 'accepts correctly aligned methods in assignment' do
      expect_no_offenses(<<~RUBY)
        def investigate(processed_source)
          @modifier = processed_source
                      .tokens
                      .select { |t| t.type == :k }
                      .map(&:pos)
        end
      RUBY
    end

    it 'accepts aligned methods in if + assignment' do
      expect_no_offenses(<<~RUBY)
        KeyMap = Hash.new do |map, key|
          value = if key.respond_to?(:to_str)
            key
          else
            key.to_s.split('_').
              each { |w| w.capitalize! }.
              join('-')
          end
          keymap_mutex.synchronize { map[key] = value }
        end
      RUBY
    end

    it 'accepts indented method when there is nothing to align with' do
      expect_no_offenses(<<~RUBY)
        expect { custom_formatter_class('NonExistentClass') }
          .to raise_error(NameError)
      RUBY
    end

    it 'registers an offense and corrects one space indentation of 3rd line' do
      expect_offense(<<~RUBY)
        a
          .b
         .c
         ^^ Use 2 (not 1) spaces for indenting an expression spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        a
          .b
          .c
      RUBY
    end

    it 'accepts indented and aligned methods in binary operation' do
      # b is indented relative to a
      # .d is aligned with c
      expect_no_offenses(<<~RUBY)
        a.
          b + c
              .d
      RUBY
    end

    it 'accepts aligned methods in if condition' do
      expect_no_offenses(<<~RUBY)
        if a.
           b
          something
        end
      RUBY
    end

    it 'accepts aligned methods in a begin..end block' do
      expect_no_offenses(<<~RUBY)
        @dependencies ||= begin
          DEFAULT_DEPRUBYENCIES
            .reject { |e| e }
            .map { |e| e }
        end
      RUBY
    end

    it 'registers an offense and corrects misaligned methods in if condition' do
      expect_offense(<<~RUBY)
        if a.
            b
            ^ Align `b` with `a.` on line 1.
          something
        end
      RUBY

      expect_correction(<<~RUBY)
        if a.
           b
          something
        end
      RUBY
    end

    it 'does not check binary operations when string wrapped with backslash' do
      expect_no_offenses(<<~'RUBY')
        flash[:error] = 'Here is a string ' \
                        'That spans' <<
          'multiple lines'
      RUBY
    end

    it 'does not check binary operations when string wrapped with +' do
      expect_no_offenses(<<~RUBY)
        flash[:error] = 'Here is a string ' +
                        'That spans' <<
          'multiple lines'
      RUBY
    end

    it 'registers an offense and corrects misaligned method in []= call' do
      expect_offense(<<~RUBY)
        flash[:error] = here_is_a_string.
                        that_spans.
           multiple_lines
           ^^^^^^^^^^^^^^ Align `multiple_lines` with `here_is_a_string.` on line 1.
      RUBY

      expect_correction(<<~RUBY)
        flash[:error] = here_is_a_string.
                        that_spans.
                        multiple_lines
      RUBY
    end

    it 'registers an offense and corrects misaligned methods in unless condition' do
      expect_offense(<<~RUBY)
        unless a
        .b
        ^^ Align `.b` with `a` on line 1.
          something
        end
      RUBY

      expect_correction(<<~RUBY)
        unless a
               .b
          something
        end
      RUBY
    end

    it 'registers an offense and corrects misaligned methods in while condition' do
      expect_offense(<<~RUBY)
        while a.
            b
            ^ Align `b` with `a.` on line 1.
          something
        end
      RUBY

      expect_correction(<<~RUBY)
        while a.
              b
          something
        end
      RUBY
    end

    it 'registers an offense and corrects misaligned methods in until condition' do
      expect_offense(<<~RUBY)
        until a.
            b
            ^ Align `b` with `a.` on line 1.
          something
        end
      RUBY

      expect_correction(<<~RUBY)
        until a.
              b
          something
        end
      RUBY
    end

    it 'accepts aligned method in return' do
      expect_no_offenses(<<~RUBY)
        def a
          return b.
                 c
        end
      RUBY
    end

    it 'accepts aligned method in assignment + block + assignment' do
      expect_no_offenses(<<~RUBY)
        a = b do
          c.d = e.
                f
        end
      RUBY
    end

    it 'accepts indented methods inside numblock + assignment', :ruby27 do
      expect_no_offenses(<<~RUBY)
        result = b.map do
          _1
            .d
        end
      RUBY
    end

    it 'accepts indented methods inside itblock + assignment', :ruby34 do
      expect_no_offenses(<<~RUBY)
        result = b.map do
          it
            .d
        end
      RUBY
    end

    it 'accepts aligned methods in assignment' do
      expect_no_offenses(<<~RUBY)
        formatted_int = int_part
                        .to_s
                        .reverse
                        .gsub(/...(?=.)/, '&_')
      RUBY
    end

    it 'registers an offense and corrects misaligned methods in multiline block chain' do
      expect_offense(<<~RUBY)
        do_something.foo do
        end.bar
                    .baz
                    ^^^^ Align `.baz` with `.bar` on line 2.
      RUBY

      expect_correction(<<~RUBY)
        do_something.foo do
        end.bar
           .baz
      RUBY
    end

    it 'accepts aligned methods in multiline block chain' do
      expect_no_offenses(<<~RUBY)
        do_something.foo do
        end.bar
           .baz
      RUBY
    end

    it 'accepts aligned methods in multiline numbered block chain' do
      expect_no_offenses(<<~RUBY)
        do_something.foo do
          bar(_1)
        end.baz
           .qux
      RUBY
    end

    it 'accepts aligned methods in multiline `it` block chain', :ruby34 do
      expect_no_offenses(<<~RUBY)
        do_something.foo do
          bar(it)
        end.baz
           .qux
      RUBY
    end

    it 'accepts aligned methods in multiline block chain with safe navigation operator' do
      expect_no_offenses(<<~RUBY)
        do_something.foo do
        end&.bar
           &.baz
      RUBY
    end

    it 'accepts aligned method chain when line has multiple calls before single-line block' do
      expect_no_offenses(<<~RUBY)
        users
          .dup.sort_by { _1.name.lower }
          .page(params[:page])
          .per(PER_PAGE)
      RUBY
    end

    it 'accepts aligned method chain when line has multiple calls before single-line block with safe navigation' do
      expect_no_offenses(<<~RUBY)
        users
          &.dup&.sort_by { _1.name.lower }
          &.page(params[:page])
      RUBY
    end

    it 'accepts aligned method chain when continuation also has a block' do
      expect_no_offenses(<<~RUBY)
        users
          .dup.sort_by { _1.name }
          .select { |u| u.active? }
          .map(&:id)
      RUBY
    end

    it 'accepts aligned method chain with three calls before single-line block' do
      expect_no_offenses(<<~RUBY)
        users
          .dup.compact.sort_by { _1.name }
          .first(10)
      RUBY
    end

    it 'accepts aligned method chain when line has multiple single-line blocks before a multiline block' do
      expect_no_offenses(<<~RUBY)
        obj
          .foo { _1.a }.bar { _1.b }
          .each do |x|
          do_something(x)
        end
      RUBY
    end

    it 'accepts aligned method chain when line has multiple single-line blocks before a method call' do
      expect_no_offenses(<<~RUBY)
        obj
          .foo { _1.a }.bar { _1.b }
          .baz(x)
      RUBY
    end

    it 'accepts aligned method chain when line has multiple single-line blocks with safe navigation' do
      expect_no_offenses(<<~RUBY)
        obj
          &.foo { _1.a }&.bar { _1.b }
          &.each do |x|
          do_something(x)
        end
      RUBY
    end

    it 'registers an offense and corrects misaligned method call after multiple single-line blocks' do
      expect_offense(<<~RUBY)
        obj
          .foo { _1.a }.bar { _1.b }
            .each do |x|
            ^^^^^ Align `.each` with `.foo` on line 2.
            do_something(x)
          end
      RUBY

      expect_correction(<<~RUBY)
        obj
          .foo { _1.a }.bar { _1.b }
          .each do |x|
          do_something(x)
        end
      RUBY
    end

    it 'accepts aligned method chained after single-line block on both calls' do
      expect_no_offenses(<<~RUBY)
        (0..foo).bar { baz }
                .qux { quux }
      RUBY
    end

    it 'accepts aligned method chained after single-line block only on first call' do
      expect_no_offenses(<<~RUBY)
        (0..foo).bar { baz }
                .qux
      RUBY
    end

    it 'accepts aligned method chained after single-line block only on second call' do
      expect_no_offenses(<<~RUBY)
        (0..foo).bar
                .qux { quux }
      RUBY
    end

    it 'accepts aligned method chained after single-line block with safe navigation' do
      expect_no_offenses(<<~RUBY)
        (0..foo).bar { baz }
                &.qux { quux }
      RUBY
    end

    it 'registers an offense for misaligned method chained after single-line block on both calls' do
      expect_offense(<<~RUBY)
        (0..foo).bar { baz }
          .qux { quux }
          ^^^^ Align `.qux` with `.bar` on line 1.
      RUBY

      expect_correction(<<~RUBY)
        (0..foo).bar { baz }
                .qux { quux }
      RUBY
    end

    it 'registers an offense for misaligned method chained after single-line block only on first call' do
      expect_offense(<<~RUBY)
        (0..foo).bar { baz }
          .qux
          ^^^^ Align `.qux` with `.bar` on line 1.
      RUBY

      expect_correction(<<~RUBY)
        (0..foo).bar { baz }
                .qux
      RUBY
    end

    it 'registers an offense for misaligned method chained after single-line block only on second call' do
      expect_offense(<<~RUBY)
        (0..foo).bar
          .qux { quux }
          ^^^^ Align `.qux` with `.bar` on line 1.
      RUBY

      expect_correction(<<~RUBY)
        (0..foo).bar
                .qux { quux }
      RUBY
    end

    it 'registers an offense and corrects misaligned methods in local variable assignment' do
      expect_offense(<<~RUBY)
        a = b.c.
         d
         ^ Align `d` with `b.c.` on line 1.
      RUBY

      expect_correction(<<~RUBY)
        a = b.c.
            d
      RUBY
    end

    it 'accepts aligned methods in constant assignment' do
      expect_no_offenses(<<~RUBY)
        A = b
            .c
      RUBY
    end

    it 'accepts aligned methods in operator assignment' do
      expect_no_offenses(<<~RUBY)
        a +=
          b
          .c
      RUBY
    end

    it 'registers an offense and corrects unaligned methods in assignment' do
      expect_offense(<<~RUBY)
        bar = Foo
          .a
          ^^ Align `.a` with `Foo` on line 1.
              .b(c)
      RUBY

      expect_correction(<<~RUBY)
        bar = Foo
              .a
              .b(c)
      RUBY
    end

    it 'registers an offense and corrects method call inside hash pair value shifted left' do
      expect_offense(<<~RUBY)
        def foo
          bar(
            key: VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName
         .veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name
         ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Align `.veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name` with `VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName` on line 3.
          )
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          bar(
            key: VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName
                 .veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name
          )
        end
      RUBY
    end

    it 'registers an offense and corrects method call inside hash pair value shifted right' do
      expect_offense(<<~RUBY)
        def foo
          bar(
            key: VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName
                        .veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name
                        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Align `.veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name` with `VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName` on line 3.
          )
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          bar(
            key: VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName
                 .veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name
          )
        end
      RUBY
    end

    it 'registers an offense and corrects method call with block inside hash pair value' do
      expect_offense(<<~RUBY)
        parsed_params = refusal_advice_params.merge(
          actions: refusal_advice_params.fetch(:actions).
                      each_pair do |_, suggestions|
                      ^^^^^^^^^ Align `each_pair` with `refusal_advice_params.fetch(:actions).` on line 2.
                        suggestions.transform_values! { |v| v == 'true' }
                      end
        ).to_h
      RUBY

      expect_correction(<<~RUBY)
        parsed_params = refusal_advice_params.merge(
          actions: refusal_advice_params.fetch(:actions).
                   each_pair do |_, suggestions|
                     suggestions.transform_values! { |v| v == 'true' }
                   end
        ).to_h
      RUBY
    end

    it 'registers an offense and corrects method chain inside hash pair value' do
      expect_offense(<<~RUBY)
        def payload
          {
            type: 'action',
            params: {
              page: get_page_name,
              email: @action.member.email,
              mailing_id: @mailing_id
            }.reverse_merge(@action.form_data)
              .merge(UserLanguageISO.for(page.language))
              ^^^^^^ Align `.merge` with `.reverse_merge` on line 8.
              .tap do |params|
              ^^^^ Align `.tap` with `.reverse_merge` on line 8.
                params[:country] = country(member.country) if member.country.present?
                params[:action_bucket] = data[:bucket] if data.key? :bucket
              end
          }.deep_symbolize_keys
        end
      RUBY

      expect_correction(<<~RUBY)
        def payload
          {
            type: 'action',
            params: {
              page: get_page_name,
              email: @action.member.email,
              mailing_id: @mailing_id
            }.reverse_merge(@action.form_data)
             .merge(UserLanguageISO.for(page.language))
             .tap do |params|
               params[:country] = country(member.country) if member.country.present?
               params[:action_bucket] = data[:bucket] if data.key? :bucket
             end
          }.deep_symbolize_keys
        end
      RUBY
    end

    it 'registers an offense and corrects method call after block in hash pair value' do
      expect_offense(<<~RUBY)
        add_to_git_repo(
          initial_repo,
          "about.json" =>
            JSON
              .parse(about_json(about_url: "https://updated.site.com"))
              ^^^^^^ Align `.parse` with `JSON` on line 4.
              .tap { |h| h[:component] = true }
              ^^^^ Align `.tap` with `JSON` on line 4.
              .to_json,
              ^^^^^^^^ Align `.to_json` with `JSON` on line 4.
        )
      RUBY

      expect_correction(<<~RUBY)
        add_to_git_repo(
          initial_repo,
          "about.json" =>
            JSON
            .parse(about_json(about_url: "https://updated.site.com"))
            .tap { |h| h[:component] = true }
            .to_json,
        )
      RUBY
    end

    it 'registers an offense for method chain when dot is on same line as multiline parens' do
      expect_offense(<<~RUBY)
        (a +
         b).foo
           .bar
           ^^^^ Use 2 (not 3) spaces for indenting an expression spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        (a +
         b).foo
          .bar
      RUBY
    end

    it 'registers an offense and corrects method chain with array literal receiver' do
      expect_offense(<<~RUBY)
        def targets_for(path)
          fullpath = fullpath_for(path)
          [
            Dir.glob(fullpath),
          ].flatten
            .uniq
            ^^^^^ Align `.uniq` with `.flatten` on line 5.
            .delete_if { |entry| dot_directory?(entry) }
        end
      RUBY

      expect_correction(<<~RUBY)
        def targets_for(path)
          fullpath = fullpath_for(path)
          [
            Dir.glob(fullpath),
          ].flatten
           .uniq
           .delete_if { |entry| dot_directory?(entry) }
        end
      RUBY
    end

    it 'accepts method chain with hash literal receiver' do
      expect_no_offenses(<<~RUBY)
        { a: 1, b: 2 }.keys
                      .first
      RUBY
    end

    it 'registers an offense and corrects method chain with hash literal receiver' do
      expect_offense(<<~RUBY)
        { a: 1, b: 2 }.keys
          .first
          ^^^^^^ Align `.first` with `.keys` on line 1.
      RUBY

      expect_correction(<<~RUBY)
        { a: 1, b: 2 }.keys
                      .first
      RUBY
    end
  end

  shared_examples 'both indented* styles' do
    # We call it semantic alignment when a dot is aligned with the first dot in
    # a chain of calls, and that first dot does not begin its line. But for the
    # indented style, it doesn't come into play.
    context 'for possible semantic alignment' do
      it 'accepts indented methods' do
        expect_no_offenses(<<~RUBY)
          User.a
            .c
            .b
        RUBY
      end
    end

    it 'accepts method chain with array literal receiver' do
      expect_no_offenses(<<~RUBY)
        def targets_for(path)
          fullpath = fullpath_for(path)
          [
            Dir.glob(fullpath),
          ].flatten
            .uniq
            .delete_if { |entry| dot_directory?(entry) }
        end
      RUBY
    end
  end

  context 'when EnforcedStyle is indented_relative_to_receiver' do
    let(:cop_config) { { 'EnforcedStyle' => 'indented_relative_to_receiver' } }

    it_behaves_like 'common'
    it_behaves_like 'both indented* styles'

    it "doesn't fail on unary operators" do
      expect_offense(<<~RUBY)
        def foo
          !0
          .nil?
          ^^^^^ Indent `.nil?` 2 spaces more than `0` on line 2.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          !0
             .nil?
        end
      RUBY
    end

    it 'accepts correctly indented methods in operation' do
      expect_no_offenses(<<~RUBY)
        1 + a
              .b
              .c
      RUBY
    end

    it 'accepts correctly indented method calls after a hash access' do
      expect_no_offenses(<<~RUBY)
        hash[:key]
          .do_something
      RUBY
    end

    it 'accepts indentation of consecutive lines in typical RSpec code' do
      expect_no_offenses(<<~RUBY)
        expect { Foo.new }.to change { Bar.count }
                                .from(1).to(2)
      RUBY
    end

    it 'registers an offense and corrects no indentation of second line' do
      expect_offense(<<~RUBY)
        a.
        b
        ^ Indent `b` 2 spaces more than `a` on line 1.
      RUBY

      expect_correction(<<~RUBY)
        a.
          b
      RUBY
    end

    it 'registers an offense and corrects extra indentation of 3rd line in typical RSpec code' do
      expect_offense(<<~RUBY)
        expect { Foo.new }.
          to change { Bar.count }.
              from(1).to(2)
              ^^^^ Indent `from` 2 spaces more than `change { Bar.count }` on line 2.
      RUBY

      expect_correction(<<~RUBY)
        expect { Foo.new }.
          to change { Bar.count }.
               from(1).to(2)
      RUBY
    end

    it 'registers an offense and corrects proc call without a selector' do
      expect_offense(<<~RUBY)
        a
         .(args)
         ^^ Indent `.(` 2 spaces more than `a` on line 1.
      RUBY

      expect_correction(<<~RUBY)
        a
          .(args)
      RUBY
    end

    it 'does not register an offense when multiline method chain has expected indent width and ' \
       'the method is preceded by splat' do
      expect_no_offenses(<<~RUBY)
        [
          *foo
            .bar(
              arg)
        ]
      RUBY
    end

    it 'does not register an offense when multiline method chain with block has expected indent width and ' \
       'the method is preceded by splat' do
      expect_no_offenses(<<~RUBY)
        [
          *foo
            .bar { |arg| baz(arg) }
        ]
      RUBY
    end

    it 'does not register an offense when multiline method chain with numbered block has expected indent width and ' \
       'the method is preceded by splat' do
      expect_no_offenses(<<~RUBY)
        [
          *foo
            .bar { baz(_1) }
        ]
      RUBY
    end

    it 'does not register an offense when multiline method chain with `it` block has expected indent width and ' \
       'the method is preceded by splat', :ruby34 do
      expect_no_offenses(<<~RUBY)
        [
          *foo
            .bar { baz(it) }
        ]
      RUBY
    end

    it 'does not register an offense when multiline method chain has expected indent width and ' \
       'the method is preceded by double splat' do
      expect_no_offenses(<<~RUBY)
        [
          **foo
            .bar(
              arg)
        ]
      RUBY
    end

    it 'does not register an offense when multiline method chain with block has expected indent width and ' \
       'the method is preceded by double splat' do
      expect_no_offenses(<<~RUBY)
        [
          **foo
            .bar { |arg| baz(arg) }
        ]
      RUBY
    end

    it 'does not register an offense when multiline method chain with numbered block has expected indent width and ' \
       'the method is preceded by double splat' do
      expect_no_offenses(<<~RUBY)
        [
          **foo
            .bar { baz(_1) }
        ]
      RUBY
    end

    it 'does not register an offense when multiline method chain with `it` block has expected indent width and ' \
       'the method is preceded by double splat', :ruby34 do
      expect_no_offenses(<<~RUBY)
        [
          **foo
            .bar { baz(it) }
        ]
      RUBY
    end

    it 'accepts method chained after single-line block on both calls with receiver-relative indent' do
      expect_no_offenses(<<~RUBY)
        (0..foo).bar { baz }
                  .qux { quux }
      RUBY
    end

    it 'accepts method chained after single-line block only on first call with receiver-relative indent' do
      expect_no_offenses(<<~RUBY)
        (0..foo).bar { baz }
                  .qux
      RUBY
    end

    it 'accepts method chained after single-line block only on second call with receiver-relative indent' do
      expect_no_offenses(<<~RUBY)
        (0..foo).bar
                  .qux { quux }
      RUBY
    end

    it 'registers an offense and corrects one space indentation of 2nd line' do
      expect_offense(<<~RUBY)
        a
         .b
         ^^ Indent `.b` 2 spaces more than `a` on line 1.
      RUBY

      expect_correction(<<~RUBY)
        a
          .b
      RUBY
    end

    it 'registers an offense and corrects 3 spaces indentation of second line' do
      expect_offense(<<~RUBY)
        a.
           b
           ^ Indent `b` 2 spaces more than `a` on line 1.
        c.
           d
           ^ Indent `d` 2 spaces more than `c` on line 3.
      RUBY

      expect_correction(<<~RUBY)
        a.
          b
        c.
          d
      RUBY
    end

    it 'registers an offense and corrects extra indentation of 3rd line' do
      expect_offense(<<~RUBY)
        a.
          b.
            c
            ^ Indent `c` 2 spaces more than `a` on line 1.
      RUBY

      expect_correction(<<~RUBY)
        a.
          b.
          c
      RUBY
    end

    it 'registers an offense and corrects the emacs ruby-mode 1.1 ' \
       'indentation of an expression in an array' do
      expect_offense(<<~RUBY)
        [
         a.
         b
         ^ Indent `b` 2 spaces more than `a` on line 2.
        ]
      RUBY

      expect_correction(<<~RUBY)
        [
         a.
           b
        ]
      RUBY
    end

    it 'registers an offense and corrects method call inside hash pair value shifted left' do
      expect_offense(<<~RUBY)
        def foo
          bar(
            key: VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName
         .veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name
         ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Indent `.veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name` 2 spaces more than `VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName` on line 3.
          )
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          bar(
            key: VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName
                   .veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name
          )
        end
      RUBY
    end

    it 'registers an offense and corrects method call inside hash pair value shifted right' do
      expect_offense(<<~RUBY)
        def foo
          bar(
            key: VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName
                        .veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name
                        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Indent `.veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name` 2 spaces more than `VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName` on line 3.
          )
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          bar(
            key: VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName
                   .veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name
          )
        end
      RUBY
    end

    it 'registers an offense and corrects method call with block inside hash pair value' do
      expect_offense(<<~RUBY)
        parsed_params = refusal_advice_params.merge(
          actions: refusal_advice_params.fetch(:actions).
            each_pair do |_, suggestions|
            ^^^^^^^^^ Indent `each_pair` 2 spaces more than `refusal_advice_params` on line 2.
              suggestions.transform_values! { |v| v == 'true' }
            end
        ).to_h
      RUBY

      expect_correction(<<~RUBY)
        parsed_params = refusal_advice_params.merge(
          actions: refusal_advice_params.fetch(:actions).
                     each_pair do |_, suggestions|
                       suggestions.transform_values! { |v| v == 'true' }
                     end
        ).to_h
      RUBY
    end

    it 'registers an offense and corrects method chain inside hash pair value' do
      expect_offense(<<~RUBY)
        def payload
          {
            type: 'action',
            params: {
              page: get_page_name,
              email: @action.member.email,
              mailing_id: @mailing_id
            }.reverse_merge(@action.form_data)
              .merge(UserLanguageISO.for(page.language))
              ^^^^^^ Indent `.merge` 2 spaces more than `.reverse_merge` on line 8.
              .tap do |params|
              ^^^^ Indent `.tap` 2 spaces more than `.reverse_merge` on line 8.
                params[:country] = country(member.country) if member.country.present?
                params[:action_bucket] = data[:bucket] if data.key? :bucket
              end
          }.deep_symbolize_keys
        end
      RUBY

      expect_correction(<<~RUBY)
        def payload
          {
            type: 'action',
            params: {
              page: get_page_name,
              email: @action.member.email,
              mailing_id: @mailing_id
            }.reverse_merge(@action.form_data)
               .merge(UserLanguageISO.for(page.language))
               .tap do |params|
                 params[:country] = country(member.country) if member.country.present?
                 params[:action_bucket] = data[:bucket] if data.key? :bucket
               end
          }.deep_symbolize_keys
        end
      RUBY
    end

    it 'registers an offense and corrects method chain with block in hash pair value' do
      expect_offense(<<~RUBY)
        add_to_git_repo(
          initial_repo,
          "about.json" =>
            JSON
                .parse(about_json(about_url: "https://updated.site.com"))
                ^^^^^^ Indent `.parse` 2 spaces more than `JSON` on line 4.
                .tap { |h| h[:component] = true }
                ^^^^ Indent `.tap` 2 spaces more than `JSON` on line 4.
                .to_json,
                ^^^^^^^^ Indent `.to_json` 2 spaces more than `JSON` on line 4.
        )
      RUBY

      expect_correction(<<~RUBY)
        add_to_git_repo(
          initial_repo,
          "about.json" =>
            JSON
              .parse(about_json(about_url: "https://updated.site.com"))
              .tap { |h| h[:component] = true }
              .to_json,
        )
      RUBY
    end

    it 'registers an offense for method chain with parenthesized expression receiver' do
      expect_offense(<<~RUBY)
        def run
          (date_columns + candidate_columns).uniq
                                            .select { |column_name| castable?(column_name) }
                                            ^^^^^^^ Indent `.select` 2 spaces more than `.uniq` on line 2.
        end
      RUBY

      expect_correction(<<~RUBY)
        def run
          (date_columns + candidate_columns).uniq
                                              .select { |column_name| castable?(column_name) }
        end
      RUBY
    end

    it 'accepts correctly indented method chain with parenthesized expression receiver' do
      expect_no_offenses(<<~RUBY)
        def run
          (date_columns + candidate_columns).uniq
                                              .select { |column_name| castable?(column_name) }
                                              .each { |column_name| cast(column_name) }
        end
      RUBY
    end

    it 'registers an offense for method chain when dot is on same line as multiline parens' do
      expect_offense(<<~RUBY)
        (a +
         b).foo
           .bar
           ^^^^ Indent `.bar` 2 spaces more than `.foo` on line 2.
      RUBY

      expect_correction(<<~RUBY)
        (a +
         b).foo
             .bar
      RUBY
    end

    it 'registers an offense and corrects method chain with hash literal receiver' do
      expect_offense(<<~RUBY)
        { a: 1, b: 2 }.keys
                      .first
                      ^^^^^^ Indent `.first` 2 spaces more than `.keys` on line 1.
      RUBY

      expect_correction(<<~RUBY)
        { a: 1, b: 2 }.keys
                        .first
      RUBY
    end

    it 'accepts multi-dot method chain in hash pair passed to method' do
      expect_no_offenses(<<~RUBY)
        method(key: value.foo.bar
                      .baz)
      RUBY
    end

    context 'when inside a hash pair in a multiline chain method call' do
      it 'accepts method chain inside hash pair passed to a chained method' do
        expect_no_offenses(<<~RUBY)
          @foo = Foo
                   .where(id: Bar.select(:id)
                     .joins(:bar)
                     .where.not(bar: { id: 123 }))
        RUBY
      end

      it 'accepts method chain inside hash pair when outer chain uses trailing dot' do
        expect_no_offenses(<<~RUBY)
          @foo = Foo.
                   where(id: Bar.select(:id)
                     .joins(:bar))
        RUBY
      end

      it 'accepts multiple hash pairs with chains in the same multiline chain call' do
        expect_no_offenses(<<~RUBY)
          Foo
            .where(id: Bar.select(:id)
              .joins(:bar),
                   name: Car.find(:name)
              .strip)
        RUBY
      end

      it 'accepts chaining after a multiline chain call with hash pair' do
        expect_no_offenses(<<~RUBY)
          Foo
            .where(id: Bar.select(:id)
              .joins(:bar))
            .order(:name)
        RUBY
      end

      it 'accepts method chain inside hash pair passed to a chained method with safe navigation' do
        expect_no_offenses(<<~RUBY)
          @foo = Foo
                   &.where(id: Bar.select(:id)
                     &.joins(:bar))
        RUBY
      end

      it 'accepts method chain inside hash pair with explicit hash braces in multiline chain' do
        expect_no_offenses(<<~RUBY)
          Foo
            .where({id: Bar.select(:id)
              .joins(:bar)})
        RUBY
      end
    end
  end

  context 'when EnforcedStyle is indented' do
    let(:cop_config) { { 'EnforcedStyle' => 'indented' } }

    it_behaves_like 'common'
    it_behaves_like 'common for aligned and indented'
    it_behaves_like 'both indented* styles'

    it "doesn't fail on unary operators" do
      expect_offense(<<~RUBY)
        def foo
          !0
          .nil?
          ^^^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          !0
            .nil?
        end
      RUBY
    end

    it 'accepts indented method chained after single-line block on both calls' do
      expect_no_offenses(<<~RUBY)
        (0..foo).bar { baz }
          .qux { quux }
      RUBY
    end

    it 'accepts indented method chained after single-line block only on first call' do
      expect_no_offenses(<<~RUBY)
        (0..foo).bar { baz }
          .qux
      RUBY
    end

    it 'accepts indented method chained after single-line block only on second call' do
      expect_no_offenses(<<~RUBY)
        (0..foo).bar
          .qux { quux }
      RUBY
    end

    it 'registers an offense and corrects a method call with a single-line `do`...`end` block' do
      expect_offense(<<~RUBY)
        foo.bar do |x| x end
        .baz do |x| do_something(x) end
        ^^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY, loop: false)
        foo.bar do |x| x end
          .baz do |x| do_something(x) end
      RUBY
    end

    it 'registers an offense and corrects a method call with a block whose body ends on the line of its closing brace' do
      expect_offense(<<~RUBY)
        foo.bar
        .baz { |x|
        ^^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
          do_something(x) }
      RUBY

      expect_correction(<<~RUBY)
        foo.bar
          .baz { |x|
            do_something(x) }
      RUBY
    end

    it 'accepts correctly indented methods in operation' do
      expect_no_offenses(<<~RUBY)
        1 + a
          .b
          .c
      RUBY
    end

    it 'registers an offense and corrects 1 space indentation of 3rd line' do
      expect_offense(<<~RUBY)
        a
          .b
         .c
         ^^ Use 2 (not 1) spaces for indenting an expression spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        a
          .b
          .c
      RUBY
    end

    it 'accepts indented methods in if condition' do
      expect_no_offenses(<<~RUBY)
        if a.
            b
          something
        end
      RUBY
    end

    it 'registers an offense and corrects 0 space indentation inside square brackets' do
      expect_offense(<<~RUBY)
        foo[
          bar
          .baz
          ^^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
        ]
      RUBY

      expect_correction(<<~RUBY)
        foo[
          bar
            .baz
        ]
      RUBY
    end

    it 'registers an offense and corrects aligned methods in if condition' do
      expect_offense(<<~RUBY)
        if a.
           b
           ^ Use 4 (not 3) spaces for indenting a condition in an `if` statement spanning multiple lines.
          something
        end
      RUBY

      expect_correction(<<~RUBY)
        if a.
            b
          something
        end
      RUBY
    end

    it 'accepts normal indentation of method parameters' do
      expect_no_offenses(<<~RUBY)
        Parser::Source::Range.new(expr.source_buffer,
                                  begin_pos,
                                  begin_pos + line.length)
      RUBY
    end

    it 'accepts any indentation of method parameters' do
      expect_no_offenses(<<~RUBY)
        a(b.
            c
        .d)
      RUBY
    end

    it 'accepts normal indentation inside grouped expression' do
      expect_no_offenses(<<~RUBY)
        arg_array.size == a.size && (
          arg_array == a ||
          arg_array.map(&:children) == a.map(&:children)
        )
      RUBY
    end

    [
      %w[an if],
      %w[an unless],
      %w[a while],
      %w[an until]
    ].each do |article, keyword|
      it "accepts double indentation of #{keyword} condition" do
        expect_no_offenses(<<~RUBY)
          #{keyword} receiver.
              nil? &&
              !args.empty?
          end
        RUBY
      end

      it "registers an offense for a 2 space indentation of #{keyword} condition" do
        expect_offense(<<~RUBY)
          #{keyword} receiver
            .nil? &&
            ^^^^^ Use 4 (not 2) spaces for indenting a condition in #{article} `#{keyword}` statement spanning multiple lines.
            !args.empty?
          end
        RUBY

        expect_correction(<<~RUBY)
          #{keyword} receiver
              .nil? &&
            !args.empty?
          end
        RUBY
      end

      it "accepts indented methods in #{keyword} body" do
        expect_no_offenses(<<~RUBY)
          #{keyword} a
            something.
              something_else
          end
        RUBY
      end
    end

    %w[unless if].each do |keyword|
      it "accepts special indentation of return #{keyword} condition" do
        expect_no_offenses(<<~RUBY)
          return #{keyword} receiver.nil? &&
              !args.empty? &&
              FORBIDDEN_METHODS.include?(method_name)
        RUBY
      end
    end

    it 'registers an offense and corrects wrong indentation of for expression' do
      expect_offense(<<~RUBY)
        for n in a.
          b
          ^ Use 4 (not 2) spaces for indenting a collection in a `for` statement spanning multiple lines.
        end
      RUBY

      expect_correction(<<~RUBY)
        for n in a.
            b
        end
      RUBY
    end

    it 'accepts special indentation of for expression' do
      expect_no_offenses(<<~RUBY)
        for n in a.
            b
        end
      RUBY
    end

    shared_examples 'assignment' do |lhs|
      it "accepts indentation of assignment to #{lhs} with rhs on same line" do
        expect_no_offenses(<<~RUBY)
          #{lhs} = int_part
            .abs
            .to_s
            .reverse
            .gsub(/...(?=.)/, '&_')
            .reverse
        RUBY
      end

      it "accepts indentation of assignment to #{lhs} with newline after =" do
        expect_no_offenses(<<~RUBY)
          #{lhs} =
            int_part
              .abs
              .to_s
        RUBY
      end

      it "accepts indentation of assignment to obj.#{lhs} with newline after =" do
        expect_no_offenses(<<~RUBY)
          obj.#{lhs} =
            int_part
              .abs
              .to_s
        RUBY
      end
    end

    it_behaves_like 'assignment', 'a'
    it_behaves_like 'assignment', 'a[:key]'

    it 'registers an offense and corrects correct + unrecognized style' do
      expect_offense(<<~RUBY)
        a.
          b
        c.
            d
            ^ Use 2 (not 4) spaces for indenting an expression spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        a.
          b
        c.
          d
      RUBY
    end

    it 'registers an offense and corrects aligned operators in assignment' do
      expect_offense(<<~RUBY)
        formatted_int = int_part
                        .abs
                        ^^^^ Use 2 (not 16) spaces for indenting an expression in an assignment spanning multiple lines.
                        .reverse
                        ^^^^^^^^ Use 2 (not 16) spaces for indenting an expression in an assignment spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        formatted_int = int_part
          .abs
          .reverse
      RUBY
    end

    it 'registers an offense and corrects method call inside hash pair value using standard indentation width shifted left' do
      expect_offense(<<~RUBY)
        def foo
          bar(
            key: VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName
         .veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name
         ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use 2 (not -3) spaces for indenting an expression spanning multiple lines.
          )
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          bar(
            key: VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName
              .veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name
          )
        end
      RUBY
    end

    it 'registers an offense and corrects method call inside hash pair value using standard indentation width shifted right' do
      expect_offense(<<~RUBY)
        def foo
          bar(
            key: VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName
                        .veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name
                        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use 2 (not 12) spaces for indenting an expression spanning multiple lines.
          )
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          bar(
            key: VeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeryLongClassName
              .veeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeery_long_method_name
          )
        end
      RUBY
    end

    it 'registers an offense and corrects method call with block inside hash pair value' do
      expect_offense(<<~RUBY)
        parsed_params = refusal_advice_params.merge(
          actions: refusal_advice_params.fetch(:actions).
              each_pair do |_, suggestions|
              ^^^^^^^^^ Use 2 (not 4) spaces for indenting an expression in an assignment spanning multiple lines.
                suggestions.transform_values! { |v| v == 'true' }
              end
        ).to_h
      RUBY

      expect_correction(<<~RUBY)
        parsed_params = refusal_advice_params.merge(
          actions: refusal_advice_params.fetch(:actions).
            each_pair do |_, suggestions|
              suggestions.transform_values! { |v| v == 'true' }
            end
        ).to_h
      RUBY
    end

    it 'registers an offense and corrects method chain inside hash pair value' do
      expect_offense(<<~RUBY)
        def payload
          {
            type: 'action',
            params: {
              page: get_page_name,
              email: @action.member.email,
              mailing_id: @mailing_id
            }.reverse_merge(@action.form_data)
              .merge(UserLanguageISO.for(page.language))
              ^^^^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
              .tap do |params|
              ^^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
                params[:country] = country(member.country) if member.country.present?
                params[:action_bucket] = data[:bucket] if data.key? :bucket
              end
          }.deep_symbolize_keys
        end
      RUBY

      expect_correction(<<~RUBY)
        def payload
          {
            type: 'action',
            params: {
              page: get_page_name,
              email: @action.member.email,
              mailing_id: @mailing_id
            }.reverse_merge(@action.form_data)
                .merge(UserLanguageISO.for(page.language))
                .tap do |params|
                  params[:country] = country(member.country) if member.country.present?
                  params[:action_bucket] = data[:bucket] if data.key? :bucket
                end
          }.deep_symbolize_keys
        end
      RUBY
    end

    it 'registers an offense and corrects method chain with block in hash pair value' do
      expect_offense(<<~RUBY)
        add_to_git_repo(
          initial_repo,
          "about.json" =>
            JSON
                .parse(about_json(about_url: "https://updated.site.com"))
                ^^^^^^ Use 2 (not 4) spaces for indenting an expression spanning multiple lines.
                .tap { |h| h[:component] = true }
                ^^^^ Use 2 (not 4) spaces for indenting an expression spanning multiple lines.
                .to_json,
                ^^^^^^^^ Use 2 (not 4) spaces for indenting an expression spanning multiple lines.
        )
      RUBY

      expect_correction(<<~RUBY)
        add_to_git_repo(
          initial_repo,
          "about.json" =>
            JSON
              .parse(about_json(about_url: "https://updated.site.com"))
              .tap { |h| h[:component] = true }
              .to_json,
        )
      RUBY
    end

    it 'accepts multi-dot method chain in hash pair passed to method' do
      expect_no_offenses(<<~RUBY)
        method(key: value.foo.bar
          .baz)
      RUBY
    end

    context 'when inside a hash pair in a multiline chain method call' do
      it 'accepts method chain inside hash pair passed to a chained method' do
        expect_no_offenses(<<~RUBY)
          @foo = Foo
            .where(id: Bar.select(:id)
              .joins(:bar)
              .where.not(bar: { id: 123 }))
        RUBY
      end

      it 'accepts method chain inside hash pair when outer chain uses trailing dot' do
        expect_no_offenses(<<~RUBY)
          @foo = Foo.
            where(id: Bar.select(:id)
              .joins(:bar))
        RUBY
      end

      it 'accepts multiple hash pairs with chains in the same multiline chain call' do
        expect_no_offenses(<<~RUBY)
          Foo
            .where(id: Bar.select(:id)
              .joins(:bar),
                   name: Car.find(:name)
              .strip)
        RUBY
      end

      it 'accepts chaining after a multiline chain call with hash pair' do
        expect_no_offenses(<<~RUBY)
          Foo
            .where(id: Bar.select(:id)
              .joins(:bar))
            .order(:name)
        RUBY
      end

      it 'accepts method chain inside hash pair passed to a chained method with safe navigation' do
        expect_no_offenses(<<~RUBY)
          @foo = Foo
            &.where(id: Bar.select(:id)
              &.joins(:bar))
        RUBY
      end

      it 'accepts method chain inside hash pair with explicit hash braces in multiline chain' do
        expect_no_offenses(<<~RUBY)
          Foo
            .where({id: Bar.select(:id)
              .joins(:bar)})
        RUBY
      end
    end

    context 'when indentation width is overridden for this cop' do
      let(:cop_indent) { 7 }

      it 'accepts indented methods' do
        expect_no_offenses(<<~RUBY)
          User.a
                 .c
                 .b
        RUBY
      end

      it 'accepts correctly indented methods in operation' do
        expect_no_offenses(<<~RUBY)
          1 + a
                 .b
                 .c
        RUBY
      end

      it 'accepts indented methods in if condition' do
        expect_no_offenses(<<~RUBY)
          if a.
                   b
            something
          end
        RUBY
      end

      it 'accepts indentation of assignment' do
        expect_no_offenses(<<~RUBY)
          formatted_int = int_part
                 .abs
                 .to_s
                 .reverse
        RUBY
      end

      [
        %w[an if],
        %w[an unless],
        %w[a while],
        %w[an until]
      ].each do |article, keyword|
        it "accepts indentation of #{keyword} condition which is offset " \
           'by a single normal indentation step' do
          # normal code indentation is 2 spaces, and we have configured
          # multiline method indentation to 7 spaces
          # so in this case, 9 spaces are required
          expect_no_offenses(<<~RUBY)
            #{keyword} receiver.
                     nil? &&
                     !args.empty?
            end
          RUBY
        end

        it "registers an offense for a 4 space indentation of #{keyword} condition" do
          expect_offense(<<~RUBY)
            #{keyword} receiver
                .nil? &&
                ^^^^^ Use 9 (not 4) spaces for indenting a condition in #{article} `#{keyword}` statement spanning multiple lines.
                !args.empty?
            end
          RUBY

          expect_correction(<<~RUBY)
            #{keyword} receiver
                     .nil? &&
                !args.empty?
            end
          RUBY
        end

        it "accepts indented methods in #{keyword} body" do
          expect_no_offenses(<<~RUBY)
            #{keyword} a
              something.
                     something_else
            end
          RUBY
        end
      end
    end
  end

  context 'when EnforcedStyle is indented_relative_to_chain' do
    let(:cop_config) { { 'EnforcedStyle' => 'indented_relative_to_chain' } }

    it 'accepts a chain indented one level from the line it starts on' do
      expect_no_offenses(<<~RUBY)
        result = VeryLongReceiverName
          .call(input)
      RUBY
    end

    it 'accepts a receiver that starts on the following line' do
      expect_no_offenses(<<~RUBY)
        result =
          VeryLongReceiverName
            .call(input)
      RUBY
    end

    it 'accepts a chain on one line' do
      expect_no_offenses(<<~RUBY)
        result = VeryLongReceiverName.call(input)
      RUBY
    end

    it 'accepts an inner chain indented from the outer call' do
      expect_no_offenses(<<~RUBY)
        Foo
          .where(id: Bar.select(:id)
            .joins(:bar))
          .order(:name)
      RUBY
    end

    it 'registers an offense and corrects a dot aligned with the receiver' do
      expect_offense(<<~RUBY)
        result = VeryLongReceiverName
                 .call(input)
                 ^^^^^ Use 2 (not 9) spaces for indenting an expression in an assignment spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        result = VeryLongReceiverName
          .call(input)
      RUBY
    end

    it 'registers an offense and corrects one extra indent' do
      expect_offense(<<~RUBY)
        result = VeryLongReceiverName
            .call(input)
            ^^^^^ Use 2 (not 4) spaces for indenting an expression in an assignment spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        result = VeryLongReceiverName
          .call(input)
      RUBY
    end

    it 'registers an offense and corrects a dot on the statement column' do
      expect_offense(<<~RUBY)
        result = VeryLongReceiverName
        .call(input)
        ^^^^^ Use 2 (not 0) spaces for indenting an expression in an assignment spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        result = VeryLongReceiverName
          .call(input)
      RUBY
    end

    it 'registers an offense and corrects a dot indented from the assignment when the receiver is already on the next line' do
      expect_offense(<<~RUBY)
        result =
          VeryLongReceiverName
          .call(input)
          ^^^^^ Use 2 (not 0) spaces for indenting an expression in an assignment spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        result =
          VeryLongReceiverName
            .call(input)
      RUBY
    end

    it 'registers an offense and corrects a chain inside parentheses' do
      expect_offense(<<~RUBY)
        parent.call(
          left.cover(label)
          .or(right.cover(other_label))
          ^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
        )
      RUBY

      expect_correction(<<~RUBY)
        parent.call(
          left.cover(label)
            .or(right.cover(other_label))
        )
      RUBY
    end

    it 'registers an offense and corrects a chain passed to a dotted call' do
      expect_offense(<<~RUBY)
        scope.where(
          Order.eq(user_id)
          .or(Order.eq(other_id))
          ^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
        )
      RUBY

      expect_correction(<<~RUBY)
        scope.where(
          Order.eq(user_id)
            .or(Order.eq(other_id))
        )
      RUBY
    end

    it 'registers an offense and corrects a chain inside an outer chain argument' do
      expect_offense(<<~RUBY)
        list
          .or(table.gteq(date)
              .and(other))
              ^^^^ Use 2 (not 4) spaces for indenting an expression spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        list
          .or(table.gteq(date)
            .and(other))
      RUBY
    end

    it 'accepts a chain inside an outer chain argument indented from that chain' do
      expect_no_offenses(<<~RUBY)
        list
          .or(table.gteq(date)
            .and(other))
      RUBY
    end

    it 'registers an offense and corrects a dot on the receiver column inside parentheses' do
      expect_offense(<<~RUBY)
        outer(
          document
          .pages
          ^^^^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
          .reject { |page| page.empty? }
          ^^^^^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
        )
      RUBY

      expect_correction(<<~RUBY)
        outer(
          document
            .pages
            .reject { |page| page.empty? }
        )
      RUBY
    end

    it 'registers an offense and corrects a multiline block inside parentheses' do
      expect_offense(<<~RUBY)
        outer(
          document
          .reject { |page|
          ^^^^^^^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
            page.empty?
          }
        )
      RUBY

      expect_correction(<<~RUBY)
        outer(
          document
            .reject { |page|
              page.empty?
            }
        )
      RUBY
    end

    it 'accepts a hash value chain indented from the line it starts on' do
      expect_no_offenses(<<~RUBY)
        settings = {
          'primary' => {
            kind: 'note'
          }.merge(first)
            .merge(second)
        }
      RUBY
    end

    it 'registers an offense and corrects a hash value chain indented from the key' do
      expect_offense(<<~RUBY)
        settings = {
          'primary' => {
            kind: 'note'
          }.merge(first)
              .merge(second)
              ^^^^^^ Use 2 (not 4) spaces for indenting an expression in an assignment spanning multiple lines.
        }
      RUBY

      expect_correction(<<~RUBY)
        settings = {
          'primary' => {
            kind: 'note'
          }.merge(first)
            .merge(second)
        }
      RUBY
    end

    it 'accepts safe navigation indented from the line the chain starts on' do
      expect_no_offenses(<<~RUBY)
        result = VeryLongReceiverName
          &.call(input)

        outer(
          document
            &.pages
            &.reject { |page| page.empty? }
        )
      RUBY
    end

    it 'registers an offense and corrects safe navigation aligned with the receiver' do
      expect_offense(<<~RUBY)
        result = VeryLongReceiverName
                 &.call(input)
                 ^^^^^^ Use 2 (not 9) spaces for indenting an expression in an assignment spanning multiple lines.
      RUBY

      expect_correction(<<~RUBY)
        result = VeryLongReceiverName
          &.call(input)
      RUBY
    end

    it 'registers an offense and corrects a dot aligned with the name after !' do
      expect_offense(<<~RUBY)
        def check
          !running
           .empty?
           ^^^^^^^ Use 2 (not 1) spaces for indenting an expression spanning multiple lines.
        end
      RUBY

      expect_correction(<<~RUBY)
        def check
          !running
            .empty?
        end
      RUBY
    end

    it 'accepts a dot indented from the line that starts with !' do
      expect_no_offenses(<<~RUBY)
        def check
          !running
            .empty?
            .select { |item| item.ready? }
        end
      RUBY
    end

    it 'registers an offense and corrects a grouped expression' do
      expect_offense(<<~RUBY)
        (
          a.
          b
          ^ Use 2 (not 0) spaces for indenting an expression spanning multiple lines.
        )
      RUBY

      expect_correction(<<~RUBY)
        (
          a.
            b
        )
      RUBY
    end

    it 'accepts a dot indented from the receiver on a while line' do
      expect_no_offenses(<<~RUBY)
        while receiver
                .nil?
          something
        end
      RUBY
    end

    it 'registers an offense for a dot that sits on the while body' do
      expect_offense(<<~RUBY)
        while receiver
          .nil?
          ^^^^^ Indent `.nil?` 2 spaces more than `receiver` on line 1.
          something
        end
      RUBY

      expect_correction(<<~RUBY)
        while receiver
                .nil?
          something
        end
      RUBY
    end

    it 'accepts a dot indented from the receiver on an if line' do
      expect_no_offenses(<<~RUBY)
        if receiver
             .nil?
          something
        end
      RUBY
    end

    it 'accepts one indentation when the receiver starts on the line after if' do
      expect_no_offenses(<<~RUBY)
        if (record =
              receiver
                .nil?)
          something
        end
      RUBY
    end

    it 'accepts a dot indented from the receiver on an unless line' do
      expect_no_offenses(<<~RUBY)
        unless receiver
                 .nil?
          something
        end
      RUBY
    end

    it 'accepts one indentation when the receiver starts on the line after unless' do
      expect_no_offenses(<<~RUBY)
        unless (record =
                  receiver
                    .nil?)
          something
        end
      RUBY
    end

    it 'registers an offense for a dot that sits on the unless body' do
      expect_offense(<<~RUBY)
        unless receiver
          .nil?
          ^^^^^ Indent `.nil?` 2 spaces more than `receiver` on line 1.
          something
        end
      RUBY

      expect_correction(<<~RUBY)
        unless receiver
                 .nil?
          something
        end
      RUBY
    end

    context 'when indentation width is overridden for this cop' do
      let(:cop_indent) { 4 }

      it 'accepts a chain indented by the configured width' do
        expect_no_offenses(<<~RUBY)
          result = VeryLongReceiverName
              .call(input)
        RUBY
      end

      it 'registers an offense when the chain uses the default width' do
        expect_offense(<<~RUBY)
          result = VeryLongReceiverName
            .call(input)
            ^^^^^ Use 4 (not 2) spaces for indenting an expression in an assignment spanning multiple lines.
        RUBY

        expect_correction(<<~RUBY)
          result = VeryLongReceiverName
              .call(input)
        RUBY
      end
    end
  end
end
