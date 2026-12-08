# frozen_string_literal: true

RSpec.describe RuboCop::Server::ServerCommand::Exec, :isolated_environment do
  if RuboCop::Server.support_server?
    include_context 'cli spec behavior'

    subject(:exec_command) { described_class.new(args, token: token, cwd: Dir.pwd) }

    let(:token) { 'token' }

    before do
      allow(RuboCop::Server::Cache).to receive(:token_path).and_return(instance_double(Pathname,
                                                                                       read: token))
      allow(RuboCop::Server::Cache).to receive(:write_status_file)
      allow(RuboCop::AgentEnvironment).to receive(:detected?).and_return(false)
      create_file('example.rb', ['# frozen_string_literal: true', '', 'x = 0 ', 'puts x'])
    end

    context 'when the client says an AI coding agent reads the output' do
      let(:args) { ['--agent-environment', '--no-color', 'example.rb'] }

      it 'uses the agent formatter' do
        expect(RuboCop::Server::Cache).to receive(:write_status_file).with(1)

        exec_command.run

        expect($stdout.string).to start_with('example.rb:3:6: convention: Layout/Trailing')
      end
    end

    context 'when the client says nothing' do
      let(:args) { ['--no-color', 'example.rb'] }

      it 'uses the progress formatter, whatever the environment of the server' do
        allow(RuboCop::AgentEnvironment).to receive(:detected?).and_return(true)

        exec_command.run

        expect($stdout.string).to start_with('Inspecting 1 file')
      end
    end
  end
end
