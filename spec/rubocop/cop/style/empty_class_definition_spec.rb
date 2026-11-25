# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::EmptyClassDefinition, :config do
  context 'when EnforcedStyle is class_keyword' do
    let(:cop_config) { { 'EnforcedStyle' => 'class_keyword' } }

    it 'registers an offense for Class.new assignment to constant' do
      expect_offense(<<~RUBY)
        FooError = Class.new(StandardError)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
      RUBY

      expect_correction(<<~RUBY)
        class FooError < StandardError
        end
      RUBY
    end

    it 'accepts a constant assignment whose value is used' do
      expect_no_offenses(<<~RUBY)
        result = Child = Class.new(Parent)
      RUBY
    end

    it 'accepts a constant assignment on the left-hand side of &&' do
      expect_no_offenses(<<~RUBY)
        (Child = Class.new(Parent)) && foo
      RUBY
    end

    it 'corrects a constant assignment in a class body' do
      expect_offense(<<~RUBY)
        class Container
          Child = Class.new(Parent)
          ^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Container
          class Child < Parent
          end
        end
      RUBY
    end

    it 'corrects a constant assignment with an unless modifier' do
      expect_offense(<<~RUBY)
        Child = Class.new(Parent) unless defined?(Child)
        ^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
      RUBY

      expect_correction(<<~RUBY)
        class Child < Parent
        end unless defined?(Child)
      RUBY
    end

    it 'corrects a constant assignment in a while loop' do
      expect_offense(<<~RUBY)
        while condition
          Child = Class.new(Parent)
          ^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
        end
      RUBY

      expect_correction(<<~RUBY)
        while condition
          class Child < Parent
          end
        end
      RUBY
    end

    it 'reports a constant assignment returned to an enumerator without correcting it' do
      expect_offense(<<~RUBY)
        for item in items
          Child = Class.new(Parent)
          ^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
        end
      RUBY

      expect_no_corrections
    end

    it 'reports a constant assignment at the end of an ordinary block without correcting it' do
      expect_offense(<<~RUBY)
        included do
          prepare
          Child = Class.new(Parent)
          ^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
        end
      RUBY

      expect_no_corrections
    end

    it 'accepts the constant assignment returned by a module body' do
      expect_no_offenses(<<~RUBY)
        result = module Errors
          prepare
          Child = Class.new(Parent)
        end
      RUBY
    end

    it 'registers an offense for Class.new assignment to a namespaced constant' do
      expect_offense(<<~RUBY)
        Foo::BarError = Class.new(StandardError)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
      RUBY

      expect_correction(<<~RUBY)
        class Foo::BarError < StandardError
        end
      RUBY
    end

    it 'registers an offense for Class.new assignment to a top-level constant' do
      expect_offense(<<~RUBY)
        ::BarError = Class.new(StandardError)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
      RUBY

      expect_correction(<<~RUBY)
        class ::BarError < StandardError
        end
      RUBY
    end

    it 'does not register an offense for Class.new assignment to constant without parent class' do
      expect_no_offenses(<<~RUBY)
        MyClass = Class.new
      RUBY
    end

    it 'registers an offense for indented Class.new assignment to constant' do
      expect_offense(<<~RUBY)
        module Foo
          BarError = Class.new(StandardError)
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
        end
      RUBY

      expect_correction(<<~RUBY)
        module Foo
          class BarError < StandardError
          end
        end
      RUBY
    end

    it 'registers an offense for Class.new assignment to constant with namespaced parent class' do
      expect_offense(<<~RUBY)
        MyClass = Class.new(Alchemy::Admin::PreviewUrl)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
      RUBY

      expect_correction(<<~RUBY)
        class MyClass < Alchemy::Admin::PreviewUrl
        end
      RUBY
    end

    it 'registers an offense for Class.new assignment to constant with absolute parent class path' do
      expect_offense(<<~RUBY)
        MyClass = Class.new(::Safemode::Jail)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
      RUBY

      expect_correction(<<~RUBY)
        class MyClass < ::Safemode::Jail
        end
      RUBY
    end

    it 'does not register an offense for single-line class with inheritance' do
      expect_no_offenses(<<~RUBY)
        class FooError < StandardError; end
      RUBY
    end

    it 'does not register an offense for single-line class without inheritance' do
      expect_no_offenses(<<~RUBY)
        class MyClass; end
      RUBY
    end

    it 'does not register an offense for indented single-line class' do
      expect_no_offenses(<<~RUBY)
        module Foo
          class Bar < Baz; end
        end
      RUBY
    end

    it 'does not register an offense for two-line class with body' do
      expect_no_offenses(<<~RUBY)
        class FooError < StandardError
          def initialize(message)
            super
          end
        end
      RUBY
    end

    it 'does not register an offense for single-line class with body' do
      expect_no_offenses(<<~RUBY)
        class FooError < StandardError; def initialize; end; end
      RUBY
    end

    it 'does not register an offense for two-line class with inheritance' do
      expect_no_offenses(<<~RUBY)
        class FooError < StandardError
        end
      RUBY
    end

    it 'does not register an offense for two-line class without inheritance' do
      expect_no_offenses(<<~RUBY)
        class MyClass
        end
      RUBY
    end

    it 'does not register an offense for Class.new with block using do...end' do
      expect_no_offenses(<<~RUBY)
        Class.new(Settings::Base) do
          def repositories(*_args); end
        end
      RUBY
    end

    it 'does not register an offense for Class.new with block using curly braces' do
      expect_no_offenses(<<~RUBY)
        Class.new(Settings::Base) { setting :var }
      RUBY
    end

    it 'does not register an offense for Class.new with empty block using curly braces' do
      expect_no_offenses(<<~RUBY)
        MyClass = Class.new(StandardError) { }
      RUBY
    end

    it 'does not register an offense for Class.new with empty block using do...end' do
      expect_no_offenses(<<~RUBY)
        MyClass = Class.new(StandardError) do end
      RUBY
    end

    it 'does not register an offense for Class.new with block without parent class' do
      expect_no_offenses(<<~RUBY)
        Class.new do
          def method
          end
        end
      RUBY
    end

    it 'does not register an offense for Class.new assigned to variables (local, instance, class, global)' do
      expect_no_offenses(<<~RUBY)
        local_var = Class.new(Base)
        @instance_var = Class.new(Base)
        @@class_var = Class.new(Base)
        $global_var = Class.new(Base)
      RUBY
    end

    it 'does not register an offense for operator assignment with ||= for variables' do
      expect_no_offenses(<<~RUBY)
        local_var ||= Class.new(Base)
        @instance_var ||= Class.new(Base)
        @@class_var ||= Class.new(Base)
        $global_var ||= Class.new(Base)
      RUBY
    end

    it 'does not register an offense for Class.new in raise statement' do
      expect_no_offenses(<<~RUBY)
        raise Class.new(StandardError)
      RUBY
    end

    it 'does not register an offense for Class.new as method argument' do
      expect_no_offenses(<<~RUBY)
        foo(Class.new(Base))
      RUBY
    end

    it 'does not register an offense for Class.new in return statement' do
      expect_no_offenses(<<~RUBY)
        return Class.new(Error)
      RUBY
    end

    it 'does not register an offense for Class.new with tap block' do
      expect_no_offenses(<<~RUBY)
        Class.new(Resolvers::BaseResolver).tap do |c|
          c.const_set('MODEL_CLASS', model_class)
        end
      RUBY
    end

    it 'does not register an offense for Class.new in stub_const arguments' do
      expect_no_offenses(<<~RUBY)
        stub_const('FakeService', Class.new)

        stub_const("MicrosoftSync::TestErrorNotPublic", Class.new(StandardError))

        stub_const("MicrosoftSync::TestError",
                   Class.new(MicrosoftSync::Errors::PublicError) do
                     def self.public_message
                       I18n.t "oops, this is a public error"
                     end
                   end)
      RUBY
    end

    it 'does not register an offense for Class.new with variable as parent class' do
      expect_no_offenses(<<~RUBY)
        Class.new(local_var)
        Class.new(@instance_var)
        Class.new(@@class_var)
        Class.new($global_var)
      RUBY
    end

    it 'does not register an offense for Class.new with self as parent class' do
      expect_no_offenses(<<~RUBY)
        MyClass = Class.new(self)
      RUBY
    end

    it 'does not register an offense for constant assignment with ||= when node.expression is nil' do
      expect_no_offenses(<<~RUBY)
        CONST ||= %i{user port proxy}.freeze
      RUBY
    end

    it 'does not register an offense for constant assignment that is not Class.new' do
      expect_no_offenses(<<~RUBY)
        BOOLEAN = ActiveRecord::Type::Boolean.new
      RUBY
    end

    it 'does not register an offense for constant assignment with variable or method call' do
      expect_no_offenses(<<~RUBY)
        CONST = condition
        private_constant :CONST
      RUBY
    end

    it 'does not register an offense for Class.new chained with any method' do
      expect_no_offenses(<<~RUBY)
        MyClass = Class.new(Foreman::Renderer).send(:new)
        MyClass = Class.new(Foreman::Renderer).public_send(:new)
        MyClass = Class.new(StandardError).any_method
        MyClass = Class.new(StandardError).tap { }
        MyClass = Class.new(StandardError).send(:new).another_method
      RUBY
    end

    it 'does not register an offense for Class.new in let, let_it_be and subject blocks' do
      expect_no_offenses(<<~RUBY)
        let(:application_mailer) { Class.new(ActionMailer::Base) }
        let(:my_class) { Class.new }
        let(:view_component) do
          Class.new(ViewComponent::Base)
        end
        let_it_be(:custom_config_class) { Class.new }
        subject { Class.new(ViewComponent::Base) }
        let(:my_class) { Class.new do
          def method
          end
        end }
      RUBY
    end
  end

  context 'when EnforcedStyle is class_keyword with AllowedParentClasses' do
    let(:cop_config) do
      { 'EnforcedStyle' => 'class_keyword', 'AllowedParentClasses' => ['StandardError'] }
    end

    it 'does not register an offense for Class.new with an allowed parent class' do
      expect_no_offenses(<<~RUBY)
        FooError = Class.new(StandardError)
      RUBY
    end

    it 'registers an offense for Class.new with a non-allowed parent class' do
      expect_offense(<<~RUBY)
        FooError = Class.new(ActiveRecord::Base)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
      RUBY

      expect_correction(<<~RUBY)
        class FooError < ActiveRecord::Base
        end
      RUBY
    end

    it 'does not register an offense for class keyword with allowed parent class' do
      expect_no_offenses(<<~RUBY)
        class FooError < StandardError
        end
      RUBY
    end
  end

  context 'when EnforcedStyle is class_new with AllowedParentClasses' do
    let(:cop_config) do
      { 'EnforcedStyle' => 'class_new', 'AllowedParentClasses' => ['ApplicationRecord'] }
    end

    it 'does not register an offense for class keyword with an allowed parent class' do
      expect_no_offenses(<<~RUBY)
        class MyModel < ApplicationRecord
        end
      RUBY
    end

    it 'registers an offense for class keyword with a non-allowed parent class' do
      expect_offense(<<~RUBY)
        class FooError < StandardError
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
        end
      RUBY

      expect_correction(<<~RUBY)
        FooError = Class.new(StandardError)
      RUBY
    end

    it 'does not register an offense for Class.new with allowed parent class' do
      expect_no_offenses(<<~RUBY)
        MyModel = Class.new(ApplicationRecord)
      RUBY
    end
  end

  context 'when EnforcedStyle is class_keyword with AllowedParentClasses containing namespaced class' do
    let(:cop_config) { { 'EnforcedStyle' => 'class_keyword', 'AllowedParentClasses' => ['Alchemy::Admin::PreviewUrl'] } }

    it 'does not register an offense for Class.new with an allowed namespaced parent class' do
      expect_no_offenses(<<~RUBY)
        MyClass = Class.new(Alchemy::Admin::PreviewUrl)
      RUBY
    end

    it 'registers an offense for Class.new with a non-allowed parent class' do
      expect_offense(<<~RUBY)
        MyClass = Class.new(StandardError)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
      RUBY

      expect_correction(<<~RUBY)
        class MyClass < StandardError
        end
      RUBY
    end
  end

  context 'when EnforcedStyle is class_new' do
    let(:cop_config) { { 'EnforcedStyle' => 'class_new' } }

    it 'registers an offense for two-line class definition with inheritance' do
      expect_offense(<<~RUBY)
        class FooError < StandardError
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
        end
      RUBY

      expect_correction(<<~RUBY)
        FooError = Class.new(StandardError)
      RUBY
    end

    it 'registers an offense for single-line class definition with inheritance' do
      expect_offense(<<~RUBY)
        class FooError < StandardError; end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
      RUBY

      expect_correction(<<~RUBY)
        FooError = Class.new(StandardError)
      RUBY
    end

    it 'accepts a class definition used as an argument' do
      expect_no_offenses(<<~RUBY)
        register(class Child < Parent; end)
      RUBY
    end

    it 'reports a class definition returned by a block without correcting it' do
      expect_offense(<<~RUBY)
        register { class Child < Parent; end }
                   ^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
      RUBY

      expect_no_corrections
    end

    it 'corrects a class before the last statement of a block' do
      expect_offense(<<~RUBY)
        register do
          class Child < Parent; end
          ^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
          prepare
        end
      RUBY

      expect_correction(<<~RUBY)
        register do
          Child = Class.new(Parent)
          prepare
        end
      RUBY
    end

    it 'corrects a class at the end of a Module.new block' do
      expect_offense(<<~RUBY)
        Module.new do
          class Child < Parent; end
          ^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
        end
      RUBY

      expect_correction(<<~RUBY)
        Module.new do
          Child = Class.new(Parent)
        end
      RUBY
    end

    it 'corrects a class in a rescue branch when the value is discarded' do
      expect_offense(<<~RUBY)
        begin
          load_errors
        rescue LoadError
          class Child < Parent; end
          ^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
        ensure
          cleanup
        end
      RUBY

      expect_correction(<<~RUBY)
        begin
          load_errors
        rescue LoadError
          Child = Class.new(Parent)
        ensure
          cleanup
        end
      RUBY
    end

    it 'does not register an offense for two-line class definition without inheritance' do
      expect_no_offenses(<<~RUBY)
        class MyClass
        end
      RUBY
    end

    it 'does not register an offense for single-line class definition without inheritance' do
      expect_no_offenses(<<~RUBY)
        class MyClass; end
      RUBY
    end

    it 'registers an offense for indented two-line class definition' do
      expect_offense(<<~RUBY)
        module Foo
          class BarError < StandardError
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        module Foo
          BarError = Class.new(StandardError)
        end
      RUBY
    end

    it 'registers an offense for class definition with namespaced parent class' do
      expect_offense(<<~RUBY)
        class MyClass < Alchemy::Admin::PreviewUrl
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
        end
      RUBY

      expect_correction(<<~RUBY)
        MyClass = Class.new(Alchemy::Admin::PreviewUrl)
      RUBY
    end

    it 'registers an offense for class definition with absolute parent class path' do
      expect_offense(<<~RUBY)
        class MyClass < ::Safemode::Jail
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
        end
      RUBY

      expect_correction(<<~RUBY)
        MyClass = Class.new(::Safemode::Jail)
      RUBY
    end

    it 'registers an offense for a parent class with a `do...end` block on a parenthesized call' do
      expect_offense(<<~RUBY)
        class Foo < bar(:baz) do end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
        end
      RUBY

      expect_correction(<<~RUBY)
        Foo = Class.new(bar(:baz) do end)
      RUBY
    end

    it 'does not register an offense for a parent class with a `do...end` block on a command call' do
      expect_no_offenses(<<~RUBY)
        class Foo < bar :baz do end
        end
      RUBY
    end

    it 'does not register an offense for a parent class chained from a `do...end` block on a command call' do
      expect_no_offenses(<<~RUBY)
        class Foo < obj.bar :baz do end.qux
        end
      RUBY
    end

    it 'registers an offense for a parent class with a `do...end` block on a command call inside a brace block' do
      expect_offense(<<~RUBY)
        class Foo < bar { baz :qux do end }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
        end
      RUBY

      expect_correction(<<~RUBY)
        Foo = Class.new(bar { baz :qux do end })
      RUBY
    end

    it 'registers an offense for a parent class with a `do...end` block on a command call inside parentheses' do
      expect_offense(<<~RUBY)
        class Foo < bar((baz :qux do end))
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
        end
      RUBY

      expect_correction(<<~RUBY)
        Foo = Class.new(bar((baz :qux do end)))
      RUBY
    end

    it 'registers an offense for a parent class with a `do...end` block on a command call inside a conditional' do
      expect_offense(<<~RUBY)
        class Foo < if bar
        ^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
          baz :qux do end
        end
        end
      RUBY

      expect_correction(<<~RUBY)
        Foo = Class.new(if bar
          baz :qux do end
        end)
      RUBY
    end

    it 'does not register an offense for Class.new assignment' do
      expect_no_offenses(<<~RUBY)
        FooError = Class.new(StandardError)
      RUBY
    end

    it 'does not register an offense for Class.new without parent class' do
      expect_no_offenses(<<~RUBY)
        MyClass = Class.new
      RUBY
    end

    it 'registers an offense for indented single-line class definition' do
      expect_offense(<<~RUBY)
        module Foo
          class Bar < Baz; end
          ^^^^^^^^^^^^^^^^^^^^ Use `Class.new` instead of the `class` keyword to define an empty class.
        end
      RUBY

      expect_correction(<<~RUBY)
        module Foo
          Bar = Class.new(Baz)
        end
      RUBY
    end

    it 'does not register an offense for class with body' do
      expect_no_offenses(<<~RUBY)
        class FooError < StandardError
          def initialize(message)
            super
          end
        end
      RUBY
    end

    it 'does not register an offense for single-line class with body' do
      expect_no_offenses(<<~RUBY)
        class FooError < StandardError; def initialize; end; end
      RUBY
    end
  end

  context 'when EnforcedStyle is class_definition (deprecated)' do
    let(:cop_config) { { 'EnforcedStyle' => 'class_definition' } }

    it 'registers an offense for Class.new assignment to constant' do
      expect_offense(<<~RUBY)
        FooError = Class.new(StandardError)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use the `class` keyword instead of `Class.new` to define an empty class.
      RUBY

      expect_correction(<<~RUBY)
        class FooError < StandardError
        end
      RUBY
    end
  end

  it 'does not register an offense for `new` of a namespaced constant named `Class`' do
    expect_no_offenses(<<~RUBY)
      FooError = My::Class.new(StandardError)
    RUBY
  end
end
