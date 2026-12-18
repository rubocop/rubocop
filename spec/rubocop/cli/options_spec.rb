# frozen_string_literal: true

require 'open3'

RSpec.describe 'RuboCop::CLI options', :isolated_environment do # rubocop:disable RSpec/DescribeClass
  subject(:cli) { RuboCop::CLI.new }

  include_context 'cli spec behavior'

  let(:rubocop) { "#{RuboCop::ConfigLoader::RUBOCOP_HOME}/exe/rubocop" }

  before do
    RuboCop::ConfigLoader.default_configuration = nil
    RuboCop::ConfigLoader.clear_options
  end

  describe '--parallel' do
    if RuboCop::Platform.windows?
      context 'on Windows' do
        before do
          create_file('test_1.rb', ['puts "hello world"'])
          create_file('test_2.rb', ['puts "what a lovely day"'])
        end

        it 'prints a warning' do
          cli.run ['-P']
          expect($stderr.string).to include('Process.fork is not supported by this Ruby')
        end
      end
    else
      context 'combined with AllCops:UseCache:false' do
        before { create_file('.rubocop.yml', ['AllCops:', '  UseCache: false']) }

        it 'fails with an error message' do
          cli.run %w[-P]
          expect($stderr.string)
            .to include('-P/--parallel uses caching to speed up execution, so ' \
                        'combining with AllCops: UseCache: false is not allowed.')
        end
      end

      context 'on Unix-like systems' do
        it 'prints a message if --debug is specified' do
          cli.run ['--parallel', '--debug']
          expect($stdout.string).to include(
            'Skipping parallel inspection: only a single file needs inspection'
          )
        end

        it 'does not print a message if --debug is not specified' do
          cli.run ['--parallel']
          expect($stdout.string).not_to include('Running parallel inspection')
        end
      end

      context 'in combination with --ignore-parent-exclusion' do
        before do
          create_file('.rubocop.yml', ['AllCops:', '  Exclude:', '    - subdir/*'])
          create_file('subdir/.rubocop.yml', ['AllCops:', '  Exclude:', '    - foobar'])
          create_file('subdir/test.rb', 'puts 1')
        end

        it 'does ignore the exclusion in the parent directory configuration' do
          Dir.chdir('subdir') { cli.run ['--parallel', '--ignore-parent-exclusion'] }
          expect($stdout.string).to include('Inspecting 1 file')
        end
      end

      context 'in combination with --force-default-config' do
        before do
          create_file('.rubocop.yml', ['ALLCOPS:', # Faulty configuration
                                       '  Exclude:',
                                       '    - subdir/*'])
          create_file('test.rb', 'puts 1')
        end

        it 'does not parse local configuration' do
          cli.run ['--parallel', '--force-default-config']
          expect($stdout.string).to include('Inspecting 1 file')
        end
      end
    end
  end

  if RuboCop::Server.support_server?
    context 'when supporting server' do
      describe '--server' do
        before do
          create_file('.rubocop.yml', <<~YAML)
            AllCops:
              NewCops: enable
          YAML
          create_file('example.rb', '"hello"')
        end

        after do
          `ruby -I . "#{rubocop}" --stop-server`
        end

        it 'starts server and inspects' do
          options = '--server --only Style/FrozenStringLiteralComment,Style/StringLiterals'
          output = `ruby -I . "#{rubocop}" #{options}`
          expect(output).to match(
            /RuboCop server starting on \d+\.\d+\.\d+\.\d+:\d+\.\nInspecting 1 file/
          )
        end
      end

      describe '--no-server' do
        before do
          create_file('.rubocop.yml', <<~YAML)
            AllCops:
              NewCops: enable
          YAML
          create_file('example.rb', '"hello"')
        end

        it 'starts server and inspects' do
          options = '--no-server --only Style/FrozenStringLiteralComment,Style/StringLiterals'
          output = `ruby -I . "#{rubocop}" #{options}`
          expect(output).not_to match(/RuboCop server starting on \d+\.\d+\.\d+\.\d+:\d+\./)
          expect(output).to include(<<~RESULT)
            Inspecting 1 file
            C

            Offenses:

            example.rb:1:1: C: [Correctable] Style/FrozenStringLiteralComment: Missing frozen string literal comment.
            "hello"
            ^
            example.rb:1:1: C: [Correctable] Style/StringLiterals: Prefer single-quoted strings when you don't need string interpolation or special symbols.
            "hello"
            ^^^^^^^

            1 file inspected, 2 offenses detected, 2 offenses autocorrectable
          RESULT
        end
      end

      describe '--start-server' do
        after do
          `ruby -I . "#{rubocop}" --stop-server`
        end

        it 'start server process and displays an information message' do
          output = `ruby -I . "#{rubocop}" --start-server`
          expect(output).to match(/RuboCop server starting on \d+\.\d+\.\d+\.\d+:\d+\./)
        end

        it 'reports the server as running immediately after the command returns' do
          _stdout, stderr, status = Open3.capture3("ruby -I . \"#{rubocop}\" --start-server")
          expect(stderr).to eq('')
          expect(status).to be_success

          server_status = `ruby -I . "#{rubocop}" --server-status`
          expect(server_status).to match(/RuboCop server \(\d+\) is running\./)
        end
      end

      describe '--stop-server' do
        before do
          `ruby -I . "#{rubocop}" --start-server`
        end

        it 'stops server process and displays an information message' do
          output = `ruby -I . "#{rubocop}" --stop-server`
          expect(output).to eq ''
        end
      end

      describe '--restart-server' do
        before do
          `ruby -I . "#{rubocop}" --start-server`
        end

        after do
          `ruby -I . "#{rubocop}" --stop-server`
        end

        it 'restart server process and displays an information message' do
          output = `ruby -I . "#{rubocop}" --restart-server`
          expect(output).to match(/RuboCop server starting on \d+\.\d+\.\d+\.\d+:\d+\./)
        end
      end

      describe '--server-status' do
        context 'when server is not running' do
          it 'displays server status' do
            output = `ruby -I . "#{rubocop}" --server-status`
            expect(output).to match(/RuboCop server is not running./)
          end
        end

        context 'when server is running' do
          before do
            `ruby -I . "#{rubocop}" --start-server`
          end

          after do
            `ruby -I . "#{rubocop}" --stop-server`
          end

          it 'displays server status' do
            output = `ruby -I . "#{rubocop}" --server-status`
            expect(output).to match(/RuboCop server \(\d+\) is running./)
          end
        end
      end
    end
  else
    context 'when not supporting server' do
      describe 'no server options' do
        it 'displays a warning message' do
          stdout, stderr, status = Open3.capture3("ruby -I . \"#{rubocop}\"")
          expect(stdout).to eq(<<~RESULT)
            Inspecting 0 files


            0 files inspected, no offenses detected
          RESULT
          expect(stderr).not_to include("RuboCop server is not supported by this Ruby.\n")
          expect(status.exitstatus).to eq 0
        end
      end

      describe '--start-server' do
        it 'displays a warning message' do
          stdout, stderr, status = Open3.capture3("ruby -I . \"#{rubocop}\" --start-server")
          expect(stdout).to eq ''
          expect(stderr).to include("RuboCop server is not supported by this Ruby.\n")
          expect(status.exitstatus).to eq 2
        end
      end
    end
  end

  describe '--list-target-files' do
    context 'when there are no files' do
      it 'prints nothing with -L' do
        cli.run ['-L']
        expect($stdout.string).to be_empty
      end

      it 'prints nothing with --list-target-files' do
        cli.run ['--list-target-files']
        expect($stdout.string).to be_empty
      end
    end

    context 'when there are some files' do
      before do
        create_file('show.rabl2', 'object @user => :person')
        create_file('show.rabl', 'object @user => :person')
        create_file('app.rb', 'puts "hello world"')
        create_file('Gemfile', <<~RUBY)
          source "https://rubygems.org"
          gem "rubocop"
        RUBY
        create_file('lib/helper.rb', 'puts "helpful"')
      end

      context 'when there are no includes or excludes' do
        it 'prints known ruby files' do
          cli.run ['-L']
          expect($stdout.string.split("\n")).to contain_exactly(
            'app.rb', 'Gemfile', 'lib/helper.rb', 'show.rabl'
          )
        end
      end

      context 'when there is an include and exclude' do
        before do
          create_file('.rubocop.yml', <<~YAML)
            AllCops:
              Exclude:
                - Gemfile
              Include:
                - "**/*.rb"
                - "**/*.rabl"
                - "**/*.rabl2"
          YAML
        end

        it 'prints the included files and not the excluded ones' do
          cli.run ['--list-target-files']
          expect($stdout.string.split("\n")).to contain_exactly(
            'app.rb', 'lib/helper.rb', 'show.rabl', 'show.rabl2'
          )
        end
      end
    end
  end

  describe '--list-enabled-cops-for' do
    let(:output) { $stdout.string.lines(chomp: true) }

    before { create_file('example.rb', "# frozen_string_literal: true\n") }

    it 'lists cops enabled by default' do
      create_file('.rubocop.yml', <<~YAML)
        plugins:
          - rubocop-internal_affairs
      YAML

      expect(cli.run(['--list-enabled-cops-for', 'example.rb'])).to eq(0)
      expect(output).to include('InternalAffairs/CopDescription')
    end

    it 'respects inherited department enables and per-cop disables' do
      create_file('.rubocop-parent.yml', <<~YAML)
        AllCops:
          DisabledByDefault: true

        Style:
          Enabled: true

        Layout/LineLength:
          Enabled: false
      YAML

      create_file('.rubocop.yml', <<~YAML)
        inherit_from: ./.rubocop-parent.yml
      YAML

      expect(cli.run(['--list-enabled-cops-for', 'example.rb'])).to eq(0)
      expect(output).to include('Style/Alias')
      expect(output).not_to include('Layout/LineLength')
    end
  end

  describe '--version' do
    it 'exits cleanly' do
      expect(cli.run(['-v'])).to eq(0)
      expect(cli.run(['--version'])).to eq(0)
      expect($stdout.string).to eq("#{RuboCop::Version::STRING}\n" * 2)
    end
  end

  describe '-V' do
    it 'exits cleanly' do
      expect(cli.run(['-V'])).to eq(0)
      expect($stdout.string).to include(RuboCop::Version::STRING)
      expect($stdout.string).to match(/Parser \d+\.\d+\.\d+/)
      expect($stdout.string).to match(/rubocop-ast \d+\.\d+\.\d+/)
      expect($stdout.string).to match(/analyzing as Ruby #{RuboCop::TargetRuby::DEFAULT_VERSION}/o)
    end

    context 'when requiring extension cops' do
      before do
        create_file('.rubocop.yml', <<~YAML)
          plugins:
            - rubocop-performance
            - rubocop-rspec
        YAML
      end

      it 'shows with version of extension cops' do
        # Run in different process that requiring rubocop-performance and rubocop-rspec
        # does not affect other testing processes.
        output = `ruby -I . "#{rubocop}" -V --disable-pending-cops`
        expect(output).to include(RuboCop::Version::STRING)
        expect(output).to match(/Parser \d+\.\d+\.\d+/)
        expect(output).to match(/rubocop-ast \d+\.\d+\.\d+/)
        expect(output).to match(/rubocop-performance \d+\.\d+\.\d+/)
        expect(output).to match(/rubocop-rspec \d+\.\d+\.\d+/)
      end
    end

    context 'when requiring extension cops in multiple layers' do
      before do
        create_file('.rubocop-parent.yml', <<~YAML)
          plugins:
            - rubocop-performance
        YAML

        create_file('.rubocop.yml', <<~YAML)
          inherit_from: ./.rubocop-parent.yml
          plugins:
            - rubocop-rspec
        YAML
      end

      it 'shows with version of extension cops' do
        # Run in different process that requiring rubocop-performance and rubocop-rspec
        # does not affect other testing processes.
        output = `ruby -I . "#{rubocop}" -V --disable-pending-cops`
        expect(output).to include(RuboCop::Version::STRING)
        expect(output).to match(/Parser \d+\.\d+\.\d+/)
        expect(output).to match(/rubocop-ast \d+\.\d+\.\d+/)
        expect(output).to match(/rubocop-performance \d+\.\d+\.\d+/)
        expect(output).to match(/rubocop-rspec \d+\.\d+\.\d+/)
      end
    end

    context 'when requiring redundant extension cop' do
      before do
        create_file('ext.yml', <<~YAML)
          plugins:
            - rubocop-rspec
        YAML
        create_file('.rubocop.yml', <<~YAML)
          inherit_from: ext.yml
          plugins:
            - rubocop-performance
            - rubocop-rspec
        YAML
      end

      it 'shows with version of each extension cop once' do
        output = `ruby -I . "#{rubocop}" -V --disable-pending-cops`
        expect(output).to include(RuboCop::Version::STRING)
        expect(output).to match(/Parser \d+\.\d+\.\d+/)
        expect(output).to match(/rubocop-ast \d+\.\d+\.\d+/)
        expect(output).to match(
          /- rubocop-performance \d+\.\d+\.\d+\n  - rubocop-rspec \d+\.\d+\.\d+\n\z/
        )
      end
    end

    context 'when there are pending cops' do
      let(:pending_cop_warning) { <<~PENDING_COP_WARNING }
        The following cops were added to RuboCop, but are not configured. Please set Enabled to either `true` or `false` in your `.rubocop.yml` file.
      PENDING_COP_WARNING

      before do
        create_file('.rubocop.yml', <<~YAML)
          require: rubocop_ext

          AllCops:
            NewCops: pending

          Style/SomeCop:
            Description: Something
            Enabled: pending
            VersionAdded: '1.6'
        YAML

        create_file('rubocop_ext.rb', <<~RUBY)
          module RuboCop
            module Cop
              module Style
                class SomeCop < Base
                end
              end
            end
          end
        RUBY

        create_file('redirect.rb', '$stderr = STDOUT')
      end

      it 'does not show warnings for pending cops' do
        output = `ruby -I . "#{rubocop}" --require redirect.rb -V`
        expect(output).to include(RuboCop::Version::STRING)
        expect(output).to match(/Parser \d+\.\d+\.\d+/)
        expect(output).to match(/rubocop-ast \d+\.\d+\.\d+/)
        expect(output).not_to include(pending_cop_warning)
      end
    end

    context 'when the config contains erb' do
      before do
        create_file('.rubocop.yml', <<~YAML)
          <% if true %>
          <% end %>
        YAML
      end

      it 'exits cleanly' do
        expect(cli.run(['-V'])).to eq(0)
        expect($stdout.string).to include(RuboCop::Version::STRING)
      end
    end

    context 'when run in a subfolder with `.rubocop.yml` specifying `TargetRubyVersion`' do
      before do
        create_file('subdir/.rubocop.yml', <<~YAML)
          AllCops:
            TargetRubyVersion: 3.0
        YAML
      end

      it 'shows that Ruby version in the output' do
        Dir.chdir('subdir') { cli.run ['-V'] }
        expect($stdout.string).to include('analyzing as Ruby 3.0')
      end
    end
  end

  describe '--only' do
    context 'when one cop is given' do
      it 'runs just one cop' do
        # The disable comment should not be reported as unnecessary (even if
        # it is) since --only overrides configuration.
        create_file('example.rb', ['# rubocop:disable LineLength', 'if x== 0 ', "\ty", 'end'])
        # IfUnlessModifier depends on the configuration of LineLength.

        expect(cli.run(['--format', 'simple',
                        '--only', 'Style/IfUnlessModifier',
                        'example.rb'])).to eq(1)
        expect($stdout.string)
          .to eq(['== example.rb ==',
                  'C:  2:  1: [Correctable] Style/IfUnlessModifier: Favor modifier if ' \
                  'usage when having a single-line body. Another good ' \
                  'alternative is the usage of control flow &&/||.',
                  '',
                  '1 file inspected, 1 offense detected, 1 offense autocorrectable',
                  ''].join("\n"))
      end

      it 'exits with error if an incorrect cop name is passed' do
        create_file('example.rb', ['if x== 0 ', "\ty", 'end'])
        expect(cli.run(['--only', 'Style/123'])).to eq(2)
        expect($stderr.string).to include('Unrecognized cop or department: Style/123.')
      end

      it 'displays correction candidate if an incorrect cop name is given' do
        create_file('example.rb', ['x'])
        expect(cli.run(['--only', 'Style/BlockComment'])).to eq(2)
        expect($stderr.string).to include('Unrecognized cop or department: Style/BlockComment.')
        expect($stderr.string).to include('Did you mean? Style/BlockComments')
      end

      it 'exits with error if an empty string is given' do
        create_file('example.rb', 'x')
        expect(cli.run(['--only', ''])).to eq(2)
        expect($stderr.string).to include('Unrecognized cop or department: .')
      end

      it '`Lint/Syntax` must be enabled even if `--only` is given `Style/StringLiterals` only' do
        create_file('example.rb', '1 /// 2')
        expect(cli.run(['--only', 'Style/StringLiterals', 'example.rb'])).to eq(1)
        expect(
          $stdout.string
        ).to include('example.rb:1:7: F: Lint/Syntax: unexpected token tINTEGER')
      end

      %w[Syntax Lint/Syntax].each do |name|
        it "only checks syntax if #{name} is given" do
          create_file('example.rb', 'x ')
          expect(cli.run(['--only', name])).to eq(0)
          expect($stdout.string).to include('no offenses detected')
        end
      end

      %w[Lint/RedundantCopDisableDirective
         RedundantCopDisableDirective].each do |name|
        it "exits with error if cop name #{name} is passed" do
          create_file('example.rb', ['if x== 0 ', "\ty", 'end'])
          expect(cli.run(['--only', 'RedundantCopDisableDirective'])).to eq(2)
          expect($stderr.string)
            .to include(
              'Lint/RedundantCopDisableDirective cannot be used with --only.'
            )
        end
      end

      it 'accepts cop names from plugins' do
        create_file('.rubocop.yml', <<~YAML)
          require: rubocop_ext

          Style/SomeCop:
            Description: Something
            Enabled: true
        YAML
        create_file('rubocop_ext.rb', <<~RUBY)
          module RuboCop
            module Cop
              module Style
                class SomeCop < Base
                end
              end
            end
          end
        RUBY
        create_file('redirect.rb', '$stderr = STDOUT')
        rubocop = "#{RuboCop::ConfigLoader::RUBOCOP_HOME}/exe/rubocop"
        # Since we define a new cop class, we have to do this in a separate
        # process. Otherwise, the extra cop will affect other specs.
        output = `ruby -I . "#{rubocop}" --require redirect.rb --only Style/SomeCop`
        # Excludes a warning when new `Enabled: pending` status cop is specified
        # in config/default.yml.
        output_excluding_warn_for_pending_cops = output.split("\n").last(4).join("\n") << "\n"
        expect(output_excluding_warn_for_pending_cops)
          .to eq(<<~RESULT)
            Inspecting 2 files
            ..

            2 files inspected, no offenses detected
          RESULT
      end

      context 'when specifying a pending cop' do
        # Since we define a new cop class, we have to do this in a separate
        # process. Otherwise, the extra cop will affect other specs.
        let(:output) { `ruby -I . "#{rubocop}" --require redirect.rb --only Style/SomeCop` }

        let(:pending_cop_warning) { <<~PENDING_COP_WARNING }
          The following cops were added to RuboCop, but are not configured. Please set Enabled to either `true` or `false` in your `.rubocop.yml` file.
        PENDING_COP_WARNING

        let(:inspected_output) { <<~INSPECTED_OUTPUT }
          Inspecting 2 files
          ..

          2 files inspected, no offenses detected
        INSPECTED_OUTPUT

        let(:versioning_manual_url) { <<~VERSIONING_MANUAL_URL.chop }
          For more information: https://docs.rubocop.org/rubocop/versioning.html
        VERSIONING_MANUAL_URL

        before do
          create_file('rubocop_ext.rb', <<~RUBY)
            module RuboCop
              module Cop
                module Style
                  class SomeCop < Base
                  end
                end
              end
            end
          RUBY

          create_file('redirect.rb', '$stderr = STDOUT')
        end

        context 'when Style department is enabled' do
          let(:new_cops_option) { '' }
          let(:version_added) { "VersionAdded: '0.80'" }

          before do
            create_file('.rubocop.yml', <<~YAML)
              require: rubocop_ext

              AllCops:
                DefaultFormatter: progress
                #{new_cops_option}

              Style/SomeCop:
                Description: Something
                Enabled: pending
                #{version_added}
            YAML
          end

          context 'when `VersionAdded` is specified' do
            it 'accepts cop names from plugins with a pending cop warning' do
              expect(output).to start_with(pending_cop_warning)
              expect(output).to end_with(inspected_output)

              remaining_range = pending_cop_warning.length..-(inspected_output.length + 1)
              pending_cops = output[remaining_range]

              expect(pending_cops)
                .to include("Style/SomeCop: # new in 0.80\n  Enabled: true")

              manual_url = output[remaining_range].split("\n").last

              expect(manual_url).to eq(versioning_manual_url)
            end
          end

          context 'when `VersionAdded` is not specified' do
            let(:version_added) { '' }

            it 'accepts cop names from plugins with a pending cop warning' do
              expect(output).to start_with(pending_cop_warning)
              expect(output).to end_with(inspected_output)

              remaining_range = pending_cop_warning.length..-(inspected_output.length + 1)
              pending_cops = output[remaining_range]

              expect(pending_cops)
                .to include("Style/SomeCop: # new in N/A\n  Enabled: true")

              manual_url = output[remaining_range].split("\n").last

              expect(manual_url).to eq(versioning_manual_url)
            end
          end

          context 'when using `--disable-pending-cops` command-line option' do
            let(:option) { '--disable-pending-cops' }

            let(:output) { `ruby -I . "#{rubocop}" --require redirect.rb #{option}` }

            it 'does not display a pending cop warning' do
              expect(output).not_to start_with(pending_cop_warning)
            end
          end

          context 'when using `--enable-pending-cops` command-line option' do
            let(:option) { '--enable-pending-cops' }

            let(:output) { `ruby -I . "#{rubocop}" --require redirect.rb #{option}` }

            it 'does not display a pending cop warning' do
              expect(output).not_to start_with(pending_cop_warning)
            end
          end

          context 'when specifying `NewCops: pending` in .rubocop.yml' do
            let(:new_cops_option) { 'NewCops: pending' }

            let(:output) { `ruby -I . "#{rubocop}" --require redirect.rb` }

            it 'displays a pending cop warning' do
              expect(output).to start_with(pending_cop_warning)
            end
          end

          context 'when specifying `NewCops: disable` in .rubocop.yml' do
            let(:new_cops_option) { 'NewCops: disable' }

            let(:output) { `ruby -I . "#{rubocop}" --require redirect.rb` }

            it 'does not display a pending cop warning' do
              expect(output).not_to start_with(pending_cop_warning)
            end
          end

          context 'when specifying `NewCops: enable` in .rubocop.yml' do
            let(:new_cops_option) { 'NewCops: enable' }

            let(:output) { `ruby -I . "#{rubocop}" --require redirect.rb` }

            it 'does not display a pending cop warning' do
              expect(output).not_to start_with(pending_cop_warning)
            end
          end
        end

        context 'when specifying `NewCops` for the Style department in .rubocop.yml' do
          let(:output) { `ruby -I . "#{rubocop}" --require redirect.rb` }
          let(:all_cops_config) { '' }
          let(:cli_option) { '' }

          before do
            create_file('rubocop_ext.rb', <<~RUBY)
              module RuboCop
                module Cop
                  module Style
                    class SomeCop < Base
                      def on_new_investigation
                        add_global_offense('Some message')
                      end
                    end
                  end
                end
              end
            RUBY

            create_file('.rubocop.yml', <<~YAML)
              require: rubocop_ext

              #{all_cops_config}

              Style:
                NewCops: #{new_cops_value}

              Style/SomeCop:
                Description: Something
                Enabled: pending
                VersionAdded: '0.80'
            YAML
          end

          context 'when the cop was added after the specified version' do
            let(:new_cops_value) { "'0.79'" }

            it 'displays a pending cop warning and does not run the cop' do
              expect(output).to start_with(pending_cop_warning)
              expect(output).to include("Style/SomeCop: # new in 0.80\n  Enabled: true")
              expect(output).not_to include('Some message')
            end
          end

          context 'when the cop was added in the specified version' do
            let(:new_cops_value) { "'0.80'" }

            it 'does not include the cop in the pending cop warning and runs the cop' do
              expect(output).not_to include('Style/SomeCop: # new in 0.80')
              expect(output).to include('Some message')
            end
          end

          context 'when `AllCops` has `NewCops: disable`' do
            let(:new_cops_value) { "'0.80'" }
            let(:all_cops_config) { <<~YAML }
              AllCops:
                NewCops: disable
            YAML

            it 'does not include the cop in the pending cop warning and runs the cop because ' \
               'the department takes precedence over `AllCops`' do
              expect(output).not_to include('Style/SomeCop: # new in 0.80')
              expect(output).to include('Some message')
            end
          end

          context 'when using `--disable-pending-cops` command-line option' do
            let(:new_cops_value) { 'enable' }
            let(:output) { `ruby -I . "#{rubocop}" --require redirect.rb --disable-pending-cops` }

            it 'does not display a pending cop warning and does not run the cop because ' \
               'the command-line option takes precedence over .rubocop.yml' do
              expect(output).not_to start_with(pending_cop_warning)
              expect(output).not_to include('Some message')
            end
          end
        end

        context 'when Style department is disabled' do
          before do
            create_file('.rubocop.yml', <<~YAML)
              require: rubocop_ext

              Lint:
                Enabled: false
              Style:
                Enabled: false
              Layout:
                Enabled: false
              Gemspec:
                Enabled: false
              Naming:
                Enabled: false
              Security:
                Enabled: false
              Metrics:
                Enabled: false

              Style/SomeCop:
                Description: Something
                Enabled: pending
            YAML
          end

          it 'does not show pending cop warning' do
            expect(output).to eq(inspected_output)
          end
        end
      end

      context 'when specifying disabled `Layout/LineLength` cop' do
        let(:line) { "Object::#{'A' * 100}".inspect }

        it 'enables the given cop' do
          create_file('example.rb', [line])

          create_file('.rubocop.yml', <<~YAML)
            Layout/LineLength:
              Enabled: false
              Max: 80
          YAML

          expect(cli.run(['--format', 'simple',
                          '--only', 'Layout/LineLength',
                          'example.rb'])).to be_zero
          expect($stderr.string).to eq('')
          expect($stdout.string)
            .to eq(<<~RESULT)

              1 file inspected, no offenses detected
            RESULT
        end
      end

      context 'without using namespace' do
        it 'runs just one cop' do
          create_file('example.rb', ['if x== 0 ', "\ty", 'end'])

          expect(cli.run(['--format', 'simple',
                          '--display-cop-names',
                          '--only', 'IfUnlessModifier',
                          'example.rb'])).to eq(1)
          expect($stdout.string)
            .to eq(['== example.rb ==',
                    'C:  1:  1: [Correctable] Style/IfUnlessModifier: Favor modifier if ' \
                    'usage when having a single-line body. Another good ' \
                    'alternative is the usage of control flow &&/||.',
                    '',
                    '1 file inspected, 1 offense detected, 1 offense autocorrectable',
                    ''].join("\n"))
        end
      end

      it 'enables the given cop' do
        create_file('example.rb',
                    ['x = 0 ',
                     # Disabling comments still apply.
                     '# rubocop:disable Layout/TrailingWhitespace',
                     'y = 1  '])

        create_file('.rubocop.yml', <<~YAML)
          Layout/TrailingWhitespace:
            Enabled: false
        YAML

        expect(cli.run(['--format', 'simple',
                        '--only', 'Layout/TrailingWhitespace',
                        'example.rb'])).to eq(1)
        expect($stderr.string).to eq('')
        expect($stdout.string)
          .to eq(<<~RESULT)
            == example.rb ==
            C:  1:  6: [Correctable] Layout/TrailingWhitespace: Trailing whitespace detected.

            1 file inspected, 1 offense detected, 1 offense autocorrectable
          RESULT
      end
    end

    context 'when several cops are given' do
      it 'runs the given cops' do
        create_file('example.rb', ['if x== 100000000000000 ', "\ty", 'end'])
        expect(cli.run(['--format', 'simple',
                        '--only',
                        'Style/IfUnlessModifier,Layout/IndentationStyle,' \
                        'Layout/SpaceAroundOperators',
                        'example.rb'])).to eq(1)
        expect($stderr.string).to eq('')
        expect($stdout.string).to eq(<<~RESULT)
          == example.rb ==
          C:  1:  1: [Correctable] Style/IfUnlessModifier: Favor modifier if usage when having a single-line body. Another good alternative is the usage of control flow &&/||.
          C:  1:  5: [Correctable] Layout/SpaceAroundOperators: Surrounding space missing for operator ==.
          C:  2:  1: [Correctable] Layout/IndentationStyle: Tab detected in indentation.

          1 file inspected, 3 offenses detected, 3 offenses autocorrectable
        RESULT
      end

      context 'and --lint' do
        it 'runs the given cops plus all enabled lint cops' do
          create_file('example.rb', ['if x== 100000000000000 ', "\ty = 3", '  end'])
          create_file('.rubocop.yml', <<~YAML)
            Layout/EndAlignment:
              Enabled: false
          YAML
          expect(cli.run(['--format', 'simple', '--only',
                          'Layout/IndentationStyle,Layout/SpaceAroundOperators',
                          '--lint', 'example.rb'])).to eq(1)
          expect($stdout.string)
            .to eq(<<~RESULT)
              == example.rb ==
              C:  1:  5: [Correctable] Layout/SpaceAroundOperators: Surrounding space missing for operator ==.
              C:  2:  1: [Correctable] Layout/IndentationStyle: Tab detected in indentation.
              W:  2:  2: [Correctable] Lint/UselessAssignment: Useless assignment to variable - y.

              1 file inspected, 3 offenses detected, 3 offenses autocorrectable
            RESULT
        end
      end
    end

    context 'when a namespace is given' do
      it 'runs all enabled cops in that namespace' do
        create_file('example.rb', ['if x== 100000000000000 ', "  #{'#' * 130}", "\ty", 'end'])
        expect(cli.run(%w[-f offenses --only Layout example.rb])).to eq(1)
        expect($stdout.string).to eq(<<~RESULT)

          1  Layout/CommentIndentation [Safe Correctable]
          1  Layout/IndentationStyle [Safe Correctable]
          1  Layout/IndentationWidth [Safe Correctable]
          1  Layout/LineLength [Safe Correctable]
          1  Layout/SpaceAroundOperators [Safe Correctable]
          1  Layout/TrailingWhitespace [Safe Correctable]
          --
          6  Total in 1 file

        RESULT
      end
    end

    context 'when three namespaces are given' do
      it 'runs all enabled cops in those namespaces' do
        create_file('example.rb', ['if x== 100000000000000 ', "  # #{'-' * 130}", "\ty", 'end'])
        create_file('.rubocop.yml', <<~YAML)
          Layout/SpaceAroundOperators:
            Enabled: false
        YAML
        expect(cli.run(%w[-f o --only Metrics,Style,Layout example.rb])).to eq(1)
        expect($stdout.string)
          .to eq(<<~RESULT)

            1  Layout/CommentIndentation [Safe Correctable]
            1  Layout/IndentationStyle [Safe Correctable]
            1  Layout/IndentationWidth [Safe Correctable]
            1  Layout/LineLength [Safe Correctable]
            1  Layout/TrailingWhitespace [Safe Correctable]
            1  Style/FrozenStringLiteralComment [Unsafe Correctable]
            1  Style/NumericLiterals [Safe Correctable]
            --
            7  Total in 1 file

          RESULT
      end
    end

    context 'when a cop name is not specified' do
      it 'displays how to use `--only` option' do
        expect(cli.run(%w[--except -a Lint/NumberConversion])).to eq(2)
        expect($stderr.string).to eq(<<~MESSAGE)
          --except argument should be [COP1,COP2,...].
        MESSAGE
      end
    end

    context 'when the cop is defined in a require', :restore_registry do
      before do
        create_file('.rubocop.yml', <<~YAML)
          require:
            - './custom_cops.rb'
        YAML

        create_file('example.rb', 'foo(:bar)')
      end

      context 'when the cop name is not duplicated' do
        before do
          create_file('custom_cops.rb', <<~RUBY)
            module CustomCops
              class NoMethods < RuboCop::Cop::Base
                MSG = 'Methods are not allowed.'

                def on_send(node)
                  add_offense(node)
                end
              end
            end
          RUBY
        end

        it 'runs the cop without warnings' do
          expect(cli.run(['--format', 'simple',
                          '--only', 'CustomCops/NoMethods',
                          'example.rb'])).to eq(1)

          expect($stdout.string).to eq(<<~RESULT)
            == example.rb ==
            C:  1:  1: CustomCops/NoMethods: Methods are not allowed.

            1 file inspected, 1 offense detected
          RESULT
          expect($stderr.string).not_to include('CustomCops/NoMethods has the wrong namespace')
        end
      end

      context 'when the cop name duplicates a built-in cop' do
        before do
          create_file('custom_cops.rb', <<~RUBY)
            module CustomCops
              class MethodLength < RuboCop::Cop::Base
                MSG = 'Method is too long.'

                def on_send(node)
                  add_offense(node)
                end
              end
            end
          RUBY
        end

        it 'runs the correct cop without warnings' do
          expect(cli.run(['--format', 'simple',
                          '--only', 'CustomCops/MethodLength',
                          'example.rb'])).to eq(1)

          expect($stdout.string).to eq(<<~RESULT)
            == example.rb ==
            C:  1:  1: CustomCops/MethodLength: Method is too long.

            1 file inspected, 1 offense detected
          RESULT
          expect($stderr.string).not_to include('CustomCops/MethodLength has the wrong namespace')
        end
      end
    end
  end

  describe '--except' do
    context 'when one name is given' do
      it 'exits with error if the cop name is incorrect' do
        create_file('example.rb', ['if x== 0 ', "\ty", 'end'])
        expect(cli.run(['--except', 'Style/123'])).to eq(2)
        expect($stderr.string).to include('Unrecognized cop or department: Style/123.')
      end

      it 'exits with error if an empty string is given' do
        create_file('example.rb', 'x')
        expect(cli.run(['--except', ''])).to eq(2)
        expect($stderr.string).to include('Unrecognized cop or department: .')
      end

      it 'displays correction candidate if an incorrect cop name is given' do
        create_file('example.rb', 'x')
        expect(cli.run(['--except', 'Style/BlockComment'])).to eq(2)
        expect($stderr.string).to include('Unrecognized cop or department: Style/BlockComment.')
        expect($stderr.string).to include('Did you mean? Style/BlockComments')
      end

      %w[Syntax Lint/Syntax].each do |name|
        it "exits with error if #{name} is given" do
          create_file('example.rb', 'x ')
          expect(cli.run(['--except', name])).to eq(2)
          expect($stderr.string).to include('Syntax checking cannot be turned off.')
        end
      end
    end

    context 'when two cop plus one namespace are given' do
      it 'runs all cops except the given' do
        # The disable comment should not be reported as unnecessary (even if
        # it is) since --except overrides configuration.
        create_file('example.rb', ['# rubocop:disable LineLength', 'if x== 0 ', "\ty = 3", 'end'])
        expect(cli.run(['--format', 'offenses',
                        '--except', 'Style/IfUnlessModifier,Lint/UselessAssignment,Layout',
                        'example.rb'])).to eq(1)
        # NOTE: No Lint/UselessAssignment offense.
        expect($stdout.string)
          .to eq(<<~RESULT)

            1  Lint/MissingCopEnableDirective
            1  Migration/DepartmentName [Safe Correctable]
            1  Style/FrozenStringLiteralComment [Unsafe Correctable]
            1  Style/NumericPredicate [Unsafe Correctable]
            --
            4  Total in 1 file

          RESULT
      end
    end

    context 'when one cop plus `Lint/RedundantCopDisableDirective` are given' do
      it 'runs all cops except the given' do
        create_file('example.rb', ['# rubocop:disable LineLength', 'if x== 0 ', "\ty = 3", 'end'])
        expect(cli.run(['--format', 'offenses',
                        '--except', 'Style/IfUnlessModifier,Lint/RedundantCopDisableDirective',
                        'example.rb'])).to eq(1)
        expect($stdout.string)
          .to eq(<<~RESULT)

            1  Layout/IndentationStyle [Safe Correctable]
            1  Layout/IndentationWidth [Safe Correctable]
            1  Layout/SpaceAroundOperators [Safe Correctable]
            1  Layout/TrailingWhitespace [Safe Correctable]
            1  Lint/MissingCopEnableDirective
            1  Lint/UselessAssignment [Safe Correctable]
            1  Migration/DepartmentName [Safe Correctable]
            1  Style/FrozenStringLiteralComment [Unsafe Correctable]
            1  Style/NumericPredicate [Unsafe Correctable]
            --
            9  Total in 1 file

          RESULT
      end
    end

    context 'when one cop is given without namespace' do
      it 'disables the given cop' do
        create_file('example.rb', ['if x== 0 ', "\ty", 'end'])

        cli.run(['--format', 'offenses', '--except', 'Style/IfUnlessModifier', 'example.rb'])
        with_option = $stdout.string
        $stdout = StringIO.new
        cli.run(['--format', 'offenses', 'example.rb'])
        without_option = $stdout.string

        expect($stderr.string).to eq('')
        expect(without_option.split($RS) - with_option.split($RS))
          .to eq(['1  Style/IfUnlessModifier [Safe Correctable]', '7  Total in 1 file'])
      end
    end

    context 'when several cops are given' do
      %w[RedundantCopDisableDirective
         Lint/RedundantCopDisableDirective Lint].each do |cop_name|
        it "disables the given cops including #{cop_name}" do
          create_file('example.rb', ['if x== 100000000000000 ', "\ty", 'end # rubocop:disable all'])
          expect(cli.run(['--format', 'offenses',
                          '--except',
                          'Style/IfUnlessModifier,Layout/IndentationStyle,' \
                          "Layout/SpaceAroundOperators,#{cop_name}",
                          'example.rb'])).to eq(1)
          if cop_name == 'RedundantCopDisableDirective'
            expect($stderr.string.chomp)
              .to eq('--except option: Warning: no department given for ' \
                     'RedundantCopDisableDirective.')
          end
          expect($stdout.string)
            .to eq(<<~RESULT)

              1  Layout/IndentationWidth [Safe Correctable]
              1  Layout/TrailingWhitespace [Safe Correctable]
              1  Style/FrozenStringLiteralComment [Unsafe Correctable]
              1  Style/NumericLiterals [Safe Correctable]
              --
              4  Total in 1 file

            RESULT
        end
      end
    end

    context 'when a cop name is not specified' do
      it 'displays how to use `--except` option' do
        expect(cli.run(%w[--except])).to eq(2)
        expect($stderr.string).to eq(<<~MESSAGE)
          --except argument should be [COP1,COP2,...].
        MESSAGE
      end
    end
  end

  describe '--lint' do
    it 'runs only lint cops' do
      create_file('example.rb',
                  ['if 0 ',
                   "\ty",
                   "\tz # rubocop:disable Layout/IndentationStyle",
                   'end'])
      # IfUnlessModifier depends on the configuration of LineLength.

      expect(cli.run(['--format', 'simple', '--lint', 'example.rb'])).to eq(1)
      expect($stdout.string)
        .to eq(<<~RESULT)
          == example.rb ==
          W:  1:  4: [Correctable] Lint/LiteralAsCondition: Literal 0 appeared as a condition.

          1 file inspected, 1 offense detected, 1 offense autocorrectable
        RESULT
    end
  end

  describe '-d/--debug' do
    before { RuboCop::ConfigLoader.default_configuration = nil }

    it 'shows config files' do
      create_file('example1.rb', "\tputs 0")
      expect(cli.run(['--debug', 'example1.rb'])).to eq(1)
      home = File.dirname(File.dirname(File.dirname(File.dirname(__FILE__))))
      expect($stdout.string)
        .to include("For #{abs('')}: " \
                    "Default configuration from #{home}/config/default.yml")
    end

    it 'shows cop names' do
      create_file('example1.rb', 'puts 0 ')
      file = abs('example1.rb')

      expect(cli.run(['--format', 'emacs', '--debug', 'example1.rb'])).to eq(1)
      expect($stdout.string)
        .to include("#{file}:1:7: C: [Correctable] Layout/TrailingWhitespace: Trailing " \
                    "whitespace detected.\n")
    end
  end

  describe '--display-time' do
    before { create_empty_file('example1.rb') }

    regex = /Finished in [0-9]*\.[0-9]{1,5} seconds/

    context 'without --display-time' do
      it 'does not display elapsed time in seconds' do
        expect(cli.run(['example1.rb'])).to eq(0)
        expect($stdout.string).not_to match(regex)
      end
    end

    context 'with --display-time' do
      it 'displays elapsed time in seconds' do
        expect(cli.run(['--display-time', 'example1.rb'])).to eq(0)
        expect($stdout.string).to match(regex)
      end
    end
  end

  describe '-D/--display-cop-names' do
    before { create_file('example1.rb', 'puts 0 # rubocop:disable NumericLiterals ') }

    let(:file) { abs('example1.rb') }

    it 'shows cop names' do
      expect(cli.run(['--format', 'emacs', '--display-cop-names', 'example1.rb'])).to eq(1)
      expect($stdout.string).to eq(<<~RESULT)
        #{file}:1:1: C: [Correctable] Style/FrozenStringLiteralComment: Missing frozen string literal comment.
        #{file}:1:8: W: [Correctable] Lint/RedundantCopDisableDirective: Unnecessary disabling of `Style/NumericLiterals`.
        #{file}:1:26: C: [Correctable] Migration/DepartmentName: Department name is missing.
        #{file}:1:41: C: [Correctable] Layout/TrailingWhitespace: Trailing whitespace detected.
      RESULT
    end

    context '--no-display-cop-names' do
      it 'does not show cop names' do
        expect(cli.run(['--format', 'emacs', '--no-display-cop-names', 'example1.rb'])).to eq(1)
        expect($stdout.string).to eq(<<~RESULT)
          #{file}:1:1: C: [Correctable] Missing frozen string literal comment.
          #{file}:1:8: W: [Correctable] Unnecessary disabling of `Style/NumericLiterals`.
          #{file}:1:26: C: [Correctable] Department name is missing.
          #{file}:1:41: C: [Correctable] Trailing whitespace detected.
        RESULT
      end
    end

    context 'DisplayCopNames: false in .rubocop.yml' do
      before do
        create_file('.rubocop.yml', <<~YAML)
          AllCops:
            DisplayCopNames: false
        YAML
      end

      it 'shows cop names' do
        expect(cli.run(['--format', 'emacs', '--display-cop-names', 'example1.rb'])).to eq(1)
        expect($stdout.string).to eq(<<~RESULT)
          #{file}:1:1: C: [Correctable] Style/FrozenStringLiteralComment: Missing frozen string literal comment.
          #{file}:1:8: W: [Correctable] Lint/RedundantCopDisableDirective: Unnecessary disabling of `Style/NumericLiterals`.
          #{file}:1:26: C: [Correctable] Migration/DepartmentName: Department name is missing.
          #{file}:1:41: C: [Correctable] Layout/TrailingWhitespace: Trailing whitespace detected.
        RESULT
      end

      context 'without --display-cop-names' do
        it 'does not show cop names' do
          expect(cli.run(['--format', 'emacs', 'example1.rb'])).to eq(1)
          expect($stdout.string).to eq(<<~RESULT)
            #{file}:1:1: C: [Correctable] Missing frozen string literal comment.
            #{file}:1:8: W: [Correctable] Unnecessary disabling of `Style/NumericLiterals`.
            #{file}:1:26: C: [Correctable] Department name is missing.
            #{file}:1:41: C: [Correctable] Trailing whitespace detected.
          RESULT
        end
      end
    end
  end

  describe '-E/--extra-details' do
    it 'shows extra details' do
      create_file('example1.rb', 'puts 0 # rubocop:disable Style/NumericLiterals ')
      create_file('.rubocop.yml', <<~YAML)
        Layout/TrailingWhitespace:
          Details: Trailing space is just sloppy.
      YAML
      file = abs('example1.rb')

      expect(cli.run(['--format', 'emacs', '--extra-details', 'example1.rb'])).to eq(1)
      expect($stdout.string).to eq(<<~RESULT)
        #{file}:1:1: C: [Correctable] Style/FrozenStringLiteralComment: Missing frozen string literal comment.
        #{file}:1:8: W: [Correctable] Lint/RedundantCopDisableDirective: Unnecessary disabling of `Style/NumericLiterals`.
        #{file}:1:47: C: [Correctable] Layout/TrailingWhitespace: Trailing whitespace detected. Trailing space is just sloppy.
      RESULT

      expect($stderr.string).to eq('')
    end
  end

  describe '-S/--display-style-guide' do
    it 'shows style guide entry' do
      create_file('example1.rb', 'puts 0 ')
      file = abs('example1.rb')
      url = 'https://rubystyle.guide#no-trailing-whitespace'

      expect(cli.run(['--format', 'emacs', '--display-style-guide', 'example1.rb'])).to eq(1)
      expect($stdout.string.lines.to_a[-1])
        .to eq("#{file}:1:7: C: [Correctable] Layout/TrailingWhitespace: " \
               "Trailing whitespace detected. (#{url})\n")
    end

    it 'shows reference entry' do
      create_file('example1.rb', "JSON.load('{}')")
      file = abs('example1.rb')
      urls = 'https://ruby-doc.org/stdlib-2.7.0/libdoc/json/rdoc/JSON.html#method-i-load, ' \
             'https://bugs.ruby-lang.org/issues/19528'

      expect(cli.run(['--format', 'emacs', '--display-style-guide', 'example1.rb'])).to eq(1)

      output = "#{file}:1:6: W: [Correctable] Security/JSONLoad: " \
               "Prefer `JSON.parse` over `JSON.load`. (#{urls})"
      expect($stdout.string.lines.to_a[-1]).to eq([output, ''].join("\n"))
    end

    it 'shows style guide and reference entries' do
      create_file('example1.rb', '$foo = 1')
      file = abs('example1.rb')
      style_guide_link = 'https://rubystyle.guide#instance-vars'
      reference_link = 'https://www.zenspider.com/ruby/quickref.html'

      expect(cli.run(['--format', 'emacs', '--display-style-guide', 'example1.rb'])).to eq(1)

      output = "#{file}:1:1: C: Style/GlobalVars: " \
               'Do not introduce global variables. ' \
               "(#{style_guide_link}, #{reference_link})"
      expect($stdout.string.lines.to_a[-1]).to eq([output, ''].join("\n"))
    end
  end

  describe '--show-cops' do
    shared_examples('prints config') do
      it 'prints the current configuration' do
        out = stdout.lines.to_a
        printed_config = if defined?(YAML.unsafe_load) # RUBY_VERSION >= '3.1.0'
                           YAML.unsafe_load(out.join)
                         else
                           YAML.load(out.join) # rubocop:disable Security/YAMLLoad -- the input is written by this spec
                         end

        expected_cop_names.each do |cop_name|
          global_conf[cop_name].each do |key, value|
            printed_value = printed_config[cop_name][key]
            expect(printed_value).to eq(value)
          end
        end
      end
    end

    let(:expected_cop_names) { (arguments[0] || '').split(',') }

    let(:cops) { RuboCop::Cop::Registry.all }
    let(:registry) { RuboCop::Cop::Registry.global }

    let(:global_conf) do
      config_path = RuboCop::ConfigLoader.configuration_file_for(Dir.pwd.to_s)
      RuboCop::ConfigLoader.configuration_from_file(config_path)
    end

    let(:stdout) { $stdout.string }

    before do
      create_file('.rubocop.yml', <<~YAML)
        Layout/LineLength:
          Max: 110
        Lint/DeprecatedConstants:
          inherit_mode:
            merge:
              - DeprecatedConstants
          DeprecatedConstants:
            MY_CONST:
              Alternative: 'MyConst'
              DeprecatedVersion: '2.7'
      YAML

      cli.run(['--show-cops'] + arguments)
    end

    context 'with no args' do
      let(:arguments) { [] }

      # Extracts the first line out of the description
      def short_description_of_cop(cop)
        desc = full_description_of_cop(cop)
        desc ? desc.lines.first.strip : ''
      end

      # Gets the full description of the cop or nil if no description is set.
      def full_description_of_cop(cop)
        cop_config = global_conf.for_cop(cop)
        cop_config['Description']
      end

      it 'prints all available cops and their description' do
        cops.each do |cop|
          expect(stdout).to include(cop.cop_name)
          # Because of line breaks, we will only find the beginning.
          expect(stdout).to include(short_description_of_cop(cop)[0..60])
        end
      end

      it 'prints all departments' do
        registry.departments.each do |department|
          expect(stdout).to include(department.to_s)
        end
      end

      it 'prints all cops in their right department listing' do
        lines = stdout.lines
        lines.slice_before(/Department /).each do |slice|
          departments = registry.departments.map(&:to_s)
          current = departments.delete(slice.shift[/Department '(?<c>[^']+)'/, 'c'])

          # all cops in their department listing
          registry.with_department(current).each do |cop|
            expect(slice).to be_any { |l| l.include? cop.cop_name }
          end

          # no cop in wrong department listing
          departments.each do |department|
            registry.with_department(department).each do |cop|
              expect(slice).not_to be_any { |l| l.include? cop.cop_name }
            end
          end
        end
      end

      it_behaves_like 'prints config'
    end

    context 'with one cop given' do
      let(:arguments) { ['Layout/IndentationStyle'] }

      it 'prints that cop and nothing else' do
        expect(stdout).to match(
          ['# Supports --autocorrect',
           'Layout/IndentationStyle:',
           '  Description: Consistent indentation either with tabs only or spaces only.',
           /^  StyleGuide: ('|")#spaces-indentation('|")$/,
           '  Enabled: true',
           /^  VersionAdded: '[0-9.]+'$/,
           /^  VersionChanged: '[0-9.]+'$/,
           '  IndentationWidth:'].join("\n")
        )
      end

      it_behaves_like 'prints config'
    end

    context 'with one cop given and inherit_mode set in its local configuration' do
      let(:arguments) { ['Lint/DeprecatedConstants'] }

      it 'prints that cop including inherit_mode' do
        expect(stdout).to match(
          ['# Supports --autocorrect',
           'Lint/DeprecatedConstants:',
           '  Description: Checks for deprecated constants.',
           '  Enabled: pending',
           /^  VersionAdded: '[0-9.]+'$/,
           /^  VersionChanged: ('[0-9.]+'|"<<next>>")$/,
           '  DeprecatedConstants: # .rubocop.yml',
           '    NIL:',
           '      Alternative: nil',
           "      DeprecatedVersion: '2.4'",
           "    'TRUE':",
           "      Alternative: 'true'",
           "      DeprecatedVersion: '2.4'",
           "    'FALSE':",
           "      Alternative: 'false'",
           "      DeprecatedVersion: '2.4'",
           '    Net::HTTPServerException:',
           '      Alternative: Net::HTTPClientException',
           "      DeprecatedVersion: '2.6'",
           '    Random::DEFAULT:',
           '      Alternative: Random.new',
           "      DeprecatedVersion: '3.0'",
           '    Struct::Group:',
           '      Alternative: Etc::Group',
           "      DeprecatedVersion: '3.0'",
           '    Struct::Passwd:',
           '      Alternative: Etc::Passwd',
           "      DeprecatedVersion: '3.0'",
           '    MY_CONST:',
           '      Alternative: MyConst',
           "      DeprecatedVersion: '2.7'",
           '  inherit_mode: # .rubocop.yml',
           '    merge:',
           '    - DeprecatedConstants'].join("\n")
        )
      end
    end

    context 'with a cop containing a wildcard' do
      let(:arguments) { ['Layout/Indentation*'] }
      let(:expected_cop_names) do
        ['Layout/IndentationConsistency', 'Layout/IndentationStyle', 'Layout/IndentationWidth']
      end

      it_behaves_like 'prints config'
    end

    context 'with two cops given' do
      let(:arguments) { ['Layout/IndentationStyle,Layout/LineLength'] }

      it_behaves_like 'prints config'
    end

    context 'with one of the cops misspelled' do
      let(:arguments) { ['Layout/IndentationStyle,Lint/X123'] }

      it 'skips the unknown cop' do
        expect(stdout).to match(
          ['# Supports --autocorrect',
           'Layout/IndentationStyle:',
           '  Description: Consistent indentation either with tabs only or spaces only.',
           /^  StyleGuide: ('|")#spaces-indentation('|")$/,
           '  Enabled: true'].join("\n")
        )
      end
    end

    context 'with --force-default-config' do
      let(:arguments) { ['Layout/LineLength', '--force-default-config'] }

      it 'prioritizes default config' do
        expect(YAML.safe_load(stdout)['Layout/LineLength']['Max']).to eq(120)
      end
    end
  end

  describe '--explain' do
    let(:stdout) { $stdout.string }
    let(:stderr) { $stderr.string }

    it 'reports the description, properties and references of a cop' do
      cli.run(['--explain', 'Style/StringLiterals'])

      expect(stdout).to include('Style/StringLiterals')
      expect(stdout).to include('Checks if uses of quotes match the configured preference.')
      expect(stdout).to include('Autocorrect: safe, applied by -a')
      expect(stdout).to include('https://docs.rubocop.org/rubocop/cops_style.html#stylestringliterals')
    end

    it 'reports the configurable options with their current values' do
      cli.run(['--explain', 'Style/StringLiterals'])

      expect(stdout).to include('EnforcedStyle: single_quotes')
      expect(stdout).to include('SupportedStyles: single_quotes, double_quotes')
    end

    it 'reports the examples from the cop documentation' do
      cli.run(['--explain', 'Style/StringLiterals'])

      expect(stdout).to include('Example: EnforcedStyle: single_quotes (default)')
      expect(stdout).to include('# bad')
      expect(stdout).to include('# good')
    end

    it 'reports the files a cop is scoped to' do
      cli.run(['--explain', 'Bundler/OrderedGems'])

      expect(stdout).to match(/^  Applies to:\s+.*Gemfile/)
    end

    it 'reports the files a cop is kept away from, relative to the project' do
      create_file('.rubocop.yml', <<~YAML)
        Style/Semicolon:
          Exclude:
            - 'db/schema.rb'
      YAML
      cli.run(['--explain', 'Style/Semicolon'])

      expect(stdout).to match(%r{^  Excludes:\s+db/schema\.rb$})
    end

    it 'says nothing about scope for a cop that runs everywhere' do
      cli.run(['--explain', 'Style/Semicolon'])

      expect(stdout).not_to include('Applies to:')
      expect(stdout).not_to include('Excludes:')
    end

    it 'reports the safety note of a cop that is unsafe to autocorrect' do
      cli.run(['--explain', 'Style/FrozenStringLiteralComment'])

      expect(stdout).to include('Autocorrect: unsafe, applied by -A only')
      expect(stdout).to include('Safety')
    end

    it 'reports autocorrection as disabled when the configuration turns it off' do
      create_file('.rubocop.yml', <<~YAML)
        Style/StringLiterals:
          AutoCorrect: false
      YAML
      cli.run(['--explain', 'Style/StringLiterals'])

      expect(stdout).to include('Autocorrect: disabled')
    end

    it 'reports that a contextual correction is not applied through LSP or MCP' do
      cli.run(['--explain', 'Lint/UselessAssignment'])

      expect(stdout)
        .to include('Autocorrect: safe, applied by -a, but through LSP or MCP only on request')
    end

    it 'does not repeat the description as a details section' do
      cli.run(['--explain', 'Style/Semicolon'])

      description = 'Checks for multiple expressions placed on the same line.'
      expect(stdout.scan(description).size).to eq(1)
    end

    it 'fails with a suggestion when the cop name is not recognized' do
      expect(cli.run(['--explain', 'Style/StringLiteral'])).to eq(2)
      expect(stderr).to include('Unrecognized cop: Style/StringLiteral.')
      expect(stderr).to include('Did you mean? Style/StringLiterals')
    end

    it 'fails without a suggestion when nothing is close' do
      expect(cli.run(['--explain', 'Totally/Made Up'])).to eq(2)
      expect(stderr).to include('Unrecognized cop: Totally/Made Up.')
      expect(stderr).not_to include('Did you mean?')
    end

    it 'explains every cop in a comma separated list' do
      cli.run(['--explain', 'Style/Semicolon,Layout/LineLength'])

      expect(stdout).to match(%r{^Style/Semicolon$})
      expect(stdout).to match(%r{^Layout/LineLength$})
    end

    it 'still explains the cops it recognized when one name is wrong' do
      expect(cli.run(['--explain', 'Style/Semicolon,Style/StringLiteral'])).to eq(2)

      expect(stdout).to match(%r{^Style/Semicolon$})
      expect(stderr).to include('Unrecognized cop: Style/StringLiteral.')
    end

    it 'says so when given a department rather than a cop' do
      expect(cli.run(['--explain', 'Metrics'])).to eq(2)

      expect(stderr).to include('Metrics is a department, not a cop.')
      expect(stderr).to include('Metrics/')
    end
  end

  describe '--show-cops with names it does not recognize' do
    let(:stdout) { $stdout.string }
    let(:stderr) { $stderr.string }

    it 'reports an unrecognized cop rather than printing nothing' do
      expect(cli.run(['--show-cops', 'Foo/Bar'])).to eq(2)
      expect(stderr).to include('Unrecognized cop: Foo/Bar.')
    end

    it 'says so when given a department' do
      expect(cli.run(['--show-cops', 'Layout'])).to eq(2)
      expect(stderr).to include('Layout is a department, not a cop.')
    end

    it 'still prints the config of the cops it recognized' do
      expect(cli.run(['--show-cops', 'Layout/LineLength,Foo/Bar'])).to eq(2)
      expect(stdout).to include('Layout/LineLength:')
      expect(stderr).to include('Unrecognized cop: Foo/Bar.')
    end

    it 'accepts a wildcard that matches nothing, since it is a pattern' do
      expect(cli.run(['--show-cops', 'Foo/*'])).to eq(0)
      expect(stderr).to be_empty
    end
  end

  describe '--show-cops with settings from several files' do
    before do
      create_file('base.yml', <<~YAML)
        Metrics/MethodLength:
          Max: 15
          CountAsOne:
            - array
        Style/BlockComments:
          Description: >-
            A description that is long enough to take more than a single line
            of the output, which is where a comment after it would end up inside.
      YAML
      create_file('.rubocop.yml', <<~YAML)
        inherit_from: base.yml
        Metrics/MethodLength:
          Max: 20
      YAML
    end

    it 'says which file sets each parameter that is not at its default' do
      cli.run(['--show-cops', 'Metrics/MethodLength'])

      expect($stdout.string).to include(<<~YAML)
        CountComments: false
          Max: 20 # .rubocop.yml
          CountAsOne: # base.yml
          - array
          AllowedMethods: []
      YAML
    end

    it 'puts the file above a value that takes more than one line' do
      cli.run(['--show-cops', 'Style/BlockComments'])

      expect($stdout.string).to include(
        "Style/BlockComments:\n  # base.yml\n  Description: A description that is long enough"
      )
    end

    it 'still prints valid YAML' do
      cli.run(['--show-cops', 'Metrics/MethodLength,Style/BlockComments'])
      printed = YAML.safe_load($stdout.string)

      expect(printed['Metrics/MethodLength']).to include('Max' => 20, 'CountAsOne' => ['array'])
      expect(printed['Style/BlockComments']['Description']).to end_with('end up inside.')
    end
  end

  describe '--show-docs-url' do
    let(:stdout) { $stdout.string }
    let(:stderr) { $stderr.string }
    let(:cmd) { cli.run(['--show-docs-url'] + arguments) }

    context 'with an unrecognized cop' do
      let(:arguments) { ['Foo/Bar'] }

      it 'reports the name rather than silently skipping it' do
        expect(cmd).to eq(2)
        expect(stderr).to include('Unrecognized cop: Foo/Bar.')
      end
    end

    context 'with a department' do
      let(:arguments) { ['Layout'] }

      it 'says it is a department and names a cop in it' do
        expect(cmd).to eq(2)
        expect(stderr).to include('Layout is a department, not a cop.')
      end
    end

    context 'with a good cop and a bad one' do
      let(:arguments) { ['Layout/IndentationStyle,Foo/Bar'] }

      it 'still prints the url it could resolve' do
        expect(cmd).to eq(2)
        expect(stdout).to include('cops_layout.html#layoutindentationstyle')
        expect(stderr).to include('Unrecognized cop: Foo/Bar.')
      end
    end

    context 'with no args' do
      let(:arguments) { [] }

      it 'returns base url to documentation' do
        cmd
        expect(stdout).to eq(<<~RESULT)
          https://docs.rubocop.org/rubocop

        RESULT
      end
    end

    context 'with one cop given' do
      let(:arguments) { ['Layout/IndentationStyle'] }

      it 'returns documentation url for given cop' do
        cmd
        expect(stdout).to eq(<<~RESULT)
          https://docs.rubocop.org/rubocop/cops_layout.html#layoutindentationstyle

        RESULT
      end
    end

    context 'with two cops given' do
      let(:arguments) { ['Layout/IndentationStyle,Layout/LineLength'] }

      it 'returns documentation urls for given cops' do
        cmd
        expect(stdout).to eq(<<~RESULT)
          https://docs.rubocop.org/rubocop/cops_layout.html#layoutindentationstyle
          https://docs.rubocop.org/rubocop/cops_layout.html#layoutlinelength

        RESULT
      end

      context 'with one of the cops misspelled' do
        let(:arguments) { ['Layout/IndentationStyle,Lint/X123'] }

        it 'skips the unknown cop' do
          cmd
          expect(stdout).to eq(<<~RESULT)
            https://docs.rubocop.org/rubocop/cops_layout.html#layoutindentationstyle

          RESULT
        end
      end

      context 'with a DocumentationBaseURL specified' do
        let(:arguments) { ['Layout/IndentationStyle,Style/AsciiComments'] }

        before do
          create_file('.rubocop.yml', <<~YAML)
            Style:
              DocumentationBaseURL: https://docs.rubocop.org/rubocop-style
          YAML
        end

        it 'builds the doc url using value supplied' do
          cmd
          expect(stdout).to eq(<<~RESULT)
            https://docs.rubocop.org/rubocop/cops_layout.html#layoutindentationstyle
            https://docs.rubocop.org/rubocop-style/cops_style.html#styleasciicomments

          RESULT
        end
      end

      context 'with a custom cop without DocumentationBaseURL specified' do
        let(:arguments) { ['Layout/IndentationStyle,Test/AlignmentDirective'] }

        it 'skips the cop without documentation url' do
          cmd
          expect(stdout).to eq(<<~RESULT)
            https://docs.rubocop.org/rubocop/cops_layout.html#layoutindentationstyle

          RESULT
        end
      end

      context 'with a custom cop with DocumentationBaseURL specified' do
        let(:arguments) { ['Layout/IndentationStyle,Test/AlignmentDirective'] }

        before do
          create_file('.rubocop.yml', <<~YAML)
            Test:
              DocumentationBaseURL: https://example.com
          YAML
        end

        it 'builds the doc urls' do
          cmd
          expect(stdout).to eq(<<~RESULT)
            https://docs.rubocop.org/rubocop/cops_layout.html#layoutindentationstyle
            https://example.com/cops_test.html#testalignmentdirective

          RESULT
        end
      end
    end
  end

  describe '-f/--format' do
    let(:target_file) { 'example.rb' }

    before { create_file(target_file, '#' * 130) }

    describe 'builtin formatters' do
      context 'when simple format is specified' do
        it 'outputs with simple format' do
          cli.run(['--format', 'simple', 'example.rb'])
          expect($stdout.string).to include(<<~RESULT)
            == #{target_file} ==
            C:  1:  1: [Correctable] Style/FrozenStringLiteralComment: Missing frozen string literal comment.
            C:  1:121: Layout/LineLength: Line is too long. [130/120]

            1 file inspected, 2 offenses detected, 1 offense autocorrectable
          RESULT
        end
      end

      %w[html json].each do |format|
        context "when #{format} format is specified" do
          context 'and offenses come from the cache' do
            context 'and a message has binary encoding' do
              let(:message_from_cache) do
                (+'Cyclomatic complexity for 文 is too high. [8/6]').force_encoding('ASCII-8BIT')
              end
              let(:data_from_cache) do
                [
                  {
                    'severity' => 'convention',
                    'location' => { 'begin_pos' => 18, 'end_pos' => 21 },
                    'message' => message_from_cache,
                    'cop_name' => 'Metrics/CyclomaticComplexity',
                    'status' => 'unsupported'
                  }
                ]
              end

              it "outputs #{format.upcase} code without crashing" do
                create_file('example.rb', <<~RUBY)
                  def 文
                    b if a
                    b if a
                    b if a
                    b if a
                    b if a
                    b if a
                    b if a
                  end
                RUBY
                # Stub out the JSON.load call used by the cache mechanism, so
                # we can test what happens when an offense message has
                # ASCII-8BIT encoding and contains a non-7bit-ascii character.
                allow(JSON).to receive(:load).and_return(data_from_cache)

                2.times do
                  # The second run (and possibly the first) should hit the
                  # cache.
                  expect(cli.run(['--format', format,
                                  '--only', 'Metrics/CyclomaticComplexity']))
                    .to eq(1)
                end
                expect($stderr.string).to eq('')
              end
            end
          end
        end
      end

      # rubocop:disable-next Layout/LineContinuationLeadingSpace -- the source under test is what it is
      context 'when clang format is specified' do
        it 'outputs with clang format' do
          create_file('example1.rb', ['x= 0 ', '#' * 130, 'y ', 'puts x'])
          create_file('example2.rb', <<~RUBY)
            # frozen_string_literal: true

            \tx
            def a
               puts
            end
          RUBY
          create_file('example3.rb', <<~RUBY)
            def badName
              if something
                test
                end
            end
          RUBY
          expect(cli.run(['--format', 'clang', 'example1.rb',
                          'example2.rb', 'example3.rb']))
            .to eq(1)
          expect($stdout.string).to eq([
            'example1.rb:1:1: C: [Correctable] Style/FrozenStringLiteralComment: ' \
            'Missing frozen string literal comment.',
            'x= 0 ',
            '^',
            'example1.rb:1:2: C: [Correctable] Layout/SpaceAroundOperators: ' \
            'Surrounding space missing for operator =.',
            'x= 0 ',
            ' ^',
            'example1.rb:1:5: C: [Correctable] Layout/TrailingWhitespace: ' \
            'Trailing whitespace detected.',
            'x= 0 ',
            '    ^',
            'example1.rb:2:121: C: Layout/LineLength: ' \
            'Line is too long. [130/120]',
            '###################################################' \
            '###################################################' \
            '############################',
            '                                                   ' \
            '                                                   ' \
            '                  ^^^^^^^^^^',
            'example1.rb:3:2: C: [Correctable] Layout/TrailingWhitespace: ' \
            'Trailing whitespace detected.',
            'y ',
            ' ^',
            'example2.rb:1:1: C: [Correctable] Layout/CommentIndentation: ' \
            'Incorrect indentation detected (column 0 instead of 1).',
            '# frozen_string_literal: true',
            '^^^^^^^^^^^^^^^^^^^^^^^^^^^^^',
            'example2.rb:3:1: C: [Correctable] Layout/IndentationStyle: ' \
            'Tab detected in indentation.',
            "\tx",
            '^',
            'example2.rb:3:2: C: [Correctable] Layout/InitialIndentation: ' \
            'Indentation of first line in file detected.',
            "\tx",
            "\t^",
            'example2.rb:4:1: C: [Correctable] Layout/IndentationConsistency: ' \
            'Inconsistent indentation detected.',
            'def a ...',
            '^^^^^',
            'example2.rb:5:1: C: [Correctable] Layout/IndentationWidth: ' \
            'Use 2 (not 3) spaces for indentation.',
            '   puts',
            '^^^',
            'example3.rb:1:1: C: [Correctable] Style/FrozenStringLiteralComment: ' \
            'Missing frozen string literal comment.',
            'def badName',
            '^',
            'example3.rb:1:5: C: Naming/MethodName: ' \
            'Use snake_case for method names.',
            'def badName',
            '    ^^^^^^^',
            'example3.rb:2:3: C: [Correctable] Style/GuardClause: ' \
            'Use a guard clause (return unless something) instead of ' \
            'wrapping the code inside a conditional expression.',
            '  if something',
            '  ^^',
            'example3.rb:2:3: C: [Correctable] Style/IfUnlessModifier: ' \
            'Favor modifier if usage when having a single-line body. ' \
            'Another good alternative is the usage of control flow &&/||.',
            '  if something',
            '  ^^',
            'example3.rb:4:5: W: [Correctable] Layout/EndAlignment: ' \
            'end at 4, 4 is not aligned with if at 2, 2.',
            '    end',
            '    ^^^',
            '',
            '3 files inspected, 15 offenses detected, 13 offenses autocorrectable',
            ''
          ].join("\n"))
        end
      end

      context 'when emacs format is specified' do
        it 'outputs with emacs format' do
          create_file('example1.rb', ['# frozen_string_literal: true', '', 'x= 0 ', 'y ', 'puts x'])
          create_file('example2.rb', <<~RUBY)
            # frozen_string_literal: true

            \tx = 0
            puts x
          RUBY
          expect(cli.run(['--format', 'emacs', 'example1.rb', 'example2.rb'])).to eq(1)
          expected_output = <<~RESULT
            #{abs('example1.rb')}:3:2: C: [Correctable] Layout/SpaceAroundOperators: Surrounding space missing for operator `=`.
            #{abs('example1.rb')}:3:5: C: [Correctable] Layout/TrailingWhitespace: Trailing whitespace detected.
            #{abs('example1.rb')}:4:2: C: [Correctable] Layout/TrailingWhitespace: Trailing whitespace detected.
            #{abs('example2.rb')}:1:1: C: [Correctable] Layout/CommentIndentation: Incorrect indentation detected (column 0 instead of 1).
            #{abs('example2.rb')}:3:1: C: [Correctable] Layout/IndentationStyle: Tab detected in indentation.
            #{abs('example2.rb')}:3:2: C: [Correctable] Layout/InitialIndentation: Indentation of first line in file detected.
            #{abs('example2.rb')}:4:1: C: [Correctable] Layout/IndentationConsistency: Inconsistent indentation detected.
          RESULT
          expect($stdout.string).to eq(expected_output)
        end
      end

      context 'when unknown format name is specified' do
        it 'aborts with error message' do
          expect(cli.run(['--format', 'unknown', 'example.rb'])).to eq(2)
          expect($stderr.string).to include('Formatter "unknown" not found')
        end
      end

      context 'when wrong similar format name is specified' do
        it 'aborts with error message' do
          expect(cli.run(['--format', 'quite', 'example.rb'])).to eq(2)
          expect($stderr.string).to include('Formatter "quite" not found. Did you mean? "quiet"')
        end
      end
    end

    describe 'custom formatter' do
      let(:target_file) { abs('example.rb') }

      before do
        stub_const('MyTool::RuboCopFormatter',
                   Class.new(RuboCop::Formatter::BaseFormatter) do
                     def started(all_files)
                       output.puts "started: #{all_files.join(',')}"
                     end

                     def file_started(file, _options)
                       output.puts "file_started: #{file}"
                     end

                     def file_finished(file, _offenses)
                       output.puts "file_finished: #{file}"
                     end

                     def finished(processed_files)
                       output.puts "finished: #{processed_files.join(',')}"
                     end
                   end)
      end

      context 'when a class name is specified' do
        it 'uses the class as a formatter' do
          cli.run(['--format', 'MyTool::RuboCopFormatter', 'example.rb'])
          expect($stdout.string).to eq(<<~RESULT)
            started: #{target_file}
            file_started: #{target_file}
            file_finished: #{target_file}
            finished: #{target_file}
          RESULT
        end

        it 'accepts fully qualified class name' do
          cli.run(['--format', '::MyTool::RuboCopFormatter', 'example.rb'])
          expect($stdout.string).to eq(<<~RESULT)
            started: #{target_file}
            file_started: #{target_file}
            file_finished: #{target_file}
            finished: #{target_file}
          RESULT
        end
      end

      context 'when unknown class name is specified' do
        it 'aborts with error message' do
          args = '--format UnknownFormatter example.rb'
          expect(cli.run(args.split)).to eq(2)
          expect($stderr.string).to include('UnknownFormatter')
        end
      end
    end

    it 'can be used multiple times' do
      cli.run(['--format', 'simple', '--format', 'emacs', 'example.rb'])
      expect($stdout.string).to include(<<~RESULT)
        == #{target_file} ==
        C:  1:  1: [Correctable] Style/FrozenStringLiteralComment: Missing frozen string literal comment.
        C:  1:121: Layout/LineLength: Line is too long. [130/120]
        #{abs(target_file)}:1:1: C: [Correctable] Style/FrozenStringLiteralComment: Missing frozen string literal comment.
        #{abs(target_file)}:1:121: C: Layout/LineLength: Line is too long. [130/120]
      RESULT
    end
  end

  describe '-o/--out option' do
    let(:target_file) { 'example.rb' }

    before { create_file(target_file, '#' * 130) }

    it 'redirects output to the specified file' do
      cli.run(['--out', 'output.txt', target_file])
      expect(File.read('output.txt')).to include('Line is too long.')
    end

    it 'is applied to the previously specified formatter' do
      cli.run(['--format', 'simple', '--format', 'emacs', '--out', 'emacs_output.txt', target_file])

      expect($stdout.string).to eq(<<~RESULT)
        == #{target_file} ==
        C:  1:  1: [Correctable] Style/FrozenStringLiteralComment: Missing frozen string literal comment.
        C:  1:121: Layout/LineLength: Line is too long. [130/120]

        1 file inspected, 2 offenses detected, 1 offense autocorrectable
      RESULT

      expect(File.read('emacs_output.txt'))
        .to eq(<<~RESULT)
          #{abs(target_file)}:1:1: C: [Correctable] Style/FrozenStringLiteralComment: Missing frozen string literal comment.
          #{abs(target_file)}:1:121: C: Layout/LineLength: Line is too long. [130/120]
      RESULT
    end
  end

  describe '--fail-fast option' do
    it 'reports offenses in the offending file and exits with a failing status' do
      create_file('example.rb', <<~RUBY)
        def f
         x
        end
      RUBY

      expect(cli.run(['--fail-fast', '--only', 'Layout/IndentationWidth', 'example.rb'])).to eq(1)
      expect($stdout.string).to include('Layout/IndentationWidth')
      expect($stdout.string).to include('1 file inspected, 1 offense detected')
    end

    it 'stops after the first offending file but still reports it' do
      create_file('a.rb', <<~RUBY)
        def f
         x
        end
      RUBY
      create_file('b.rb', <<~RUBY)
        def g
         y
        end
      RUBY

      expect(cli.run(['--fail-fast', '--only', 'Layout/IndentationWidth', 'a.rb', 'b.rb'])).to eq(1)
      expect($stdout.string).to include('Layout/IndentationWidth')
      expect($stdout.string).to include('1 file inspected, 1 offense detected')
    end
  end

  describe '--fail-level option' do
    let(:target_file) { 'example.rb' }

    before do
      create_file(target_file, <<~RUBY)
        def f
         x
        end
      RUBY
    end

    def expect_offense_detected
      expect($stderr.string).to eq('')
      expect($stdout.string).to include('1 file inspected, 1 offense detected')
      expect($stdout.string).to include('Layout/IndentationWidth')
    end

    it 'fails when option is less than the severity level' do
      expect(cli.run(['--fail-level', 'refactor',
                      '--only', 'Layout/IndentationWidth',
                      target_file])).to eq(1)
      expect(cli.run(['--fail-level', 'autocorrect', target_file])).to eq(1)
      expect_offense_detected
    end

    it 'fails when option is equal to the severity level' do
      expect(cli.run(['--fail-level', 'convention',
                      '--only', 'Layout/IndentationWidth',
                      target_file])).to eq(1)
      expect_offense_detected
    end

    it 'succeeds when option is greater than the severity level' do
      expect(cli.run(['--fail-level', 'warning',
                      '--only', 'Layout/IndentationWidth',
                      target_file])).to eq(0)
      expect_offense_detected
    end

    context 'when the cop has the "info" severity' do
      before do
        create_file(target_file, <<~RUBY)
          some_object.some_method.another_method.yet_another_method
        RUBY

        create_file('.rubocop.yml', <<~YAML)
          Layout/LineLength:
            Max: 10
            Severity: info
        YAML
      end

      it 'succeeds when option is autocorrect and the offense is not autocorrectable' do
        expect(cli.run(['--fail-level', 'autocorrect',
                        '--only', 'Layout/LineLength',
                        target_file])).to eq(0)
        expect($stderr.string).to eq('')
        expect($stdout.string).to include('1 file inspected, 1 offense detected')
        expect($stdout.string).to include('Layout/LineLength')
      end
    end

    context 'with --display-only-fail-level-offenses' do
      it 'outputs offense message when fail-level is less than the severity' do
        expect(cli.run(['--fail-level', 'refactor',
                        '--display-only-fail-level-offenses',
                        '--only', 'Layout/IndentationWidth',
                        target_file])).to eq(1)
        expect(cli.run(['--fail-level', 'autocorrect',
                        '--display-only-fail-level-offenses',
                        target_file])).to eq(1)
        expect_offense_detected
      end

      it 'outputs offense message when fail-level is equal to the severity' do
        expect(cli.run(['--fail-level', 'convention',
                        '--display-only-fail-level-offenses',
                        '--only', 'Layout/IndentationWidth',
                        target_file])).to eq(1)
        expect_offense_detected
      end

      it "doesn't output offense message when less than the fail-level" do
        expect(cli.run(['--fail-level', 'warning',
                        '--display-only-fail-level-offenses',
                        '--only', 'Layout/IndentationWidth',
                        target_file])).to eq 0
        expect($stderr.string).to eq('')
        expect($stdout.string).to include('1 file inspected, no offenses detected')
        expect($stdout.string).not_to include('Layout/IndentationWidth')
      end

      context 'with disabled line' do
        it "doesn't consider a unprinted offense to be a redundant disable" do
          create_file(target_file, <<~RUBY)
            def f
             x # rubocop:disable Layout/IndentationWidth
            end
          RUBY

          expect(cli.run(['--fail-level', 'warning',
                          '--display-only-fail-level-offenses',
                          target_file])).to eq 0
          expect($stderr.string).to eq('')
          expect($stdout.string).to include('1 file inspected, no offenses detected')
          expect($stdout.string).not_to include('Layout/IndentationWidth')
          expect($stdout.string).not_to include('Lint/RedundantCopDisableDirective')
        end

        it "still checks unprinted offense if they're a redundant disable" do
          create_file(target_file, <<~RUBY)
            def f
              x # rubocop:disable Layout/IndentationWidth
            end
          RUBY

          expect(cli.run(['--fail-level', 'warning',
                          '--display-only-fail-level-offenses',
                          target_file])).to eq 1
          expect($stderr.string).to eq('')
          expect($stdout.string).to include('1 file inspected, 1 offense detected')
          expect($stdout.string).to include('RedundantCopDisableDirective')
        end
      end
    end

    context 'with --autocorrect-all' do
      def expect_autocorrected
        expect_offense_detected
        expect($stdout.string.lines.to_a.last)
          .to eq('1 file inspected, 1 offense detected, ' \
                 "1 offense corrected\n")
      end

      it 'fails when option is autocorrect and all offenses are autocorrected' do
        expect(cli.run(['--autocorrect-all', '--format', 'simple',
                        '--fail-level', 'autocorrect',
                        '--only', 'Layout/IndentationWidth',
                        target_file])).to eq(1)
        expect_autocorrected
      end

      it 'fails when option is A and all offenses are autocorrected' do
        expect(cli.run(['--autocorrect-all', '--format', 'simple',
                        '--fail-level', 'A',
                        '--only', 'Layout/IndentationWidth',
                        target_file])).to eq(1)
        expect_autocorrected
      end

      it 'succeeds when option is not given and all offenses are autocorrected' do
        expect(cli.run(['--autocorrect-all', '--format', 'simple',
                        '--only', 'Layout/IndentationWidth',
                        target_file])).to eq(0)
        expect_autocorrected
      end

      it 'succeeds when option is refactor and all offenses are autocorrected' do
        expect(cli.run(['--autocorrect-all', '--format', 'simple',
                        '--fail-level', 'refactor',
                        '--only', 'Layout/IndentationWidth',
                        target_file])).to eq(0)
        expect_autocorrected
      end
    end
  end

  describe 'with --autocorrect-all and disabled offense' do
    let(:target_file) { 'example.rb' }

    before do
      create_file('.rubocop.yml', <<~YAML)
        Style/FrozenStringLiteralComment:
          Enabled: false
      YAML
    end

    it 'succeeds when there is only a disabled offense' do
      create_file(target_file, <<~RUBY)
        def f
         x # rubocop:disable Layout/IndentationWidth
        end
      RUBY

      expect(cli.run(['--autocorrect-all', '--format', 'simple',
                      '--fail-level', 'autocorrect',
                      target_file])).to eq(0)

      expect($stdout.string.lines.to_a.last).to eq("1 file inspected, no offenses detected\n")
    end
  end

  describe 'with --autocorrect' do
    let(:target_file) { 'example.rb' }

    context 'all offenses are corrected' do
      before do
        create_file('.rubocop.yml', <<~YAML)
          Style/FrozenStringLiteralComment:
            Enabled: false
        YAML
      end

      it 'succeeds when there is only a disabled offense' do
        create_file(target_file, <<~RUBY)
          a = "Hello"
        RUBY

        expect(cli.run(['--autocorrect', '--format', 'simple', target_file])).to eq(0)

        expect($stdout.string.lines.to_a.last)
          .to eq("1 file inspected, 2 offenses detected, 2 offenses corrected\n")
      end
    end

    context 'no offense corrected, 1 offense autocorrectable' do
      it 'succeeds when there is only a disabled offense' do
        create_file(target_file, <<~RUBY)
          a = 'Hello'.freeze
          puts a
        RUBY

        expect(cli.run(['--autocorrect', '--format', 'simple', target_file])).to eq(1)

        expect($stdout.string.lines.to_a.last).to eq(
          '1 file inspected, 1 offense detected, 1 more offense ' \
          "can be corrected with `rubocop -A`\n"
        )
      end
    end

    context '1 offense corrected, 1 offense autocorrectable' do
      it 'succeeds when there is only a disabled offense' do
        create_file(target_file, <<~RUBY)
          a = "Hello".freeze
          puts a
        RUBY

        expect(cli.run(['--autocorrect', '--format', 'simple', target_file])).to eq(1)

        expect($stdout.string.lines.to_a.last).to eq(
          '1 file inspected, 2 offenses detected, 1 offense corrected, 1 more offense ' \
          "can be corrected with `rubocop -A`\n"
        )
      end
    end

    context 'when setting `AutoCorrect: disabled` for `Style/StringLiterals`' do
      before do
        create_file('.rubocop.yml', <<~YAML)
          Style/StringLiterals:
            AutoCorrect: disabled
        YAML
      end

      it 'does not suggest `1 more offense can be corrected with `rubocop -A` for `Style/StringLiterals`' do
        create_file(target_file, <<~RUBY)
          # frozen_string_literal: true

          a = "Hello"
        RUBY

        expect(cli.run(['--autocorrect', '--format', 'simple', target_file])).to eq(1)
        expect($stdout.string.lines.to_a.last).to eq(
          "1 file inspected, 2 offenses detected, 1 offense corrected\n"
        )
      end
    end
  end

  describe '--enable-all-cops' do
    before do
      create_file('example.rb', "# frozen_string_literal: true\n\n[1, 2].collect { |x| x }\n")
    end

    it 'enables cops that are disabled by default' do
      expect(cli.run(['--format', 'simple', '--only', 'Style/CollectionMethods',
                      '--enable-all-cops', 'example.rb'])).to eq(1)
      expect($stdout.string).to include('Style/CollectionMethods')
    end

    it 'overrides AllCops/DisabledByDefault from the configuration file' do
      create_file('.rubocop.yml', <<~YAML)
        AllCops:
          DisabledByDefault: true
      YAML

      expect(cli.run(['--format', 'simple', '--only', 'Style/CollectionMethods',
                      '--enable-all-cops', 'example.rb'])).to eq(1)
      expect($stdout.string).to include('Style/CollectionMethods')
    end

    it 'works in combination with --force-default-config' do
      create_file('.rubocop.yml', <<~YAML)
        AllCops:
          DisabledByDefault: true
      YAML

      expect(cli.run(['--format', 'simple', '--only', 'Style/CollectionMethods',
                      '--enable-all-cops', '--force-default-config', 'example.rb'])).to eq(1)
      expect($stdout.string).to include('Style/CollectionMethods')
    end
  end

  describe '--disable-all-cops' do
    before { create_file('example.rb', "x = 'foo'\n") }

    it 'disables cops that are enabled by default' do
      expect(cli.run(['--format', 'simple', '--disable-all-cops', 'example.rb'])).to eq(0)
      expect($stdout.string).to include('no offenses detected')
    end

    it 'still reports `Lint/Syntax` errors' do
      create_file('example.rb', '1 /// 2')

      expect(cli.run(['--format', 'simple', '--disable-all-cops', 'example.rb'])).to eq(1)
      expect($stdout.string).to include('Lint/Syntax')
    end

    it 'overrides AllCops/EnabledByDefault from the configuration file' do
      create_file('.rubocop.yml', <<~YAML)
        AllCops:
          EnabledByDefault: true
      YAML

      expect(cli.run(['--format', 'simple', '--disable-all-cops', 'example.rb'])).to eq(0)
      expect($stdout.string).to include('no offenses detected')
    end
  end

  describe '--enable-all-cops with --disable-all-cops' do
    before { create_file('example.rb', 'x = 1') }

    it 'reports an error' do
      expect(cli.run(['--enable-all-cops', '--disable-all-cops', 'example.rb'])).to eq(2)
      expect($stderr.string).to include(
        '--enable-all-cops cannot be used together with --disable-all-cops.'
      )
    end
  end

  describe '--force-exclusion' do
    context 'when explicitly excluded' do
      let(:target_file) { 'example.rb' }

      before do
        create_file(target_file, '#' * 130)

        create_file('.rubocop.yml', <<~YAML)
          AllCops:
            Exclude:
              - #{target_file}
        YAML
      end

      it 'excludes files specified in the configuration Exclude ' \
         'even if they are explicitly passed as arguments' do
        expect(cli.run(['--force-exclusion', target_file])).to eq(0)
      end
    end

    context 'with already excluded by default' do
      let(:target_file) { 'TODO.md' }

      before { create_file(target_file, '- one') }

      it 'excludes files excluded by default even if they are explicitly passed as arguments' do
        expect(cli.run(['--force-exclusion', target_file])).to eq(0)
      end
    end
  end

  describe '--only-recognized-file-types' do
    let(:target_file) { 'example.something' }
    let(:exit_code) { cli.run(['--only-recognized-file-types', target_file]) }

    before { create_file(target_file, '#' * 130) }

    context 'when explicitly included' do
      before do
        create_file('.rubocop.yml', <<~YAML)
          AllCops:
            Include:
              - #{target_file}
        YAML
      end

      it 'includes the file given on the command line' do
        expect(exit_code).to eq(1)
      end
    end

    context 'when not explicitly included' do
      it 'does not include the file given on the command line' do
        expect(exit_code).to eq(0)
      end

      context 'but option is not given' do
        it 'includes the file given on the command line' do
          expect(cli.run([target_file])).to eq(1)
        end
      end
    end
  end

  describe '--stdin' do
    it 'causes source code to be read from stdin' do
      $stdin = StringIO.new('p $/')
      argv   = ['--only=Style/SpecialGlobalVars', '--format=simple', '--stdin', 'fake.rb']
      expect(cli.run(argv)).to eq(1)
      expect($stdout.string).to eq(<<~RESULT)
        == fake.rb ==
        C:  1:  3: [Correctable] Style/SpecialGlobalVars: Prefer $INPUT_RECORD_SEPARATOR or $RS from the stdlib 'English' module (don't forget to require it) over $/.

        1 file inspected, 1 offense detected, 1 offense autocorrectable
      RESULT
    ensure
      $stdin = STDIN
    end

    it 'requires a file path' do
      $stdin = StringIO.new('p $/')
      argv   = ['--only=Style/SpecialGlobalVars', '--format=simple', '--stdin']
      expect(cli.run(argv)).to eq(2)
      expect($stderr.string).to include('missing argument: --stdin')
    ensure
      $stdin = STDIN
    end

    it 'does not accept more than one file path' do
      $stdin = StringIO.new('p $/')
      argv   = ['--only=Style/SpecialGlobalVars',
                '--format=simple',
                '--stdin',
                'fake1.rb',
                'fake2.rb']
      expect(cli.run(argv)).to eq(2)
      expect($stderr.string).to include('-s/--stdin requires exactly one path')
    ensure
      $stdin = STDIN
    end

    it 'prints corrected code to stdout if --autocorrect-all is used' do
      $stdin = StringIO.new('p $/')
      argv   = ['--autocorrect-all',
                '--only=Style/SpecialGlobalVars',
                '--format=simple',
                '--stdin',
                'fake.rb']
      expect(cli.run(argv)).to eq(0)
      expect($stdout.string).to eq(<<~RESULT.chomp)
        == fake.rb ==
        C:  1:  3: [Corrected] Style/SpecialGlobalVars: Prefer $INPUT_RECORD_SEPARATOR or $RS from the stdlib 'English' module (don't forget to require it) over $/.

        1 file inspected, 1 offense detected, 1 offense corrected
        ====================
        require 'English'
        p $INPUT_RECORD_SEPARATOR
      RESULT
    ensure
      $stdin = STDIN
    end

    it 'prints offense reports to stderr and corrected code to stdout if --autocorrect-all and --stderr are used' do
      $stdin = StringIO.new('p $/')
      argv   = ['--autocorrect-all',
                '--only=Style/SpecialGlobalVars',
                '--format=simple',
                '--stderr',
                '--stdin',
                'fake.rb']
      expect(cli.run(argv)).to eq(0)
      expect($stderr.string).to eq(<<~RESULT)
        == fake.rb ==
        C:  1:  3: [Corrected] Style/SpecialGlobalVars: Prefer $INPUT_RECORD_SEPARATOR or $RS from the stdlib 'English' module (don't forget to require it) over $/.

        1 file inspected, 1 offense detected, 1 offense corrected
        ====================
      RESULT
      expect($stdout.string).to eq(<<~RESULT.chomp)
        require 'English'
        p $INPUT_RECORD_SEPARATOR
      RESULT
    ensure
      $stdin = STDIN
    end

    it 'can parse JSON result when specifying `--format=json` and `--stdin` options' do
      $stdin = StringIO.new('p $/')
      argv   = ['--autocorrect-all',
                '--only=Style/SpecialGlobalVars',
                '--format=json',
                '--stdin',
                'fake.rb']
      expect(cli.run(argv)).to eq(0)
      expect { JSON.parse($stdout.string) }.not_to raise_error(JSON::ParserError)
    ensure
      $stdin = STDIN
    end

    it 'can parse JSON result when specifying `--format=j` and `--stdin` options' do
      $stdin = StringIO.new('p $/')
      argv   = ['--autocorrect-all',
                '--only=Style/SpecialGlobalVars',
                '--format=j',
                '--stdin',
                'fake.rb']
      expect(cli.run(argv)).to eq(0)
      expect { JSON.parse($stdout.string) }.not_to raise_error(JSON::ParserError)
    ensure
      $stdin = STDIN
    end

    it 'can parse SARIF result when specifying `--format=sarif` and `--stdin` options' do
      $stdin = StringIO.new('p $/')
      argv   = ['--autocorrect-all',
                '--only=Style/SpecialGlobalVars',
                '--format=sarif',
                '--stdin',
                'fake.rb']
      expect(cli.run(argv)).to eq(0)
      expect { JSON.parse($stdout.string) }.not_to raise_error(JSON::ParserError)
    ensure
      $stdin = STDIN
    end

    it 'detects CR at end of line' do
      create_file('example.rb', "puts 'hello world'\r")
      # Make Style/EndOfLine give same output regardless of platform.
      create_file('.rubocop.yml', <<~YAML)
        Layout/EndOfLine:
          EnforcedStyle: lf
      YAML
      File.open('example.rb') do |file|
        # We must use a File object to simulate the behavior of
        # STDIN, which is an IO object. StringIO won't do in this
        # case, as its read() method doesn't handle line endings the
        # same way IO#read() does.
        $stdin = file
        argv = ['--only=Layout/EndOfLine', '--format=simple', '--stdin', 'fake.rb']
        expect(cli.run(argv)).to eq(1)
        expect($stdout.string)
          .to eq(<<~RESULT)
            == fake.rb ==
            C:  1:  1: Layout/EndOfLine: Carriage return character detected.

            1 file inspected, 1 offense detected
          RESULT
      end
    ensure
      $stdin = STDIN
    end
  end

  describe '--editor-mode' do
    let(:target_file) { 'example.rb' }

    before do
      create_file(target_file, <<~RUBY)
        def empty_method
        end
      RUBY

      create_file('.rubocop.yml', <<~YAML)
        AllCops:
          SuggestExtensions: false

        Layout/EmptyLineAfterMagicComment:
          AutoCorrect: contextual
      YAML
    end

    after { RuboCop::LSP.disable }

    context 'when using `--editor-mode`' do
      it 'registers an offense, but does not correct for `Layout/EmptyLineAfterMagicComment` with `AutoCorrect: contextual`' do
        status_code = cli.run(['--editor-mode', '-a', '--only', 'Style/EmptyMethod', target_file])

        expect(status_code).to eq(1)
        expect($stderr.string).to eq('')
        expect(File.read('example.rb')).to eq(<<~RUBY)
          def empty_method
          end
        RUBY
        expect($stdout.string).to eq(<<~RESULT)
          Inspecting 1 file
          C

          Offenses:

          example.rb:1:1: C: Style/EmptyMethod: Put empty method definitions on a single line.
          def empty_method ...
          ^^^^^^^^^^^^^^^^

          1 file inspected, 1 offense detected
        RESULT
      end
    end

    context 'when not using `--editor-mode`' do
      it 'registers an offense and corrects for `Layout/EmptyLineAfterMagicComment` with `AutoCorrect: contextual`' do
        status_code = cli.run(['-a', '--only', 'Style/EmptyMethod', target_file])

        expect(status_code).to eq(0)
        expect($stderr.string).to eq('')
        expect(File.read('example.rb')).to eq(<<~RUBY)
          def empty_method; end
        RUBY
        expect($stdout.string).to eq(<<~RESULT)
          Inspecting 1 file
          C

          Offenses:

          example.rb:1:1: C: [Corrected] Style/EmptyMethod: Put empty method definitions on a single line.
          def empty_method ...
          ^^^^^^^^^^^^^^^^

          1 file inspected, 1 offense detected, 1 offense corrected
        RESULT
      end
    end
  end

  describe '--mcp' do
    let(:initialize_request) do
      {
        jsonrpc: '2.0',
        id: '1',
        method: 'initialize',
        params: {
          protocolVersion: '2025-06-18',
          capabilities: {},
          clientInfo: { name: 'test_client', version: '1.0.0' }
        }
      }.to_json
    end

    it 'starts MCP server and responds to initialize request' do
      # Using `cli.run` would not detect missing requires because spec_helper.rb
      # has already loaded the gems in the same process.
      stdout, stderr, status = Open3.capture3(
        'ruby', '-I', '.', rubocop, '--mcp', stdin_data: initialize_request
      )

      expect(status.exitstatus).to eq(0), "MCP server failed to start: #{stderr}"
      response = JSON.parse(stdout.lines.first, symbolize_names: true)
      expect(response).to include(jsonrpc: '2.0', id: '1')
      expect(response[:result]).to include(:protocolVersion, :capabilities, :serverInfo)
    end
  end

  describe '--require', :restore_registry do
    context 'when adding an extension' do
      before do
        create_file('.rubocop.yml', <<~YAML)
          Rails/NotNullColumn:
            Enabled: false
        YAML

        create_file('rubocop-rails.rb', <<~RUBY)
          module RuboCop
            module Cop
              module Rails
                class NotNullColumn < Base
                end
              end
            end
          end
        RUBY

        # Add the temporary dir to the load path so that the fake extension
        # can be found.
        $LOAD_PATH.unshift(File.dirname('rubocop-rails.rb'))

        RuboCop::ConfigLoader.clear_options
      end

      it 'does not show an obsoletion error' do
        opts = ['--format', 'simple', '--require', 'rubocop-rails', '--only', 'Rails']

        expect(cli.run(opts)).to eq(0)
        expect(RuboCop::ConfigLoader.loaded_features).to contain_exactly('rubocop-rails')
        expect($stdout.string.strip).to eq('1 file inspected, no offenses detected')
        expect($stderr.string).to eq('')
      end
    end
  end

  describe 'option is invalid' do
    it 'suggests to use the --help flag' do
      invalid_option = '--invalid-option'

      expect(cli.run([invalid_option])).to eq(2)
      expect($stderr.string).to eq(<<~RESULT)
        invalid option: #{invalid_option}
        For usage information, use --help
      RESULT
    end
  end

  describe 'option is ambiguous' do
    it 'suggests to use the --help flag' do
      ambiguous_option = '--no'

      expect(cli.run([ambiguous_option])).to eq(2)
      expect($stderr.string).to eq(<<~RESULT)
        ambiguous option: #{ambiguous_option}
        For usage information, use --help
      RESULT
    end
  end

  describe 'argument is needless' do
    it 'suggests to use the --help flag' do
      option = '--help=yes'

      expect(cli.run([option])).to eq(2)
      expect($stderr.string).to eq(<<~RESULT)
        needless argument: #{option}
        For usage information, use --help
      RESULT
    end
  end

  describe 'argument is missing' do
    it 'suggests to use the --help flag' do
      option = '--exclude-limit'

      expect(cli.run([option])).to eq(2)
      expect($stderr.string).to eq(<<~RESULT)
        missing argument: #{option}
        For usage information, use --help
      RESULT
    end
  end

  describe 'argument is invalid' do
    it 'suggests to use the --help flag' do
      option = '--fail-level=Z'

      expect(cli.run([option])).to eq(2)
      expect($stderr.string).to eq(<<~RESULT)
        invalid argument: #{option}
        For usage information, use --help
      RESULT
    end
  end
end
