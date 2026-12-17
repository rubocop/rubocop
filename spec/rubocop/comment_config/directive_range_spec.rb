# frozen_string_literal: true

RSpec.describe RuboCop::CommentConfig::DirectiveRange do
  subject(:range) { described_class.new(first_line, last_line, directive) }

  let(:first_line) { 1 }
  let(:last_line) { 3 }
  let(:directive) { instance_double(RuboCop::DirectiveComment) }

  it 'remembers the directive that opened it' do
    expect(range.directive).to be(directive)
  end

  it 'includes its last line' do
    expect(range).not_to be_exclude_end
    expect(range).to include(last_line)
  end

  it 'is equal to the plain range of the same lines' do
    expect(range).to eq(1..3)
  end

  context 'when the range is unbounded' do
    let(:first_line) { -Float::INFINITY }
    let(:last_line) { Float::INFINITY }

    it 'returns its bounds from `minmax`' do
      expect(range.minmax).to eq([-Float::INFINITY, Float::INFINITY])
    end
  end
end
