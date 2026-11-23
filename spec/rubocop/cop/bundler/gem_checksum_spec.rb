# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Bundler::GemChecksum, :config, :isolated_environment do
  include FileHelper

  let(:bundler_checksum_style) { nil }
  let(:cop_config) do
    config = {}
    config['EnforcedBundlerChecksumStyle'] = bundler_checksum_style if bundler_checksum_style
    config
  end
  let(:gemfile) { File.expand_path('Gemfile') }
  let(:gemfile_source) { "source 'https://rubygems.org'\n" }
  let(:lockfile_name) { 'Gemfile.lock' }
  let(:create_lockfile?) { true }
  let!(:offenses) do
    create_file(lockfile_name, lockfile_source) if create_lockfile?
    inspect_source(gemfile_source, gemfile)
  end

  context 'when every gem has checksum' do
    context 'with single remote source' do
      let(:lockfile_source) do
        <<~LOCKFILE
          GEM
            specs:
              rake (13.0.1)
              rspec (3.9.0)
              dep (1.0.0)
                dep2 (~> 1.0)
              dep2 (1.0.0)
                dep3 (~> 1.0)
              dep3 (1.0.0)

          PLATFORMS
            ruby

          DEPENDENCIES
            dep (~> 1.0.0)
            rake (~> 13.0)
            rspec (~> 3.7)

          CHECKSUMS
            dep (1.0.0) sha256=9650a793f6859a43b6641671278f79cfead60ac714148aabe4e3f0060480089a
            dep2 (1.0.0) sha256=a9278230016edc5317c053f8e84c1e1dea6827dec028e5481e2294a4e11e7333
            dep3 (1.0.0) sha256=1c6ba63092cda343eb53fc657110c71c754c56484aad42578495227d717a8249
            rake (13.0.1) sha256=292a08eb3064e972e3e07e4c297d54a93433439ff429e58a403ae05584fad870
            rspec (3.9.0) sha256=90a037a7cc02365d7c112201881839aafbc875a88094423bc8cba778c98bfac3

          RUBY VERSION
            ruby 3.4.10p104

          BUNDLED WITH
            4.0.20
        LOCKFILE
      end

      it 'does not register an offense' do
        expect(offenses).to be_empty
      end
    end

    context 'with multiple remote sources' do
      let(:lockfile_source) do
        <<~LOCKFILE
          GEM
            remote: https://gem.coop/
            specs:
              rack (3.2.9)

          GEM
            remote: https://rubygems.org/
            specs:
              rake (13.4.2)

          PLATFORMS
            arm64-darwin-24
            ruby

          DEPENDENCIES
            rack!
            rake

          CHECKSUMS
            rack (3.2.9) sha256=8235c1d08f0c461bedcff4413bbeba888173e5b09e1332ae951c98f0ee460dcc
            rake (13.4.2) sha256=cb825b2bd5f1f8e91ca37bddb4b9aaf345551b4731da62949be002fa89283701

          BUNDLED WITH
            4.0.20
        LOCKFILE
      end

      it 'does not register an offense' do
        expect(offenses).to be_empty
      end
    end
  end

  context 'when using legitimately checksum-less gems' do
    context 'for local path gem' do
      let(:lockfile_source) do
        <<~LOCKFILE
          PATH
            remote: my-gem
            specs:
              my-gem (0.1.0)

          GEM
            remote: https://rubygems.org/
            specs:
              rake (13.4.2)

          PLATFORMS
            arm64-darwin-24
            ruby

          DEPENDENCIES
            my-gem!
            rake

          CHECKSUMS
            my-gem (0.1.0)
            rake (13.4.2) sha256=cb825b2bd5f1f8e91ca37bddb4b9aaf345551b4731da62949be002fa89283701

          BUNDLED WITH
            4.0.20
        LOCKFILE
      end

      it 'does not register an offense' do
        expect(offenses).to be_empty
      end
    end

    context 'for git gem' do
      let(:lockfile_source) do
        <<~LOCKFILE
          GIT
            remote: ./repos/another-gem
            revision: 4712d47ad106fbeca52609fb33692c77e4c0c87b
            specs:
              another-gem (0.2.0)

          GEM
            remote: https://rubygems.org/
            specs:
              rake (13.4.2)

          PLATFORMS
            arm64-darwin-24
            ruby

          DEPENDENCIES
            another-gem!
            rake

          CHECKSUMS
            another-gem (0.2.0)
            rake (13.4.2) sha256=cb825b2bd5f1f8e91ca37bddb4b9aaf345551b4731da62949be002fa89283701

          BUNDLED WITH
            4.0.20
        LOCKFILE
      end

      it 'does not register an offense' do
        expect(offenses).to be_empty
      end
    end

    context 'has only checksum-less gems' do
      let(:lockfile_source) do
        <<~LOCKFILE
          GIT
            remote: ./repos/another-gem
            revision: 4712d47ad106fbeca52609fb33692c77e4c0c87b
            specs:
              another-gem (0.2.0)

          PATH
            remote: my-gem
            specs:
              my-gem (0.1.0)

          GEM
            remote: https://rubygems.org/
            specs:

          PLATFORMS
            arm64-darwin-24
            ruby

          DEPENDENCIES
            another-gem!
            my-gem!

          CHECKSUMS
            another-gem (0.2.0)
            my-gem (0.1.0)

          BUNDLED WITH
            4.0.20
        LOCKFILE
      end

      it 'does not register an offense' do
        expect(offenses).to be_empty
      end
    end
  end

  context 'when there is no corresponding lockfile' do
    let(:create_lockfile?) { false }

    it 'does not register an offense' do
      expect(offenses).to be_empty
    end
  end

  context 'when missing CHECKSUMS section' do
    let(:lockfile_source) do
      <<~LOCKFILE
        GEM
          specs:
            rake (13.0.1)

        PLATFORMS
          ruby

        DEPENDENCIES
          rake (~> 13.0)

        RUBY VERSION
          ruby 3.4.10p104

        BUNDLED WITH
          4.0.20
      LOCKFILE
    end

    it 'registers an offense' do
      expect(offenses.size).to eq(1)
      expect(offenses.first.message)
        .to eq 'Corresponding lockfile has no checksums section, run `bundle lock --add-checksums`.'
    end

    context 'when there are no dependencies' do
      let(:lockfile_source) do
        <<~LOCKFILE
          GEM
            remote: https://rubygems.org/
            specs:

          PLATFORMS
            arm64-darwin-24
            ruby

          DEPENDENCIES

          BUNDLED WITH
            4.0.20
        LOCKFILE
      end

      it 'registers an offense' do
        expect(offenses.size).to eq(1)
        expect(offenses.first.message).to eq(
          'Corresponding lockfile has no checksums section, run `bundle lock --add-checksums`.'
        )
      end
    end

    context 'when the lockfile is empty' do
      let(:lockfile_source) { '' }

      it 'registers an offense' do
        expect(offenses.size).to eq(1)
        expect(offenses.first.message).to eq(
          'Corresponding lockfile has no checksums section, run `bundle lock --add-checksums`.'
        )
      end
    end
  end

  context 'when some gems are missing checksum' do
    let(:lockfile_source) do
      <<~LOCKFILE
        GEM
          specs:
            rake (13.0.1)
            rspec (3.9.0)
            dep (1.0.0)
              dep2 (~> 1.0)
            dep2 (1.0.0)
              dep3 (~> 1.0)
            dep3 (1.0.0)

        PLATFORMS
          ruby

        DEPENDENCIES
          dep (~> 1.0.0)
          rake (~> 13.0)
          rspec (~> 3.7)

        CHECKSUMS
          dep (1.0.0) sha256=9650a793f6859a43b6641671278f79cfead60ac714148aabe4e3f0060480089a
          dep2 (1.0.0) sha256=a9278230016edc5317c053f8e84c1e1dea6827dec028e5481e2294a4e11e7333
          rake (13.0.1) sha256=292a08eb3064e972e3e07e4c297d54a93433439ff429e58a403ae05584fad870

        RUBY VERSION
          ruby 3.4.10p104

        BUNDLED WITH
          4.0.20
      LOCKFILE
    end

    it 'registers an offense' do
      expect(offenses.size).to eq(1)
      expect(offenses.first.message).to eq(
        'Corresponding lockfile missing checksum for 2 gems: `dep3 (1.0.0)`, `rspec (3.9.0)`.'
      )
    end
  end

  context 'when a gem that is not a dependency has a checksum' do
    let(:lockfile_source) do
      <<~LOCKFILE
        GEM
          specs:
            rake (13.0.1)
            dep (1.0.0)
              dep2 (~> 1.0)
            dep2 (1.0.0)
              dep3 (~> 1.0)
            dep3 (1.0.0)

        PLATFORMS
          ruby

        DEPENDENCIES
          dep (~> 1.0.0)
          rake (~> 13.0)

        CHECKSUMS
          dep (1.0.0) sha256=9650a793f6859a43b6641671278f79cfead60ac714148aabe4e3f0060480089a
          dep2 (1.0.0) sha256=a9278230016edc5317c053f8e84c1e1dea6827dec028e5481e2294a4e11e7333
          dep3 (1.0.0) sha256=1c6ba63092cda343eb53fc657110c71c754c56484aad42578495227d717a8249
          rake (13.0.1) sha256=292a08eb3064e972e3e07e4c297d54a93433439ff429e58a403ae05584fad870
          rspec (3.9.0) sha256=90a037a7cc02365d7c112201881839aafbc875a88094423bc8cba778c98bfac3

        RUBY VERSION
          ruby 3.4.10p104

        BUNDLED WITH
          4.0.20
      LOCKFILE
    end

    it 'registers an offense' do
      expect(offenses.size).to eq(1)
      expect(offenses.first.message).to eq(
        'Corresponding lockfile has 1 unused gem checksum for: `rspec (3.9.0)`.'
      )
    end
  end

  context 'when bundler checksum is required' do
    let(:bundler_checksum_style) { 'required' }

    context 'bundler checksum is missing' do
      let(:lockfile_source) do
        <<~LOCKFILE
          GEM
            specs:
              rake (13.0.1)
              rspec (3.9.0)
              dep (1.0.0)
                dep2 (~> 1.0)
              dep2 (1.0.0)
                dep3 (~> 1.0)
              dep3 (1.0.0)

          PLATFORMS
            ruby

          DEPENDENCIES
            dep (~> 1.0.0)
            rake (~> 13.0)
            rspec (~> 3.7)

          CHECKSUMS
            dep (1.0.0) sha256=9650a793f6859a43b6641671278f79cfead60ac714148aabe4e3f0060480089a
            dep2 (1.0.0) sha256=a9278230016edc5317c053f8e84c1e1dea6827dec028e5481e2294a4e11e7333
            dep3 (1.0.0) sha256=1c6ba63092cda343eb53fc657110c71c754c56484aad42578495227d717a8249
            rake (13.0.1) sha256=292a08eb3064e972e3e07e4c297d54a93433439ff429e58a403ae05584fad870
            rspec (3.9.0) sha256=90a037a7cc02365d7c112201881839aafbc875a88094423bc8cba778c98bfac3

          RUBY VERSION
            ruby 3.4.10p104

          BUNDLED WITH
            4.0.20
        LOCKFILE
      end

      it 'registers an offense' do
        expect(offenses.size).to eq(1)
        expect(offenses.first.message)
          .to eq 'Corresponding lockfile missing checksum for 1 gem: `bundler`.'
      end
    end

    context 'bundler checksum is present' do
      let(:lockfile_source) do
        <<~LOCKFILE
          GEM
            specs:
              rake (13.0.1)
              rspec (3.9.0)
              dep (1.0.0)
                dep2 (~> 1.0)
              dep2 (1.0.0)
                dep3 (~> 1.0)
              dep3 (1.0.0)

          PLATFORMS
            ruby

          DEPENDENCIES
            dep (~> 1.0.0)
            rake (~> 13.0)
            rspec (~> 3.7)

          CHECKSUMS
            bundler (4.0.20) sha256=7978a8ac648767f5e635bc522445b79e80a52b907a39a36c2d8085ed6bc762ae
            dep (1.0.0) sha256=9650a793f6859a43b6641671278f79cfead60ac714148aabe4e3f0060480089a
            dep2 (1.0.0) sha256=a9278230016edc5317c053f8e84c1e1dea6827dec028e5481e2294a4e11e7333
            dep3 (1.0.0) sha256=1c6ba63092cda343eb53fc657110c71c754c56484aad42578495227d717a8249
            rake (13.0.1) sha256=292a08eb3064e972e3e07e4c297d54a93433439ff429e58a403ae05584fad870
            rspec (3.9.0) sha256=90a037a7cc02365d7c112201881839aafbc875a88094423bc8cba778c98bfac3

          RUBY VERSION
            ruby 3.4.10p104

          BUNDLED WITH
            4.0.20
        LOCKFILE
      end

      context 'when bundler checksum is optional' do
        let(:bundler_checksum_style) { 'optional' }

        it 'does not register an offense' do
          expect(offenses).to be_empty
        end
      end

      context 'when bundler checksum is required' do
        let(:bundler_checksum_style) { 'required' }

        it 'does not register an offense' do
          expect(offenses).to be_empty
        end
      end

      context 'when bundler checksum is disallowed' do
        let(:bundler_checksum_style) { 'disallowed' }

        it 'registers an offense' do
          expect(offenses.size).to eq(1)
          expect(offenses.first.message)
            .to eq 'Corresponding lockfile should not contain checksum for `bundler` gem.'
        end
      end
    end
  end

  context 'Gemfile.lock generated by bundle init with no dependencies' do
    context 'without bundler checksum' do
      let(:lockfile_source) do
        # This scenario happens when bundler shipped with ruby is used
        <<~LOCKFILE
          GEM
            remote: https://rubygems.org/
            specs:

          PLATFORMS
            arm64-darwin-24
            ruby

          DEPENDENCIES

          CHECKSUMS

          BUNDLED WITH
            4.0.20
        LOCKFILE
      end

      context 'when bundler checksum is optional' do
        let(:bundler_checksum_style) { 'optional' }

        it 'registers no offenses' do
          expect(offenses).to be_empty
        end
      end

      context 'when bundler checksum is required' do
        let(:bundler_checksum_style) { 'required' }

        it 'registers an offense' do
          expect(offenses.size).to eq(1)
          expect(offenses.first.message)
            .to eq 'Corresponding lockfile missing checksum for 1 gem: `bundler`.'
        end
      end

      context 'when bundler checksum is disallowed' do
        let(:bundler_checksum_style) { 'disallowed' }

        it 'registers no offenses' do
          expect(offenses).to be_empty
        end
      end
    end

    context 'with bundler checksum' do
      let(:lockfile_source) do
        # This scenario happens with bundler installed as a gem, and the bundler included with ruby
        # is not used.
        <<~LOCKFILE
          GEM
            remote: https://rubygems.org/
            specs:

          PLATFORMS
            arm64-darwin-24
            ruby

          DEPENDENCIES

          CHECKSUMS
            bundler (4.0.22) sha256=d8d5ec84c8555e0af71db63ed7aee4d1a8fb839ec46d84212d61979242a5d75a

          BUNDLED WITH
            4.0.22
        LOCKFILE
      end

      context 'when bundler checksum is optional' do
        let(:bundler_checksum_style) { 'optional' }

        it 'registers no offenses' do
          expect(offenses).to be_empty
        end
      end

      context 'when bundler checksum is required' do
        let(:bundler_checksum_style) { 'required' }

        it 'registers no offenses' do
          expect(offenses).to be_empty
        end
      end

      context 'when bundler checksum is disallowed' do
        let(:bundler_checksum_style) { 'disallowed' }

        it 'registers an offense' do
          expect(offenses.size).to eq(1)
          expect(offenses.first.message)
            .to eq 'Corresponding lockfile should not contain checksum for `bundler` gem.'
        end
      end
    end
  end

  context 'when gems have platform checksums' do
    context 'when no checksums are missing' do
      let(:lockfile_source) do
        <<~LOCKFILE
          GEM
            remote: https://rubygems.org/
            specs:
              ffi (1.17.4-aarch64-linux-gnu)
              ffi (1.17.4-aarch64-linux-musl)
              ffi (1.17.4-arm-linux-gnu)
              ffi (1.17.4-arm-linux-musl)
              ffi (1.17.4-arm64-darwin)
              ffi (1.17.4-x86_64-darwin)
              ffi (1.17.4-x86_64-linux-gnu)
              ffi (1.17.4-x86_64-linux-musl)
              nokogiri (1.19.4-aarch64-linux-gnu)
                racc (~> 1.4)
              nokogiri (1.19.4-aarch64-linux-musl)
                racc (~> 1.4)
              nokogiri (1.19.4-arm-linux-gnu)
                racc (~> 1.4)
              nokogiri (1.19.4-arm-linux-musl)
                racc (~> 1.4)
              nokogiri (1.19.4-arm64-darwin)
                racc (~> 1.4)
              nokogiri (1.19.4-x86_64-darwin)
                racc (~> 1.4)
              nokogiri (1.19.4-x86_64-linux-gnu)
                racc (~> 1.4)
              nokogiri (1.19.4-x86_64-linux-musl)
                racc (~> 1.4)
              racc (1.8.1)

          PLATFORMS
            aarch64-linux
            aarch64-linux-gnu
            aarch64-linux-musl
            arm-linux-gnu
            arm-linux-musl
            arm64-darwin
            java
            ruby
            x64-mingw-ucrt
            x86_64-darwin
            x86_64-linux
            x86_64-linux-gnu
            x86_64-linux-musl

          DEPENDENCIES
            ffi
            nokogiri

          CHECKSUMS
            ffi (1.17.4-aarch64-linux-gnu) sha256=b208f06f91ffd8f5e1193da3cae3d2ccfc27fc36fba577baf698d26d91c080df
            ffi (1.17.4-aarch64-linux-musl) sha256=9286b7a615f2676245283aef0a0a3b475ae3aae2bb5448baace630bb77b91f39
            ffi (1.17.4-arm-linux-gnu) sha256=d6dbddf7cb77bf955411af5f187a65b8cd378cb003c15c05697f5feee1cb1564
            ffi (1.17.4-arm-linux-musl) sha256=9d4838ded0465bef6e2426935f6bcc93134b6616785a84ffd2a3d82bc3cf6f95
            ffi (1.17.4-arm64-darwin) sha256=19071aaf1419251b0a46852abf960e77330a3b334d13a4ab51d58b31a937001b
            ffi (1.17.4-x86_64-darwin) sha256=aa70390523cf3235096cf64962b709b4cfbd5c082a2cb2ae714eb0fe2ccda496
            ffi (1.17.4-x86_64-linux-gnu) sha256=9d3db14c2eae074b382fa9c083fe95aec6e0a1451da249eab096c34002bc752d
            ffi (1.17.4-x86_64-linux-musl) sha256=3fdf9888483de005f8ef8d1cf2d3b20d86626af206cbf780f6a6a12439a9c49e
            nokogiri (1.19.4-aarch64-linux-gnu) sha256=1269fb644a6de405057a53dd5c762b1209b43ca7424f839454d3dbc677c31a8f
            nokogiri (1.19.4-aarch64-linux-musl) sha256=35c65b9ce72b3bb03207bdbe7067915019dc18c1b9b59139684bd6690fdd01af
            nokogiri (1.19.4-arm-linux-gnu) sha256=a301313e38bb065d68239e79734bcd6f56fb6efaacebde29e9abf2a4735340ca
            nokogiri (1.19.4-arm-linux-musl) sha256=588923c101bcfa78869734d247d25b598674323e7f22474fc468f6e5647311eb
            nokogiri (1.19.4-arm64-darwin) sha256=a46db9853286e6597b36ebc6953817d15acf3a299583eb3f89fdc6f91dd63527
            nokogiri (1.19.4-x86_64-darwin) sha256=7fd17057d3e1f00e9954a74b3cd76595d3d4a5ef233b7ed9599047c204f70551
            nokogiri (1.19.4-x86_64-linux-gnu) sha256=379fae440b28915e3f19d752ce2dcf8465ed2b2fbefd2a7ca0dd497bc981a06a
            nokogiri (1.19.4-x86_64-linux-musl) sha256=17dfb7c1fa194ae02fbf7c51a7afc8d278045ab3fdacfd86f91d02d7b274470b
            racc (1.8.1) sha256=4a7f6929691dbec8b5209a0b373bc2614882b55fc5d2e447a21aaa691303d62f

          BUNDLED WITH
            4.0.20
        LOCKFILE
      end

      it 'does not register an offense' do
        expect(offenses).to be_empty
      end
    end

    context 'when a subset of platform checksums are missing' do
      let(:lockfile_source) do
        <<~LOCKFILE
          GEM
            remote: https://rubygems.org/
            specs:
              ffi (1.17.4-aarch64-linux-gnu)
              ffi (1.17.4-aarch64-linux-musl)
              ffi (1.17.4-arm-linux-gnu)
              ffi (1.17.4-arm-linux-musl)
              ffi (1.17.4-arm64-darwin)
              ffi (1.17.4-x86_64-darwin)
              ffi (1.17.4-x86_64-linux-gnu)
              ffi (1.17.4-x86_64-linux-musl)
              nokogiri (1.19.4-aarch64-linux-gnu)
                racc (~> 1.4)
              nokogiri (1.19.4-aarch64-linux-musl)
                racc (~> 1.4)
              nokogiri (1.19.4-arm-linux-gnu)
                racc (~> 1.4)
              nokogiri (1.19.4-arm-linux-musl)
                racc (~> 1.4)
              nokogiri (1.19.4-arm64-darwin)
                racc (~> 1.4)
              nokogiri (1.19.4-x86_64-darwin)
                racc (~> 1.4)
              nokogiri (1.19.4-x86_64-linux-gnu)
                racc (~> 1.4)
              nokogiri (1.19.4-x86_64-linux-musl)
                racc (~> 1.4)
              racc (1.8.1)

          PLATFORMS
            aarch64-linux
            aarch64-linux-gnu
            aarch64-linux-musl
            arm-linux-gnu
            arm-linux-musl
            arm64-darwin
            java
            ruby
            x64-mingw-ucrt
            x86_64-darwin
            x86_64-linux
            x86_64-linux-gnu
            x86_64-linux-musl

          DEPENDENCIES
            ffi
            nokogiri

          CHECKSUMS
            ffi (1.17.4-aarch64-linux-musl) sha256=9286b7a615f2676245283aef0a0a3b475ae3aae2bb5448baace630bb77b91f39
            ffi (1.17.4-arm-linux-gnu) sha256=d6dbddf7cb77bf955411af5f187a65b8cd378cb003c15c05697f5feee1cb1564
            ffi (1.17.4-arm-linux-musl) sha256=9d4838ded0465bef6e2426935f6bcc93134b6616785a84ffd2a3d82bc3cf6f95
            ffi (1.17.4-arm64-darwin) sha256=19071aaf1419251b0a46852abf960e77330a3b334d13a4ab51d58b31a937001b
            ffi (1.17.4-x86_64-linux-gnu) sha256=9d3db14c2eae074b382fa9c083fe95aec6e0a1451da249eab096c34002bc752d
            ffi (1.17.4-x86_64-linux-musl) sha256=3fdf9888483de005f8ef8d1cf2d3b20d86626af206cbf780f6a6a12439a9c49e
            nokogiri (1.19.4-aarch64-linux-gnu) sha256=1269fb644a6de405057a53dd5c762b1209b43ca7424f839454d3dbc677c31a8f
            nokogiri (1.19.4-arm-linux-gnu) sha256=a301313e38bb065d68239e79734bcd6f56fb6efaacebde29e9abf2a4735340ca
            nokogiri (1.19.4-arm-linux-musl) sha256=588923c101bcfa78869734d247d25b598674323e7f22474fc468f6e5647311eb
            nokogiri (1.19.4-arm64-darwin) sha256=a46db9853286e6597b36ebc6953817d15acf3a299583eb3f89fdc6f91dd63527
            nokogiri (1.19.4-x86_64-darwin) sha256=7fd17057d3e1f00e9954a74b3cd76595d3d4a5ef233b7ed9599047c204f70551
            nokogiri (1.19.4-x86_64-linux-gnu) sha256=379fae440b28915e3f19d752ce2dcf8465ed2b2fbefd2a7ca0dd497bc981a06a
            nokogiri (1.19.4-x86_64-linux-musl) sha256=17dfb7c1fa194ae02fbf7c51a7afc8d278045ab3fdacfd86f91d02d7b274470b
            racc (1.8.1) sha256=4a7f6929691dbec8b5209a0b373bc2614882b55fc5d2e447a21aaa691303d62f

          BUNDLED WITH
            4.0.20
        LOCKFILE
      end

      it 'includes platform in offense' do
        expect(offenses.size).to eq(1)
        expect(offenses.first.message)
          .to eq 'Corresponding lockfile missing checksum for 3 gems: ' \
                 '`ffi (1.17.4-aarch64-linux-gnu)`, `ffi (1.17.4-x86_64-darwin)`, ' \
                 '`nokogiri (1.19.4-aarch64-linux-musl)`.'
      end
    end

    context 'when unused platform checksums are found' do
      let(:lockfile_source) do
        <<~LOCKFILE
          GEM
            remote: https://rubygems.org/
            specs:
              ffi (1.17.4-aarch64-linux-musl)
              ffi (1.17.4-arm-linux-gnu)
              ffi (1.17.4-arm-linux-musl)
              ffi (1.17.4-arm64-darwin)
              ffi (1.17.4-x86_64-linux-gnu)
              ffi (1.17.4-x86_64-linux-musl)
              nokogiri (1.19.4-aarch64-linux-musl)
                racc (~> 1.4)
              nokogiri (1.19.4-arm-linux-gnu)
                racc (~> 1.4)
              nokogiri (1.19.4-arm-linux-musl)
                racc (~> 1.4)
              nokogiri (1.19.4-arm64-darwin)
                racc (~> 1.4)
              nokogiri (1.19.4-x86_64-darwin)
                racc (~> 1.4)
              nokogiri (1.19.4-x86_64-linux-gnu)
                racc (~> 1.4)
              nokogiri (1.19.4-x86_64-linux-musl)
                racc (~> 1.4)
              racc (1.8.1)

          PLATFORMS
            aarch64-linux
            aarch64-linux-musl
            arm-linux-gnu
            arm-linux-musl
            arm64-darwin
            java
            ruby
            x64-mingw-ucrt
            x86_64-darwin
            x86_64-linux
            x86_64-linux-gnu
            x86_64-linux-musl

          DEPENDENCIES
            ffi
            nokogiri

          CHECKSUMS
            ffi (1.17.4-aarch64-linux-gnu) sha256=b208f06f91ffd8f5e1193da3cae3d2ccfc27fc36fba577baf698d26d91c080df
            ffi (1.17.4-aarch64-linux-musl) sha256=9286b7a615f2676245283aef0a0a3b475ae3aae2bb5448baace630bb77b91f39
            ffi (1.17.4-arm-linux-gnu) sha256=d6dbddf7cb77bf955411af5f187a65b8cd378cb003c15c05697f5feee1cb1564
            ffi (1.17.4-arm-linux-musl) sha256=9d4838ded0465bef6e2426935f6bcc93134b6616785a84ffd2a3d82bc3cf6f95
            ffi (1.17.4-arm64-darwin) sha256=19071aaf1419251b0a46852abf960e77330a3b334d13a4ab51d58b31a937001b
            ffi (1.17.4-x86_64-darwin) sha256=aa70390523cf3235096cf64962b709b4cfbd5c082a2cb2ae714eb0fe2ccda496
            ffi (1.17.4-x86_64-linux-gnu) sha256=9d3db14c2eae074b382fa9c083fe95aec6e0a1451da249eab096c34002bc752d
            ffi (1.17.4-x86_64-linux-musl) sha256=3fdf9888483de005f8ef8d1cf2d3b20d86626af206cbf780f6a6a12439a9c49e
            nokogiri (1.19.4-aarch64-linux-gnu) sha256=1269fb644a6de405057a53dd5c762b1209b43ca7424f839454d3dbc677c31a8f
            nokogiri (1.19.4-aarch64-linux-musl) sha256=35c65b9ce72b3bb03207bdbe7067915019dc18c1b9b59139684bd6690fdd01af
            nokogiri (1.19.4-arm-linux-gnu) sha256=a301313e38bb065d68239e79734bcd6f56fb6efaacebde29e9abf2a4735340ca
            nokogiri (1.19.4-arm-linux-musl) sha256=588923c101bcfa78869734d247d25b598674323e7f22474fc468f6e5647311eb
            nokogiri (1.19.4-arm64-darwin) sha256=a46db9853286e6597b36ebc6953817d15acf3a299583eb3f89fdc6f91dd63527
            nokogiri (1.19.4-x86_64-darwin) sha256=7fd17057d3e1f00e9954a74b3cd76595d3d4a5ef233b7ed9599047c204f70551
            nokogiri (1.19.4-x86_64-linux-gnu) sha256=379fae440b28915e3f19d752ce2dcf8465ed2b2fbefd2a7ca0dd497bc981a06a
            nokogiri (1.19.4-x86_64-linux-musl) sha256=17dfb7c1fa194ae02fbf7c51a7afc8d278045ab3fdacfd86f91d02d7b274470b
            racc (1.8.1) sha256=4a7f6929691dbec8b5209a0b373bc2614882b55fc5d2e447a21aaa691303d62f

          BUNDLED WITH
            4.0.20
        LOCKFILE
      end

      it 'includes platform in offense' do
        expect(offenses.size).to eq(1)
        expect(offenses.first.message)
          .to eq 'Corresponding lockfile has 3 unused gem checksums for: ' \
                 '`ffi (1.17.4-aarch64-linux-gnu)`, `ffi (1.17.4-x86_64-darwin)`, ' \
                 '`nokogiri (1.19.4-aarch64-linux-gnu)`.'
      end
    end
  end

  context 'when checksums are duplicated' do
    let(:lockfile_source) do
      <<~LOCKFILE
        GEM
          specs:
            rake (13.0.1)
            rspec (3.9.0)
            dep (1.0.0)
              dep2 (~> 1.0)
            dep2 (1.0.0)
              dep3 (~> 1.0)
            dep3 (1.0.0)

        PLATFORMS
          ruby

        DEPENDENCIES
          dep (~> 1.0.0)
          rake (~> 13.0)
          rspec (~> 3.7)

        CHECKSUMS
          dep (1.0.0) sha256=9650a793f6859a43b6641671278f79cfead60ac714148aabe4e3f0060480089a
          dep2 (1.0.0) sha256=a9278230016edc5317c053f8e84c1e1dea6827dec028e5481e2294a4e11e7333
          dep2 (1.0.0) sha256=a9278230016edc5317c053f8e84c1e1dea6827dec028e5481e2294a4e11e7333
          dep3 (1.0.0) sha256=1c6ba63092cda343eb53fc657110c71c754c56484aad42578495227d717a8249
          rake (13.0.1) sha256=292a08eb3064e972e3e07e4c297d54a93433439ff429e58a403ae05584fad870
          rake (13.0.1) sha256=292a08eb3064e972e3e07e4c297d54a93433439ff429e58a403ae05584fad870
          rspec (3.9.0) sha256=90a037a7cc02365d7c112201881839aafbc875a88094423bc8cba778c98bfac3
          rake (13.0.1) sha256=292a08eb3064e972e3e07e4c297d54a93433439ff429e58a403ae05584fad870

        RUBY VERSION
          ruby 3.4.10p104

        BUNDLED WITH
          4.0.20
      LOCKFILE
    end

    it 'registers an offense' do
      expect(offenses.size).to eq(1)
      expect(offenses.first.message).to eq(
        'Corresponding lockfile has 2 duplicate gem checksums for: `dep2 (1.0.0)`, `rake (13.0.1)`.'
      )
    end
  end

  {
    'gems.rb' => 'gems.locked',
    'Gemfile.next' => 'Gemfile.next.lock',
    'Gemfile_next' => 'Gemfile_next.lock',
    'rails-7.gemfile' => 'rails-7.gemfile.lock'
  }.each do |gemfile_name, lockfile_name|
    context "when using #{gemfile_name} and #{lockfile_name}" do
      let(:gemfile) { File.expand_path(gemfile_name) }
      let(:lockfile_name) { lockfile_name }

      context 'when every gem has checksum' do
        let(:lockfile_source) do
          <<~LOCKFILE
            GEM
              remote: https://rubygems.org/
              specs:
                rake (13.0.1)

            PLATFORMS
              ruby

            DEPENDENCIES
              rake (~> 13.0)

            CHECKSUMS
              rake (13.0.1) sha256=292a08eb3064e972e3e07e4c297d54a93433439ff429e58a403ae05584fad870

            BUNDLED WITH
              4.0.20
          LOCKFILE
        end

        it 'does not register an offense' do
          expect(offenses).to be_empty
        end
      end

      context 'when missing CHECKSUMS section' do
        let(:lockfile_source) do
          <<~LOCKFILE
            GEM
              remote: https://rubygems.org/
              specs:
                rake (13.0.1)

            PLATFORMS
              ruby

            DEPENDENCIES
              rake (~> 13.0)

            BUNDLED WITH
              4.0.20
          LOCKFILE
        end

        it 'registers an offense' do
          expect(offenses.size).to eq(1)
          expect(offenses.first.message).to eq(
            'Corresponding lockfile has no checksums section, run `bundle lock --add-checksums`.'
          )
        end

        context "when only Gemfile.lock exists instead of #{lockfile_name}" do
          let(:lockfile_name) { 'Gemfile.lock' }

          it "does not read Gemfile.lock for #{gemfile_name}" do
            expect(offenses).to be_empty
          end
        end
      end
    end
  end

  describe '#external_dependency_checksum' do
    let(:create_lockfile?) { false }
    let(:lockfile_source) { "GEM\n  specs:\n    rake (13.0.1)\n" }
    let(:other_lockfile_source) { "GEM\n  specs:\n    rake (13.0.2)\n" }

    # A new cop instance for each call, because the checksum is memoized per instance.
    def checksum
      cop_class.new(config).external_dependency_checksum
    end

    context 'when there are no lockfiles' do
      it 'returns nil' do
        expect(checksum).to be_nil
      end
    end

    context 'when Gemfile.lock exists' do
      before { create_file('Gemfile.lock', lockfile_source) }

      it 'returns a string' do
        expect(checksum).to be_a(String)
      end

      it 'returns the same value when nothing changes' do
        first_checksum = checksum

        expect(checksum).to eq(first_checksum)
      end

      it 'changes when Gemfile.lock changes' do
        expect { create_file('Gemfile.lock', other_lockfile_source) }.to(change { checksum })
      end

      it 'changes when Gemfile.lock is deleted' do
        expect { File.delete('Gemfile.lock') }.to change { checksum }.to(nil)
      end

      it 'changes when Gemfile.lock moves to another directory' do
        expect do
          FileUtils.mkdir_p('sub')
          FileUtils.mv('Gemfile.lock', 'sub/Gemfile.lock')
        end.to(change { checksum })
      end

      it 'changes when another lockfile is created' do
        expect { create_file('sub/Gemfile.lock', lockfile_source) }.to(change { checksum })
      end

      it 'is memoized for the lifetime of the cop' do
        cop = cop_class.new(config)

        expect { create_file('Gemfile.lock', other_lockfile_source) }
          .not_to(change { cop.external_dependency_checksum })
      end

      context 'when Gemfile.lock cannot be read' do
        def make_lockfile_unreadable
          allow(File).to receive(:open).and_call_original
          allow(File).to receive(:open)
            .with(File.expand_path('Gemfile.lock'), 'rb').and_raise(Errno::EPERM)
        end

        it 'returns a checksum instead of raising' do
          make_lockfile_unreadable

          expect(checksum).to be_a(String)
        end

        it 'returns a different checksum than when it can be read' do
          expect { make_lockfile_unreadable }.to(change { checksum })
        end
      end
    end

    %w[
      gems.locked
      Gemfile.next.lock
      Gemfile_next.lock
      rails-7.gemfile.lock
    ].each do |lockfile_name|
      context "when #{lockfile_name} exists" do
        before { create_file(lockfile_name, lockfile_source) }

        it "changes when #{lockfile_name} changes" do
          expect { create_file(lockfile_name, other_lockfile_source) }.to(change { checksum })
        end
      end
    end

    context 'when a lockfile is in a subdirectory' do
      before { create_file('sub/Gemfile.lock', lockfile_source) }

      it 'changes when the nested lockfile changes' do
        expect { create_file('sub/Gemfile.lock', other_lockfile_source) }.to(change { checksum })
      end
    end

    context 'when a lockfile is in a hidden directory' do
      it 'ignores it' do
        expect { create_file('.hidden/Gemfile.lock', lockfile_source) }.not_to(change { checksum })
      end
    end

    context 'when a directory is named like a lockfile' do
      it 'ignores it' do
        expect { FileUtils.mkdir_p('sub/Gemfile.lock') }.not_to(change { checksum })
      end
    end

    context 'when a lockfile is excluded by `AllCops: Exclude`' do
      let(:all_cops_config) do
        super().merge('Exclude' => [File.join(Dir.pwd, 'vendor/**/*')])
      end

      before { create_file('Gemfile.lock', lockfile_source) }

      it 'ignores it' do
        expect { create_file('vendor/bundle/foo/Gemfile.lock', lockfile_source) }
          .not_to(change { checksum })
      end
    end
  end
end
