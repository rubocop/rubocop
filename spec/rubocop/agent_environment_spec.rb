# frozen_string_literal: true

RSpec.describe RuboCop::AgentEnvironment do
  describe '.detected?' do
    it 'is false in an ordinary environment' do
      expect(described_class).not_to be_detected('PATH' => '/usr/bin')
    end

    described_class::VARIABLES.each do |name|
      it "is true when `#{name}` is set" do
        expect(described_class).to be_detected(name => '1')
      end
    end

    %w[0 false FALSE].each do |value|
      it "is false when the variable is set to `#{value}`" do
        expect(described_class).not_to be_detected('AI_AGENT' => value)
      end
    end

    it 'is false when the variable is empty' do
      expect(described_class).not_to be_detected('AI_AGENT' => '')
    end
  end

  describe '.compact_output?' do
    def terminal(stream)
      allow(stream).to receive(:tty?).and_return(true)
    end

    def pipe(stream)
      allow(stream).to receive(:tty?).and_return(false)
    end

    context 'when an agent is detected' do
      before { allow(described_class).to receive(:detected?).and_return(true) }

      it 'is true when the output is not a terminal' do
        pipe($stdout)

        expect(described_class).to be_compact_output
      end

      it 'is false when the output is a terminal' do
        terminal($stdout)

        expect(described_class).not_to be_compact_output
      end

      it 'looks at the standard error stream when the report goes there' do
        pipe($stdout)
        terminal($stderr)

        expect(described_class).not_to be_compact_output(stderr: true)
      end

      it 'goes by what the client of the server found' do
        pipe($stdout)

        described_class.with_client_answer(false) do
          expect(described_class).not_to be_compact_output
        end

        expect(described_class).to be_compact_output
      end
    end

    context 'when no agent is detected' do
      before do
        allow(described_class).to receive(:detected?).and_return(false)
        pipe($stdout)
      end

      it 'is false' do
        expect(described_class).not_to be_compact_output
      end

      it 'goes by what the client of the server found' do
        described_class.with_client_answer(true) do
          expect(described_class).to be_compact_output
        end
      end
    end
  end
end
