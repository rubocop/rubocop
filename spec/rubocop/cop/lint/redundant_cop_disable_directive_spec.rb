# frozen_string_literal: true

require 'rubocop/cop/legacy/corrector'

RSpec.describe RuboCop::Cop::Lint::RedundantCopDisableDirective, :config do
  describe '.check' do
    let(:offenses) { [] }
    let(:cop) { cop_class.new(config, cop_options, offenses) }

    context 'when there are no disabled lines' do
      let(:source) { '' }

      it 'returns no offense' do
        expect_no_offenses(source)
      end
    end

    context 'when there are disabled lines' do
      context 'and there are no offenses' do
        context 'and a comment disables' do
          context 'a cop that is disabled in the config' do
            let(:other_cops) { { 'Metrics/MethodLength' => { 'Enabled' => false } } }

            let(:offenses) do
              [
                RuboCop::Cop::Offense.new(:convention,
                                          FakeLocation.new(line: 7, column: 0),
                                          'Method has too many lines.',
                                          'Metrics/MethodLength')
              ]
            end

            it 'returns an offense when disabling same cop' do
              expect_offense(<<~RUBY)
                # rubocop:disable Metrics/MethodLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
              RUBY

              expect_correction('')
            end

            it 'removes a standalone directive together with its `--` reason' do
              expect_offense(<<~RUBY)
                # rubocop:disable Metrics/MethodLength -- kept for documentation purposes
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
              RUBY

              expect_correction('')
            end

            describe 'when that cop was previously enabled' do
              it 'returns no offense' do
                expect_no_offenses(<<~RUBY)
                  # rubocop:enable Metrics/MethodLength
                  foo
                  # rubocop:disable Metrics/MethodLength
                RUBY
              end
            end

            describe 'when followed by a matching `enable` with no code after it' do
              it 'also removes the orphaned `enable`, since it no longer restores anything' do
                expect_offense(<<~RUBY)
                  # rubocop:disable Metrics/MethodLength
                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
                  foo
                  # rubocop:enable Metrics/MethodLength
                RUBY

                expect_correction(<<~RUBY)
                  foo
                RUBY
              end
            end

            describe 'when followed by a matching `enable` with code after it' do
              it 'removes only the `disable`, leaving the `enable` since it still protects real code' do
                expect_offense(<<~RUBY)
                  # rubocop:disable Metrics/MethodLength
                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
                  foo
                  # rubocop:enable Metrics/MethodLength
                  bar
                RUBY

                expect_correction(<<~RUBY)
                  foo
                  # rubocop:enable Metrics/MethodLength
                  bar
                RUBY
              end
            end

            describe 'when followed by a matching `enable` with a comment after it' do
              it 'keeps the `enable`, since cops that check comments still depend on it' do
                expect_offense(<<~RUBY)
                  # rubocop:disable Metrics/MethodLength
                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
                  foo
                  # rubocop:enable Metrics/MethodLength
                  # trailing comment
                RUBY

                expect_correction(<<~RUBY)
                  foo
                  # rubocop:enable Metrics/MethodLength
                  # trailing comment
                RUBY
              end
            end

            describe 'when the matching `enable` also names another cop' do
              let(:offenses) do
                [
                  RuboCop::Cop::Offense.new(:convention,
                                            FakeLocation.new(line: 2, column: 0),
                                            'Class has too many lines.',
                                            'Metrics/ClassLength')
                ]
              end

              it 'keeps the `enable`, since it still closes the other cop\'s `disable`' do
                expect_offense(<<~RUBY)
                  # rubocop:disable Metrics/ClassLength
                  foo
                  # rubocop:disable Metrics/MethodLength
                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
                  # rubocop:enable Metrics/ClassLength, Metrics/MethodLength
                RUBY

                expect_correction(<<~RUBY)
                  # rubocop:disable Metrics/ClassLength
                  foo
                  # rubocop:enable Metrics/ClassLength, Metrics/MethodLength
                RUBY
              end
            end

            describe 'when the matching `enable` is malformed' do
              it 'leaves the `enable` alone, since `Lint/CopDirectiveSyntax` reports it' do
                expect_offense(<<~RUBY)
                  # rubocop:disable Metrics/MethodLength
                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
                  foo
                  # rubocop:enable Metrics/MethodLength keep this note
                RUBY

                expect_correction(<<~RUBY)
                  foo
                  # rubocop:enable Metrics/MethodLength keep this note
                RUBY
              end
            end

            describe 'if that cop has offenses' do
              it 'returns an offense' do
                expect_offense(<<~RUBY)
                  # rubocop:disable Metrics/MethodLength
                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
                RUBY

                expect_correction('')
              end
            end
          end

          context 'a cop that is disabled in the config, around `push`/`pop` blocks' do
            let(:other_cops) { { 'Metrics/MethodLength' => { 'Enabled' => false } } }

            it 'returns no offense for a single block' do
              expect_no_offenses(<<~RUBY)
                # rubocop:push -Style/For
                foo
                # rubocop:pop
              RUBY
            end

            it 'returns no offense for repeated blocks' do
              expect_no_offenses(<<~RUBY)
                # rubocop:push -Style/For
                foo
                # rubocop:pop

                # rubocop:push -Style/For
                bar
                # rubocop:pop
              RUBY
            end
          end

          context 'a cop that is disabled in the config when preview is enabled' do
            let(:all_cops_config) { super().merge('Preview' => true) }

            context 'when the preview defaults disable it' do
              let(:other_cops) { { 'Metrics/MethodLength' => { 'Enabled' => false } } }

              it 'returns no offense, since the directive is needed again without preview' do
                expect_no_offenses(<<~RUBY)
                  # rubocop:disable Metrics/MethodLength
                  foo
                  # rubocop:enable Metrics/MethodLength
                RUBY
              end
            end

            context 'when the preview defaults leave it enabled' do
              let(:other_cops) { { 'Style/For' => { 'Enabled' => false } } }

              it 'returns an offense' do
                expect_offense(<<~RUBY)
                  # rubocop:disable Style/For
                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Style/For`.
                  foo
                RUBY
              end
            end
          end

          context 'a cop that is pending in the config' do
            let(:other_cops) { { 'Metrics/MethodLength' => { 'Enabled' => 'pending' } } }

            it 'returns no offense when the pending cop does not run' do
              expect_no_offenses(<<~RUBY)
                # rubocop:disable Metrics/MethodLength
                foo
              RUBY
            end

            context 'when pending cops are enabled via `NewCops: enable`' do
              let(:other_cops) do
                {
                  'AllCops' => { 'NewCops' => 'enable' },
                  'Metrics/MethodLength' => { 'Enabled' => 'pending' }
                }
              end

              it 'returns an offense' do
                expect_offense(<<~RUBY)
                  # rubocop:disable Metrics/MethodLength
                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
                  foo
                RUBY
              end
            end
          end

          context 'a cop that is excluded with `--except`' do
            let(:cop_options) { { except: ['Metrics/MethodLength'] } }

            it 'returns no offense' do
              expect_no_offenses(<<~RUBY)
                # rubocop:disable Metrics/MethodLength
                foo
              RUBY
            end

            it 'returns an offense for another cop' do
              expect_offense(<<~RUBY)
                # rubocop:disable Metrics/ClassLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/ClassLength`.
                foo
              RUBY
            end

            it 'returns no offense for its department' do
              expect_no_offenses(<<~RUBY)
                # rubocop:disable Metrics
                foo
              RUBY
            end

            it 'returns no offense for all cops' do
              expect_no_offenses(<<~RUBY)
                # rubocop:disable all
                foo
              RUBY
            end
          end

          context 'a cop whose department is excluded with `--except`' do
            let(:cop_options) { { except: ['Metrics'] } }

            it 'returns no offense' do
              expect_no_offenses(<<~RUBY)
                # rubocop:disable Metrics/MethodLength
                foo
              RUBY
            end
          end

          context 'a department that is disabled in the config' do
            let(:config) do
              RuboCop::Config.new('Metrics' => { 'Enabled' => false })
            end

            it 'returns an offense when same department is disabled' do
              expect_offense(<<~RUBY)
                # rubocop:disable Metrics
                ^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics` department.
              RUBY

              expect_correction('')
            end

            it 'returns an offense when cop from this department is disabled' do
              expect_offense(<<~RUBY)
                # rubocop:disable Metrics/MethodLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
              RUBY

              expect_correction('')
            end
          end

          context 'one cop' do
            it 'returns an offense' do
              expect_offense(<<~RUBY)
                # rubocop:disable Metrics/MethodLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
              RUBY

              expect_correction('')
            end
          end

          context 'an unknown cop' do
            it 'returns an offense without removing the directive' do
              expect_offense(<<~RUBY)
                # rubocop:disable UnknownCop
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `UnknownCop` (unknown cop).
              RUBY

              expect_no_corrections
            end
          end

          context 'an unknown cop alongside a cop with offenses' do
            let(:offenses) do
              [
                RuboCop::Cop::Offense.new(:convention,
                                          FakeLocation.new(line: 2, column: 0),
                                          'Method has too many lines.',
                                          'Metrics/MethodLength')
              ]
            end

            it 'returns an offense without removing the unknown cop from the directive' do
              expect_offense(<<~RUBY)
                # rubocop:disable UnknownCop, Metrics/MethodLength
                                  ^^^^^^^^^^ Unnecessary disabling of `UnknownCop` (unknown cop).
                def m; end
              RUBY

              expect_no_corrections
            end
          end

          context 'when using a directive comment after a non-directive comment' do
            it 'returns an offense' do
              expect_offense(<<~RUBY)
                # not very long comment # rubocop:disable Layout/LineLength
                                        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Layout/LineLength`.
              RUBY

              expect_correction(<<~RUBY)
                # not very long comment
              RUBY
            end
          end

          context 'itself and another cop' do
            context 'disabled on the same range' do
              it 'returns no offense' do
                expect_no_offenses(<<~RUBY)
                  # rubocop:disable Lint/RedundantCopDisableDirective, Metrics/ClassLength
                RUBY
              end
            end

            context 'disabled on different ranges' do
              it 'returns no offense' do
                expect_no_offenses(<<~RUBY)
                  # rubocop:disable Lint/RedundantCopDisableDirective
                  # rubocop:disable Metrics/ClassLength
                RUBY
              end
            end

            context 'and the other cop is disabled a second time' do
              let(:source) do
                ['# rubocop:disable Lint/RedundantCopDisableDirective',
                 '# rubocop:disable Metrics/ClassLength',
                 '# rubocop:disable Metrics/ClassLength'].join("\n")
              end

              it 'returns no offense' do
                expect_no_offenses(source)
              end
            end
          end

          context 'multiple cops' do
            it 'returns an offense' do
              expect_offense(<<~RUBY.gsub("<\n", '')) # Wrap lines & avoid issue with JRuby
                # rubocop:disable Metrics/MethodLength, Metrics/ClassLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ <
                Unnecessary disabling of `Metrics/ClassLength`, `Metrics/MethodLength`.
              RUBY

              expect_correction('')
            end
          end

          context 'multiple cops, and one of them has offenses' do
            let(:offenses) do
              [
                RuboCop::Cop::Offense.new(:convention,
                                          FakeLocation.new(line: 7, column: 0),
                                          'Class has too many lines.',
                                          'Metrics/ClassLength')
              ]
            end

            it 'returns an offense' do
              expect_offense(<<~RUBY.gsub("<\n", '')) # Wrap lines & avoid issue with JRuby
                # rubocop:disable Metrics/MethodLength, Metrics/ClassLength, Lint/Debugger, <
                Lint/AmbiguousOperator
                                  ^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
                                                                             ^^^^^^^^^^^^^ Unnecessary disabling of `Lint/Debugger`.
                                                                                            <
                ^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Lint/AmbiguousOperator`.
              RUBY
              expect_correction(<<~RUBY)
                # rubocop:disable Metrics/ClassLength
              RUBY
            end
          end

          context 'multiple cops, and the leftmost one has no offenses' do
            let(:offenses) do
              [
                RuboCop::Cop::Offense.new(:convention,
                                          FakeLocation.new(line: 7, column: 0),
                                          'Method has too many lines.',
                                          'Metrics/MethodLength')
              ]
            end

            it 'returns an offense' do
              expect_offense(<<~RUBY)
                # rubocop:disable Metrics/ClassLength, Metrics/MethodLength
                                  ^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/ClassLength`.
              RUBY

              expect_correction(<<~RUBY)
                # rubocop:disable Metrics/MethodLength
              RUBY
            end
          end

          context 'multiple cops, where a redundant one shares a prefix with a non-redundant one' do
            let(:offenses) do
              [
                RuboCop::Cop::Offense.new(:convention,
                                          FakeLocation.new(line: 7, column: 0),
                                          'Ambiguous operator precedence.',
                                          'Lint/AmbiguousOperatorPrecedence')
              ]
            end

            it 'locates and removes the right cop name' do
              expect_offense(<<~RUBY.gsub("<\n", '')) # Wrap lines & avoid issue with JRuby
                # rubocop:disable Lint/AmbiguousOperatorPrecedence, Lint/AmbiguousOperator
                                                                    ^^^^^^^^^^^^^^^^^^^^^^ <
                Unnecessary disabling of `Lint/AmbiguousOperator`.
              RUBY

              expect_correction(<<~RUBY)
                # rubocop:disable Lint/AmbiguousOperatorPrecedence
              RUBY
            end
          end

          context 'multiple cops, with abbreviated names' do
            include_context 'mock console output'

            context 'one of them has offenses' do
              let(:offenses) do
                [
                  RuboCop::Cop::Offense.new(:convention,
                                            FakeLocation.new(line: 4, column: 0),
                                            'Method has too many lines.',
                                            'Metrics/MethodLength')
                ]
              end

              it 'returns an offense' do
                expect_offense(<<~RUBY)
                  puts 1
                  # rubocop:disable MethodLength, ClassLength, Debugger
                                                  ^^^^^^^^^^^ Unnecessary disabling of `Metrics/ClassLength`.
                                                               ^^^^^^^^ Unnecessary disabling of `Lint/Debugger`.
                  #
                  # offense here
                RUBY

                expect_correction(<<~RUBY)
                  puts 1
                  # rubocop:disable MethodLength
                  #
                  # offense here
                RUBY

                expect($stderr.string).to eq(<<~OUTPUT)
                  (string): Warning: no department given for MethodLength.
                  (string): Warning: no department given for ClassLength.
                  (string): Warning: no department given for Debugger.
                  (string): Warning: no department given for MethodLength.
                OUTPUT
              end
            end
          end

          context 'comment is not at the beginning of the file' do
            context 'and not all cops have offenses' do
              let(:offenses) do
                [
                  RuboCop::Cop::Offense.new(:convention,
                                            FakeLocation.new(line: 4, column: 0),
                                            'Method has too many lines.',
                                            'Metrics/MethodLength')
                ]
              end

              it 'returns an offense' do
                expect_offense(<<~RUBY)
                  puts 1
                  # rubocop:disable Metrics/MethodLength, Metrics/ClassLength
                                                          ^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/ClassLength`.
                  #
                  # offense here
                RUBY

                expect_correction(<<~RUBY)
                  puts 1
                  # rubocop:disable Metrics/MethodLength
                  #
                  # offense here
                RUBY
              end
            end
          end

          context 'a `disable-next` directive' do
            it 'returns an offense and removes the whole comment' do
              expect_offense(<<~RUBY)
                # rubocop:disable-next Metrics/MethodLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
                def foo
                  puts 1
                end
              RUBY

              expect_correction(<<~RUBY)
                def foo
                  puts 1
                end
              RUBY
            end

            it 'returns an offense for a detached directive' do
              expect_offense(<<~RUBY)
                puts 1
                # rubocop:disable-next Metrics/MethodLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
              RUBY

              expect_correction(<<~RUBY)
                puts 1
              RUBY
            end

            it 'returns one offense per duplicate stacked directive' do
              expect_offense(<<~RUBY)
                # rubocop:disable-next Metrics/MethodLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
                # rubocop:disable-next Metrics/MethodLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
                def foo
                  puts 1
                end
              RUBY
            end

            it 'returns an offense without correcting a misplaced EOL directive' do
              expect_offense(<<~RUBY)
                puts 1 # rubocop:disable-next Metrics/MethodLength
                       ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
              RUBY

              expect_no_corrections
            end

            it 'returns an offense for a detached `next` directive' do
              expect_offense(<<~RUBY)
                puts 1
                # rubocop:next -Metrics/MethodLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
              RUBY

              expect_correction(<<~RUBY)
                puts 1
              RUBY
            end

            it 'returns an offense without correcting a misplaced EOL `next` directive' do
              expect_offense(<<~RUBY)
                puts 1 # rubocop:next -Metrics/MethodLength
                       ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
              RUBY

              expect_no_corrections
            end

            it 'removes a detached `next` directive with several signed arguments entirely' do
              expect_offense(<<~RUBY)
                puts 1
                # rubocop:next -Metrics/MethodLength +Metrics/AbcSize
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/AbcSize`, `Metrics/MethodLength`.
              RUBY

              expect_correction(<<~RUBY)
                puts 1
              RUBY
            end

            it 'returns an offense with an enabling message for a detached `enable-next`' do
              expect_offense(<<~RUBY)
                puts 1
                # rubocop:enable-next Metrics/MethodLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary enabling of `Metrics/MethodLength`.
              RUBY

              expect_correction(<<~RUBY)
                puts 1
              RUBY
            end

            it 'does not analyze attached `next` arguments for redundancy, aligned with `push`' do
              expect_no_offenses(<<~RUBY)
                # rubocop:next -Metrics/MethodLength
                def foo
                  puts 1
                end
              RUBY
            end
          end

          context 'a cop qualified with the wrong department' do
            it 'returns an offense suggesting the correctly-namespaced cop' do
              expect_offense(<<~RUBY)
                # rubocop:disable Style/Void
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Style/Void` (did you mean `Lint/Void`?).
              RUBY

              expect_no_corrections
            end
          end

          context 'misspelled cops' do
            it 'returns an offense' do
              message = 'Unnecessary disabling of `KlassLength` (unknown ' \
                        'cop), `Metrics/MethodLenght` (did you mean ' \
                        '`Metrics/MethodLength`?).'

              expect_offense(<<~RUBY)
                # rubocop:disable Metrics/MethodLenght, KlassLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ #{message}
              RUBY

              expect_no_corrections
            end

            context 'when the department starts with a lowercase letter' do
              it 'registers an offense' do
                expect_offense(<<~RUBY)
                  # rubocop:disable lint/SelfAssignment
                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `lint/SelfAssignment` (did you mean `Lint/SelfAssignment`?).
                RUBY

                expect_no_corrections
              end
            end

            context 'when the cop starts with a lowercase letter' do
              it 'registers an offense' do
                expect_offense(<<~RUBY)
                  # rubocop:disable Lint/selfAssignment
                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Lint/selfAssignment` (did you mean `Lint/SelfAssignment`?).
                RUBY

                expect_no_corrections
              end
            end
          end

          context 'all cops' do
            it 'returns an offense' do
              expect_offense(<<~RUBY)
                # rubocop : disable all
                ^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of all cops.
              RUBY

              expect_correction('')
            end
          end

          context 'itself and all cops' do
            context 'disabled on different ranges' do
              let(:source) do
                ['# rubocop:disable Lint/RedundantCopDisableDirective',
                 '# rubocop:disable all'].join("\n")
              end

              it 'returns no offense' do
                expect_no_offenses(source)
              end
            end
          end
        end
      end

      context 'and there is a multi-line offense' do
        let(:offenses) do
          [
            RuboCop::Cop::Offense.new(:convention,
                                      FakeLocation.new(line: 1, column: 8, last_line: 2),
                                      'Avoid parameter lists longer than 5 parameters.',
                                      'Metrics/ParameterLists')
          ]
        end

        it 'returns no offense for a directive on a later line of the offense' do
          expect_no_offenses(<<~RUBY)
            def foo(a:, b:, c:,
                    d:, e:, f:) # rubocop:disable Metrics/ParameterLists
            end
          RUBY
        end

        it 'returns an offense for a directive on a line past the offense' do
          expect_offense(<<~RUBY)
            def foo(a:, b:, c:,
                    d:, e:, f:)
              do_something # rubocop:disable Metrics/ParameterLists
                           ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/ParameterLists`.
            end
          RUBY
        end
      end

      context 'and a `disable-next` directive suppresses an offense in its statement' do
        let(:offenses) do
          [
            RuboCop::Cop::Offense.new(:convention,
                                      FakeLocation.new(line: 2, column: 0, last_line: 4),
                                      'Method has too many lines.',
                                      'Metrics/MethodLength')
          ]
        end

        it 'returns no offense' do
          expect_no_offenses(<<~RUBY)
            # rubocop:disable-next Metrics/MethodLength
            def foo
              puts 1
            end
          RUBY
        end
      end

      context 'and there are two offenses' do
        let(:message) { 'Replace class var @@class_var with a class instance var.' }
        let(:cop_name) { 'Style/ClassVars' }
        let(:offenses) do
          offense_lines.map do |line|
            RuboCop::Cop::Offense.new(:convention,
                                      FakeLocation.new(line: line, column: 3),
                                      message,
                                      cop_name)
          end
        end

        context 'and a comment disables' do
          context 'one cop twice' do
            let(:offense_lines) { [3, 8] }

            it 'returns an offense' do
              expect_offense(<<~RUBY)
                class One
                  # rubocop:disable Style/ClassVars
                  @@class_var = 1  # offense here
                end

                class Two
                  # rubocop:disable Style/ClassVars
                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Style/ClassVars`.
                  @@class_var = 2  # offense and here
                  # rubocop:enable Style/ClassVars
                end
              RUBY

              expect_correction(<<~RUBY)
                class One
                  # rubocop:disable Style/ClassVars
                  @@class_var = 1  # offense here
                end

                class Two
                  @@class_var = 2  # offense and here
                  # rubocop:enable Style/ClassVars
                end
              RUBY
            end
          end

          context 'one cop twice in a row, closed by a single `enable`' do
            let(:offense_lines) { [2, 4] }

            it 'removes only the inner `disable` and keeps the `enable` that closes the outer one' do
              expect_offense(<<~RUBY)
                # rubocop:disable Style/ClassVars
                @@class_var = 1
                # rubocop:disable Style/ClassVars
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Style/ClassVars`.
                @@class_var = 2
                # rubocop:enable Style/ClassVars
              RUBY

              expect_correction(<<~RUBY)
                # rubocop:disable Style/ClassVars
                @@class_var = 1
                @@class_var = 2
                # rubocop:enable Style/ClassVars
              RUBY
            end
          end

          context 'one cop and then all cops' do
            let(:offense_lines) { [4] }

            it 'returns an offense' do
              expect_offense(<<~RUBY)
                class One
                  # rubocop:disable Style/ClassVars
                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Style/ClassVars`.
                  # rubocop:disable all
                  @@class_var = 1
                  # offense here
                end
              RUBY

              expect_correction(<<~RUBY)
                class One
                  # rubocop:disable all
                  @@class_var = 1
                  # offense here
                end
              RUBY
            end
          end
        end
      end

      context 'and there is an offense' do
        let(:offenses) do
          [
            RuboCop::Cop::Offense.new(:convention,
                                      FakeLocation.new(line: 3, column: 0),
                                      'Tab detected.',
                                      'Layout/IndentationStyle')
          ]
        end

        context 'and a comment disables' do
          context 'that cop' do
            let(:source) { '# rubocop:disable Layout/IndentationStyle' }

            it 'returns no offense' do
              expect_no_offenses(source)
            end
          end

          context 'that cop twice in a row before the offense' do
            it 'returns an offense only for the repeated directive' do
              expect_offense(<<~RUBY)
                # rubocop:disable Layout/IndentationStyle
                # rubocop:disable Layout/IndentationStyle
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Layout/IndentationStyle`.
                # 3, offense here
                # rubocop:enable Layout/IndentationStyle
              RUBY

              expect_correction(<<~RUBY)
                # rubocop:disable Layout/IndentationStyle
                # 3, offense here
                # rubocop:enable Layout/IndentationStyle
              RUBY
            end
          end

          context 'that cop but on other lines' do
            it 'returns an offense' do
              expect_offense(<<~RUBY)
                # 1
                # 2
                # 3, offense here
                # 4
                # rubocop:disable Layout/IndentationStyle
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Layout/IndentationStyle`.
                #
                # rubocop:enable Layout/IndentationStyle
              RUBY

              expect_correction(<<~RUBY)
                # 1
                # 2
                # 3, offense here
                # 4
                #
                # rubocop:enable Layout/IndentationStyle
              RUBY
            end
          end

          context 'all cops' do
            let(:source) { '# rubocop : disable all' }

            it 'returns no offense' do
              expect_no_offenses(source)
            end
          end
        end
      end
    end

    context 'autocorrecting whitespace' do
      context 'when the comment is the first line of the file' do
        context 'followed by code' do
          it 'removes the comment' do
            expect_offense(<<~RUBY)
              # rubocop:disable Metrics/MethodLength
              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
              def my_method
              end
              # rubocop:enable Metrics/MethodLength
            RUBY

            expect_correction(<<~RUBY)
              def my_method
              end
              # rubocop:enable Metrics/MethodLength
            RUBY
          end
        end

        context 'followed by a newline' do
          it 'removes the comment and newline' do
            expect_offense(<<~RUBY)
              # rubocop:disable Metrics/MethodLength
              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.

              def my_method
              end
              # rubocop:enable Metrics/MethodLength
            RUBY

            expect_correction(<<~RUBY)
              def my_method
              end
              # rubocop:enable Metrics/MethodLength
            RUBY
          end
        end

        context 'followed by another comment' do
          it 'removes the comment and newline' do
            expect_offense(<<~RUBY)
              # rubocop:disable Metrics/MethodLength
              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
              # @api private
              def my_method
              end
              # rubocop:enable Metrics/MethodLength
            RUBY

            expect_correction(<<~RUBY)
              # @api private
              def my_method
              end
              # rubocop:enable Metrics/MethodLength
            RUBY
          end
        end
      end

      context 'when there is only whitespace before the comment' do
        it 'leaves the whitespace' do
          expect_offense(<<~RUBY)

            # rubocop:disable Metrics/MethodLength
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
            def my_method
            end
            # rubocop:enable Metrics/MethodLength
          RUBY

          expect_correction(<<~RUBY)

            def my_method
            end
            # rubocop:enable Metrics/MethodLength
          RUBY
        end
      end

      context 'when the comment is not the first line of the file' do
        it 'preserves whitespace before the comment' do
          expect_offense(<<~RUBY)
            attr_reader :foo

            # rubocop:disable Metrics/MethodLength
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/MethodLength`.
            def my_method
            end
            # rubocop:enable Metrics/MethodLength
          RUBY

          expect_correction(<<~RUBY)
            attr_reader :foo

            def my_method
            end
            # rubocop:enable Metrics/MethodLength
          RUBY
        end
      end

      context 'nested inside a namespace' do
        it 'preserves indentation' do
          expect_offense(<<~RUBY)
            module Foo
              module Bar
                # rubocop:disable Metrics/ClassLength
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/ClassLength`.
                class Baz
                end
                # rubocop:enable Metrics/ClassLength
              end
            end
          RUBY

          expect_correction(<<~RUBY)
            module Foo
              module Bar
                class Baz
                end
                # rubocop:enable Metrics/ClassLength
              end
            end
          RUBY
        end
      end

      context 'inline comment' do
        it 'removes the comment and preceding whitespace' do
          expect_offense(<<~RUBY)
            module Foo
              module Bar
                class Baz         # rubocop:disable Metrics/ClassLength
                                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/ClassLength`.
                end
              end
            end
          RUBY

          expect_correction(<<~RUBY)
            module Foo
              module Bar
                class Baz
                end
              end
            end
          RUBY
        end
      end

      context 'when there is a blank line before inline comment' do
        it 'removes the comment and preceding whitespace' do
          expect_offense(<<~RUBY)
            def foo; end

            def bar # rubocop:disable Metrics/ClassLength
                    ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/ClassLength`.
              do_something do
              end
            end
          RUBY

          expect_correction(<<~RUBY)
            def foo; end

            def bar
              do_something do
              end
            end
          RUBY
        end
      end
    end

    context 'with a disabled department' do
      let(:offenses) do
        [
          RuboCop::Cop::Offense.new(:convention,
                                    FakeLocation.new(line: 2, column: 0),
                                    'Class has too many lines.',
                                    'Metrics/ClassLength')
        ]
      end

      it 'removes entire comment' do
        expect_offense(<<~RUBY)
          # rubocop:disable Style
          ^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Style` department.
          def bar
            do_something
          end
        RUBY

        expect_correction(<<~RUBY)
          def bar
            do_something
          end
        RUBY
      end

      it 'removes redundant department' do
        expect_offense(<<~RUBY)
          # rubocop:disable Style, Metrics/ClassLength
                            ^^^^^ Unnecessary disabling of `Style` department.
          def bar
            do_something
          end
        RUBY

        expect_correction(<<~RUBY)
          # rubocop:disable Metrics/ClassLength
          def bar
            do_something
          end
        RUBY
      end

      it 'removes cop duplicated by department' do
        expect_offense(<<~RUBY)
          # rubocop:disable Metrics, Metrics/ClassLength
                                     ^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/ClassLength`.
          def bar
            do_something
          end
        RUBY

        expect_correction(<<~RUBY)
          # rubocop:disable Metrics
          def bar
            do_something
          end
        RUBY
      end

      it 'removes cop duplicated by department on previous line' do
        expect_offense(<<~RUBY)
          # rubocop:disable Metrics
          def bar
            do_something # rubocop:disable Metrics/ClassLength
                         ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/ClassLength`.
          end
        RUBY

        expect_correction(<<~RUBY)
          # rubocop:disable Metrics
          def bar
            do_something
          end
        RUBY
      end

      context 'when the cop is disabled again right after its department' do
        let(:offenses) do
          [
            RuboCop::Cop::Offense.new(
              :convention,
              FakeLocation.new(line: 3, column: 0),
              'Class has too many lines.',
              'Metrics/ClassLength'
            )
          ]
        end

        it 'removes only the cop' do
          expect_offense(<<~RUBY)
            # rubocop:disable Metrics
            # rubocop:disable Metrics/ClassLength
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/ClassLength`.
            # 3, offense here
          RUBY

          expect_correction(<<~RUBY)
            # rubocop:disable Metrics
            # 3, offense here
          RUBY
        end
      end

      it 'removes cop duplicated by department and the `--` reason with it' do
        expect_offense(<<~RUBY)
          # rubocop:disable Metrics
          def bar
            do_something # rubocop:disable Metrics/ClassLength -- the reason
                         ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/ClassLength`.
          end
        RUBY

        expect_correction(<<~RUBY)
          # rubocop:disable Metrics
          def bar
            do_something
          end
        RUBY
      end

      it 'removes cop duplicated by department and leaves free text as a comment' do
        expect_offense(<<~RUBY)
          # rubocop:disable Metrics
          def bar
            do_something # rubocop:disable Metrics/ClassLength - note
                         ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics/ClassLength`.
          end
        RUBY

        expect_correction(<<~RUBY)
          # rubocop:disable Metrics
          def bar
            do_something # - note
          end
        RUBY
      end

      it 'removes department duplicated by department' do
        expect_offense(<<~RUBY)
          # rubocop:disable Metrics
          class One
            # rubocop:disable Metrics
            ^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics` department.
            @@class_var = 1  # offense here
          end
          # rubocop:enable Metrics
        RUBY

        expect_correction(<<~RUBY)
          # rubocop:disable Metrics
          class One
            @@class_var = 1  # offense here
          end
          # rubocop:enable Metrics
        RUBY
      end

      it 'removes department duplicated by department on previous line' do
        expect_offense(<<~RUBY)
          # rubocop:disable Metrics
          class One
          @@class_var = 1  # rubocop:disable Metrics
                           ^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics` department.
          end
        RUBY

        expect_correction(<<~RUBY)
          # rubocop:disable Metrics
          class One
          @@class_var = 1
          end
        RUBY
      end

      it 'removes department duplicated by department and leaves free text as a comment' do
        expect_offense(<<~RUBY)
          # rubocop:disable Metrics
          def bar
            do_something # rubocop:disable Metrics - note
                         ^^^^^^^^^^^^^^^^^^^^^^^^^ Unnecessary disabling of `Metrics` department.
          end
        RUBY

        expect_correction(<<~RUBY)
          # rubocop:disable Metrics
          def bar
            do_something # - note
          end
        RUBY
      end

      it 'does not remove correct department' do
        expect_no_offenses(<<~RUBY)
          # rubocop:disable Metrics
          def bar
            do_something
          end
        RUBY
      end
    end
  end
end
