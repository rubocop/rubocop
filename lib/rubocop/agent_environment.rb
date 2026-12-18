# frozen_string_literal: true

module RuboCop
  # Tells whether RuboCop is being run by an AI coding agent rather than by a
  # person, going by the environment variables the agents set for the commands
  # they run.
  # @api private
  module AgentEnvironment
    # `AI_AGENT` is the one agents are converging on. The rest are what the
    # widely used ones have been setting on their own.
    VARIABLES = %w[
      AI_AGENT AUGMENT_AGENT CLAUDECODE CLAUDE_CODE CODEX_SANDBOX CODEX_THREAD_ID
      COPILOT_AGENT COPILOT_CLI CURSOR_AGENT GEMINI_CLI OPENCODE
    ].freeze

    # Values that say no agent is there, like the variable not being set.
    OFF = ['', '0', 'false'].freeze

    # How the server's client tells the server what it found, since the server
    # runs with its own environment and writes to a socket.
    SERVER_ARGUMENT = '--agent-environment'

    class << self
      # Some agents set their variable in the terminals of an editor as well,
      # where a person is reading. An agent never reads from a terminal. With
      # `--stderr` the report goes to the standard error stream.
      def compact_output?(stderr: false)
        return @client_answer unless @client_answer.nil?

        output = stderr ? $stderr : $stdout

        detected? && !output.tty?
      end

      def detected?(env = ENV)
        VARIABLES.any? { |name| !OFF.include?(env[name].to_s.downcase) }
      end

      def with_client_answer(answer)
        @client_answer = answer
        yield
      ensure
        @client_answer = nil
      end
    end
  end
end
