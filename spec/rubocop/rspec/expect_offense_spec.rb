# frozen_string_literal: true

RSpec.describe RuboCop::RSpec::ExpectOffense, :config do
  context 'when a cop inspects non-Ruby files', :restore_registry do
    let(:cop_class) do
      stub_cop_class('Test::OtherFileCop') do
        include RuboCop::Cop::RangeHelp

        def on_other_file
          return unless processed_source.file_path.end_with?('.xml')
          return unless processed_source.raw_source.start_with?('<legacy')

          add_offense(range_between(0, 7), message: 'Replace the legacy element.')
        end
      end
    end

    it 'checks offenses registered in on_other_file' do
      expect_offense(<<~XML, 'settings.xml', allow_invalid_ruby: true)
        <legacy />
        ^^^^^^^ Replace the legacy element.
      XML
    end

    it 'accepts a non-Ruby example with no offenses' do
      expect_no_offenses("<settings />\n", 'settings.xml', allow_invalid_ruby: true)
    end

    it 'still rejects malformed Ruby examples by default' do
      expect do
        expect_offense(<<~RUBY)
          def foo(
          ^^^ Example offense.
        RUBY
      end.to raise_error(/Error parsing example code:/)
    end

    it 'still rejects malformed Ruby when expecting no offenses by default' do
      expect do
        expect_no_offenses('def foo(')
      end.to raise_error(/Error parsing example code:/)
    end
  end

  context 'with a cop that loops during autocorrection' do
    let(:cop_class) { RuboCop::Cop::Test::InfiniteLoopDuringAutocorrectCop }

    it '`expect_no_corrections` raises' do
      expect_offense(<<~RUBY)
        class Test
        ^^^^^^^^^^ Class must be a Module
        end
      RUBY

      expect { expect_no_corrections }.to raise_error(RuboCop::Runner::InfiniteCorrectionLoop)
    end
  end

  context 'with a cop that loops after autocorrecting something' do
    let(:cop_class) { RuboCop::Cop::Test::InfiniteLoopDuringAutocorrectWithChangeCop }

    it '`expect_correction` raises' do
      expect_offense(<<~RUBY)
        class Test
        ^^^^^^^^^^ Class must be a Module
        end
      RUBY

      expect do
        expect_correction(<<~RUBY)
          module Test
          end
        RUBY
      end.to raise_error(RuboCop::Runner::InfiniteCorrectionLoop)
    end
  end
end
