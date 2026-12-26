# frozen_string_literal: true

RSpec.describe 'AbstractMethodError polyfill' do # rubocop:disable RSpec/DescribeClass
  let(:lib_path) { File.expand_path('../../../lib', __dir__) }

  # Runs in a separate process because the constant has to be undefined before RuboCop is loaded.
  def run_script(source)
    Dir.mktmpdir do |dir|
      script = File.join(dir, 'script.rb')
      File.write(script, <<~RUBY)
        Object.send(:remove_const, :AbstractMethodError) if defined?(AbstractMethodError)
        #{source}
      RUBY
      output = `#{RbConfig.ruby} -I#{lib_path} #{script} 2>&1`
      raise "script failed:\n#{output}" unless $CHILD_STATUS.success?

      output
    end
  end

  it 'has the same superclass as the class built into Ruby 4.1' do
    expect(AbstractMethodError.superclass).to eq(ScriptError)
  end

  %w[rubocop rubocop/server].each do |feature|
    it "is defined by requiring `#{feature}` when Ruby does not provide the class" do
      output = run_script(<<~RUBY)
        require '#{feature}'
        RuboCop::Server::ClientCommand::Base if defined?(RuboCop::Server)
        puts AbstractMethodError.superclass
      RUBY

      expect(output).to eq("ScriptError\n")
    end
  end

  it 'does not override an existing class' do
    output = run_script(<<~RUBY)
      class AbstractMethodError < StandardError; end
      require 'rubocop/core_ext/abstract_method_error'
      puts AbstractMethodError.superclass
    RUBY

    expect(output).to eq("StandardError\n")
  end
end
