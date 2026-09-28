# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::StaticClass, :config do
  it 'registers an offense when class has only class method' do
    expect_offense(<<~RUBY)
      class C
      ^^^^^^^ Prefer modules to classes with only class methods.
        def self.class_method; end
      end
    RUBY

    expect_correction(<<~RUBY)
      module C
        def self.class_method; end
      end
    RUBY
  end

  it 'registers an offense when class has `class << self` with class methods' do
    expect_offense(<<~RUBY)
      class C
      ^^^^^^^ Prefer modules to classes with only class methods.
        def self.class_method; end

        class << self
          def other_class_method; end
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      module C
        def self.class_method; end

        class << self
          def other_class_method; end
        end
      end
    RUBY
  end

  it 'registers an offense when class has `class << self` with an assignment and class methods' do
    expect_offense(<<~RUBY)
      class C
      ^^^^^^^ Prefer modules to classes with only class methods.
        class << self
          @count = 5

          def count; end
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      module C
        class << self
          @count = 5

          def count; end
        end
      end
    RUBY
  end

  it 'does not register an offense when class has `class << self` with macro calls' do
    expect_no_offenses(<<~RUBY)
      class C
        def self.class_method; end

        class << self
          macro_method
        end
      end
    RUBY
  end

  it 'registers an offense when class has assignments along with class methods' do
    expect_offense(<<~RUBY)
      class C
      ^^^^^^^ Prefer modules to classes with only class methods.
        CONST = 1

        def self.class_method; end
      end
    RUBY

    expect_correction(<<~RUBY)
      module C
        CONST = 1

        def self.class_method; end
      end
    RUBY
  end

  it 'does not register an offense when class has instance method' do
    expect_no_offenses(<<~RUBY)
      class C
        def self.class_method; end

        def instance_method; end
      end
    RUBY
  end

  it 'does not register an offense when class has macro-like method' do
    expect_no_offenses(<<~RUBY)
      class C
        def self.class_method; end

        macro_method
      end
    RUBY
  end

  it 'does not register an offense when class is empty' do
    expect_no_offenses(<<~RUBY)
      class C
      end
    RUBY
  end

  it 'does not register an offense when class has a parent' do
    expect_no_offenses(<<~RUBY)
      class C < B
        def self.class_method; end
      end
    RUBY
  end

  it 'does not register an offense when class includes/prepends a module' do
    expect_no_offenses(<<~RUBY)
      class C
        include M
        def self.class_method; end
      end

      class C
        prepend M
        def self.class_method; end
      end
    RUBY
  end

  it 'registers an offense when class extends a module' do
    expect_offense(<<~RUBY)
      class C
      ^^^^^^^ Prefer modules to classes with only class methods.
        extend M
        def self.class_method; end
      end
    RUBY

    expect_correction(<<~RUBY)
      module C
        extend M
        def self.class_method; end
      end
    RUBY
  end

  it 'does not register an offense for modules' do
    expect_no_offenses(<<~RUBY)
      module C
        def self.class_method; end
      end
    RUBY
  end

  context 'with a project index', :project_index do
    def index_with_current(source, sources = {})
      build_index(sources.merge('file:///current.rb' => source))
    end

    it 'does not register an offense when the class is subclassed in another file' do
      source = <<~RUBY
        class Tools
          def self.hammer
          end
        end
      RUBY
      cop.project_index = index_with_current(
        source, 'file:///sub.rb' => "class PowerTools < Tools\nend\n"
      )

      expect_no_offenses(source, 'current.rb')
    end

    it 'registers an offense when no subclass exists in the project' do
      source = <<~RUBY
        class Tools
          def self.hammer
          end
        end
      RUBY
      cop.project_index = index_with_current(
        source, 'file:///other.rb' => "class Unrelated\nend\n"
      )

      expect_offense(<<~RUBY, 'current.rb')
        class Tools
        ^^^^^^^^^^^ Prefer modules to classes with only class methods.
          def self.hammer
          end
        end
      RUBY
    end

    it 'does not register an offense when subclassed transitively' do
      source = <<~RUBY
        class Tools
          def self.hammer
          end
        end
      RUBY
      cop.project_index = index_with_current(
        source,
        'file:///mid.rb' => "class GardenTools < Tools\nend\n",
        'file:///sub.rb' => "class PowerTools < GardenTools\nend\n"
      )

      expect_no_offenses(source, 'current.rb')
    end
  end
end
