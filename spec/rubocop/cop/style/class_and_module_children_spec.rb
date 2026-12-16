# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::ClassAndModuleChildren, :config do
  context 'nested style' do
    let(:cop_config) { { 'EnforcedStyle' => 'nested' } }

    it 'registers an offense for not nested classes' do
      expect_offense(<<~RUBY)
        class FooClass::BarClass
              ^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
        end
      RUBY

      expect_correction(<<~RUBY)
        module FooClass
          class BarClass
          end
        end
      RUBY
    end

    it 'registers an offense for not nested classes when namespace is defined as a class' do
      expect_offense(<<~RUBY)
        class FooClass
        end

        class FooClass::BarClass
              ^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
        end
      RUBY

      expect_correction(<<~RUBY)
        class FooClass
        end

        class FooClass
          class BarClass
          end
        end
      RUBY
    end

    it 'registers an offense for not nested classes when namespace is defined as a module' do
      expect_offense(<<~RUBY)
        module FooClass
        end

        class FooClass::BarClass
              ^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
        end
      RUBY

      expect_correction(<<~RUBY)
        module FooClass
        end

        module FooClass
          class BarClass
          end
        end
      RUBY
    end

    it 'registers an offense for not nested classes with explicit superclass' do
      expect_offense(<<~RUBY)
        class FooClass::BarClass < Super
              ^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
        end
      RUBY

      expect_correction(<<~RUBY)
        module FooClass
          class BarClass < Super
          end
        end
      RUBY
    end

    it 'registers an offense for not nested modules' do
      expect_offense(<<~RUBY)
        module FooModule::BarModule
               ^^^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
        end
      RUBY

      expect_correction(<<~RUBY)
        module FooModule
          module BarModule
          end
        end
      RUBY
    end

    it 'registers an offense for partially nested classes' do
      expect_offense(<<~RUBY)
        class Foo::Bar
              ^^^^^^^^ Use nested module/class definitions instead of compact style.
          class Baz
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        module Foo
          class Bar
          class Baz
          end
          end
        end
      RUBY
    end

    it 'registers an offense for partially nested modules' do
      expect_offense(<<~RUBY)
        module Foo::Bar
               ^^^^^^^^ Use nested module/class definitions instead of compact style.
          module Baz
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        module Foo
          module Bar
          module Baz
          end
          end
        end
      RUBY
    end

    it 'preserves comments' do
      expect_offense(<<~RUBY)
        # top comment
        class Foo::Bar # describe Foo::Bar
              ^^^^^^^^ Use nested module/class definitions instead of compact style.
        end
      RUBY

      expect_correction(<<~RUBY)
        # top comment
        module Foo
          class Bar # describe Foo::Bar
          end
        end
      RUBY
    end

    it 'accepts nested children' do
      expect_no_offenses(<<~RUBY)
        class FooClass
          class BarClass
          end
        end

        module FooModule
          module BarModule
          end
        end
      RUBY
    end

    it 'accepts cbase class name' do
      expect_no_offenses(<<~RUBY)
        class ::Foo
        end
      RUBY
    end

    it 'accepts cbase module name' do
      expect_no_offenses(<<~RUBY)
        module ::Foo
        end
      RUBY
    end

    it 'accepts a class whose namespace is a method call' do
      expect_no_offenses(<<~RUBY)
        class self.class::Foo
        end
      RUBY
    end

    it 'accepts a module whose namespace is a method call' do
      expect_no_offenses(<<~RUBY)
        module self.class::Foo
        end
      RUBY
    end

    it 'accepts a class whose namespace contains a method call at any nesting level' do
      expect_no_offenses(<<~RUBY)
        class self.class::Foo::Bar
        end
      RUBY
    end

    it 'registers an offense for not nested classes with a cbase namespace' do
      expect_offense(<<~RUBY)
        class ::FooClass::BarClass
              ^^^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
        end
      RUBY

      expect_correction(<<~RUBY)
        module ::FooClass
          class BarClass
          end
        end
      RUBY
    end

    it 'accepts :: in parent class on inheritance' do
      expect_no_offenses(<<~RUBY)
        class FooClass
          class BarClass
          end
        end

        class BazClass < FooClass::BarClass
        end
      RUBY
    end

    it 'accepts compact style when inside another module' do
      expect_no_offenses(<<~RUBY)
        module Z
          module X::Y
          end
        end
      RUBY
    end

    it 'accepts compact style when inside another class' do
      expect_no_offenses(<<~RUBY)
        class Z
          module X::Y
          end
        end
      RUBY
    end

    it 'registers an offense and corrects a compact definition assigned to a constant' do
      expect_offense(<<~RUBY)
        X =
        class FooClass::BarClass
              ^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
        end
      RUBY

      expect_correction(<<~RUBY)
        X =
        module FooClass
          class BarClass
          end
        end
      RUBY
    end
  end

  context 'compact style' do
    let(:cop_config) { { 'EnforcedStyle' => 'compact' } }

    it 'registers an offense for classes with nested children' do
      expect_offense(<<~RUBY)
        class FooClass
              ^^^^^^^^ Use compact module/class definition instead of nested style.
          class BarClass
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class FooClass::BarClass
        end
      RUBY
    end

    it 'registers an offense and corrects when the body is indented less than the configured width' do
      expect_offense(<<~RUBY)
        module FooModule
               ^^^^^^^^^ Use compact module/class definition instead of nested style.
          class BarClass
         do_something
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class FooModule::BarClass
         do_something
        end
      RUBY
    end

    it 'registers an offense and corrects a nested definition that is not at the top level' do
      expect_offense(<<~RUBY)
        module Foo
          do_something

          module Bar
                 ^^^ Use compact module/class definition instead of nested style.
            module Baz
              def qux
              end
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        module Foo
          do_something

          module Bar::Baz
            def qux
            end
          end
        end
      RUBY
    end

    it 'registers an offense for modules with nested children' do
      expect_offense(<<~RUBY)
        module FooModule
               ^^^^^^^^^ Use compact module/class definition instead of nested style.
          module BarModule
            def method_example
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        module FooModule::BarModule
          def method_example
          end
        end
      RUBY
    end

    it 'correctly indents heavily nested children' do
      expect_offense(<<~RUBY)
        module FooModule
               ^^^^^^^^^ Use compact module/class definition instead of nested style.
          module BarModule
            module BazModule
              module QuxModule
                CONST = 1

                def method_example
                end
              end
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        module FooModule::BarModule::BazModule::QuxModule
          CONST = 1

          def method_example
          end
        end
      RUBY
    end

    it 'registers an offense for classes with partially nested children' do
      expect_offense(<<~RUBY)
        class Foo::Bar
              ^^^^^^^^ Use compact module/class definition instead of nested style.
          class Baz
          end
        end

        class Foo
              ^^^ Use compact module/class definition instead of nested style.
          class Bar::Baz
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo::Bar::Baz
        end

        class Foo::Bar::Baz
        end
      RUBY
    end

    it 'registers an offense for deeply nested children' do
      expect_offense(<<~RUBY)
        class Foo
              ^^^ Use compact module/class definition instead of nested style.
          class Bar
            class Baz
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo::Bar::Baz
        end
      RUBY
    end

    it 'registers an offense for modules with partially nested children' do
      expect_offense(<<~RUBY)
        module Foo::Bar
               ^^^^^^^^ Use compact module/class definition instead of nested style.
          module Baz
          end
        end

        module Foo
               ^^^ Use compact module/class definition instead of nested style.
          module Bar::Baz
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        module Foo::Bar::Baz
        end

        module Foo::Bar::Baz
        end
      RUBY
    end

    it 'preserves comments between classes' do
      expect_offense(<<~RUBY)
        # describe Foo
        # more Foo
        class Foo
              ^^^ Use compact module/class definition instead of nested style.
          # describe Bar
          # more Bar
          class Bar
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        # describe Foo
        # more Foo
        # describe Bar
        # more Bar
        class Foo::Bar
        end
      RUBY
    end

    it 'accepts compact style for classes/modules' do
      expect_no_offenses(<<~RUBY)
        class FooClass::BarClass
        end

        module FooClass::BarModule
        end
      RUBY
    end

    it 'accepts nesting for classes/modules with more than one child' do
      expect_no_offenses(<<~RUBY)
        class FooClass
          class BarClass
          end
          class BazClass
          end
        end

        module FooModule
          module BarModule
          end
          class BazModule
          end
        end
      RUBY
    end

    it 'accepts class/module with single method' do
      expect_no_offenses(<<~RUBY)
        class FooClass
          def bar_method
          end
        end
      RUBY
    end

    it 'accepts nesting for classes with an explicit superclass' do
      expect_no_offenses(<<~RUBY)
        class FooClass < Super
          class BarClass
          end
        end
      RUBY
    end

    it 'registers an offense for tab-intended nested children' do
      expect_offense(<<~RUBY)
        module A
               ^ Use compact module/class definition instead of nested style.
        \tmodule B
        \t\tmodule C
        \t\t\tbody
        \t\tend
        \tend
        end
      RUBY

      expect_correction(<<~RUBY)
        module A::B::C
        \t\t\tbody
        end
      RUBY
    end

    it 'registers an offense and corrects when the child is indented more than its `end`' do
      expect_offense(<<~RUBY)
        module A
               ^ Use compact module/class definition instead of nested style.
              class B
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class A::B
        end
      RUBY
    end

    context 'with tab indentation enforced' do
      let(:other_cops) { { 'Layout/IndentationStyle' => { 'EnforcedStyle' => 'tabs' } } }

      it 'registers an offense and corrects tab-intended nested children' do
        expect_offense(<<~RUBY)
          module A
                 ^ Use compact module/class definition instead of nested style.
          \tmodule B
          \t\tmodule C
          \t\t\tbody
          \t\tend
          \tend
          end
        RUBY

        expect_correction(<<~RUBY)
          module A::B::C
          \tbody
          end
        RUBY
      end

      it 'registers an offense and corrects a nested definition inside a namespace being compacted' do
        expect_offense(<<~RUBY)
          module Foo
                 ^^^ Use compact module/class definition instead of nested style.
          \tmodule Bar
          \t\tdo_something

          \t\tmodule Baz
                   ^^^ Use compact module/class definition instead of nested style.
          \t\t\tmodule Qux
          \t\t\t\tdef quux
          \t\t\t\tend
          \t\t\tend
          \t\tend
          \tend
          end
        RUBY

        expect_correction(<<~RUBY)
          module Foo::Bar
          \tdo_something

          \tmodule Baz::Qux
          \t\tdef quux
          \t\tend
          \tend
          end
        RUBY
      end

      it 'registers an offense and corrects a child whose body starts on the definition line' do
        expect_offense(<<~RUBY)
          module A
                 ^ Use compact module/class definition instead of nested style.
             class B; c; end
          end
        RUBY

        expect_correction(<<~RUBY)
          class A::B; c
          end
        RUBY
      end

      it 'registers an offense and corrects when the body continues past the definition line' do
        expect_offense(<<~RUBY)
          module A
                 ^ Use compact module/class definition instead of nested style.
             class B; c
               d
             end
          end
        RUBY

        expect_correction(<<~RUBY)
          class A::B; c
          \t\td
          end
        RUBY
      end

      context "when `Layout/IndentationStyle` has a different `IndentationWidth` than `Layout/IndentationWidth`'s `Width`" do
        let(:other_cops) do
          {
            'Layout/IndentationStyle' => { 'EnforcedStyle' => 'tabs', 'IndentationWidth' => 4 },
            'Layout/IndentationWidth' => { 'Width' => 2 }
          }
        end

        it 'indents the compacted body based on `Layout/IndentationWidth`' do
          expect_offense(<<~RUBY)
            module A
                   ^ Use compact module/class definition instead of nested style.
            \tmodule B
            \t\tmodule C
            \t\t\tbody
            \t\tend
            \tend
            end
          RUBY

          expect_correction(<<~RUBY)
            module A::B::C
            \tbody
            end
          RUBY
        end
      end
    end

    context 'with unindented nested nodes' do
      it 'registers an offense and autocorrects unindented class' do
        expect_offense(<<~RUBY)
          module M
                 ^ Use compact module/class definition instead of nested style.
          class C
          end
          end
        RUBY

        expect_correction(<<~RUBY)
          class M::C
          end
        RUBY
      end

      it 'registers an offense and autocorrects unindented class and method' do
        expect_offense(<<~RUBY)
          module M
                 ^ Use compact module/class definition instead of nested style.
          class C
          def foo; 1; end
          end
          end
        RUBY

        expect_correction(<<~RUBY)
          class M::C
          def foo; 1; end
          end
        RUBY
      end

      it 'registers an offense and autocorrects unindented method' do
        expect_offense(<<~RUBY)
          module M
                 ^ Use compact module/class definition instead of nested style.
            class C
            def foo; 1; end
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class M::C
            def foo; 1; end
          end
        RUBY
      end

      context 'with tab-intended nested nodes' do
        it 'registers an offense and autocorrects when 3rd-level module has unintended body' do
          expect_offense(<<~RUBY)
            module A
                   ^ Use compact module/class definition instead of nested style.
            \tmodule B
            \t\tmodule C
            \t\tbody
            \t\tend
            \tend
            end
          RUBY

          expect_correction(<<~RUBY)
            module A::B::C
            \t\tbody
            end
          RUBY
        end

        it 'registers an offense and autocorrects when all nested modules have the same indentation' do
          expect_offense(<<~RUBY)
            module A
                   ^ Use compact module/class definition instead of nested style.
            \tmodule B
            \tmodule C
            \tbody
            \tend
            \tend
            end
          RUBY

          expect_correction(<<~RUBY)
            module A::B::C
            \tbody
            end
          RUBY
        end

        it 'registers an offense and autocorrects when all nested modules have the same indentation and nested body is intended' do
          expect_offense(<<~RUBY)
            module A
                   ^ Use compact module/class definition instead of nested style.
            \tmodule B
            \tmodule C
            \t\tbody
            \tend
            \tend
            end
          RUBY

          expect_correction(<<~RUBY)
            module A::B::C
            \t\tbody
            end
          RUBY
        end
      end
    end

    context 'with one-liner class definition' do
      it 'registers an offense for classes with nested one-liner children' do
        expect_offense(<<~RUBY)
          class FooClass
                ^^^^^^^^ Use compact module/class definition instead of nested style.
            class BarClass; end
          end
        RUBY

        expect_correction(<<~RUBY)
          class FooClass::BarClass
          end
        RUBY
      end

      it 'registers an offense and keeps the superclass of a one-liner child' do
        expect_offense(<<~RUBY)
          module A
                 ^ Use compact module/class definition instead of nested style.
            class C < D; end
          end
        RUBY

        expect_correction(<<~RUBY)
          class A::C < D
          end
        RUBY
      end

      it 'keeps the separator before the closing keyword when both definitions end on the same line' do
        expect_offense(<<~RUBY)
          module A; class B < C; end end
                 ^ Use compact module/class definition instead of nested style.
        RUBY

        expect_correction(<<~RUBY)
          class A::B < C; end
        RUBY
      end

      it 'registers an offense and keeps the body of a one-liner child' do
        expect_offense(<<~RUBY)
          module A
                 ^ Use compact module/class definition instead of nested style.
            class C; x; end
          end
        RUBY

        expect_correction(<<~RUBY)
          class A::C; x
          end
        RUBY
      end

      it 'registers an offense when one-liner class definition is 3 levels deep' do
        expect_offense(<<~RUBY)
          class A < B
            class C
                  ^ Use compact module/class definition instead of nested style.
              class D; end
            end

            class E
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class A < B
            class C::D
            end

            class E
            end
          end
        RUBY
      end

      it 'registers an offense when one-liner class definition is 4 levels deep' do
        expect_offense(<<~RUBY)
          class A < B
            class F
              class C
                    ^ Use compact module/class definition instead of nested style.
                class D; end
              end

              class E
              end
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class A < B
            class F
              class C::D
              end

              class E
              end
            end
          end
        RUBY
      end

      it 'registers an offense when one-liner class definition has multiple whitespaces before the `end` token' do
        expect_offense(<<~RUBY)
          class A < B
            class C
                  ^ Use compact module/class definition instead of nested style.
              class D;    end
            end

            class E
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class A < B
            class C::D
            end

            class E
            end
          end
        RUBY
      end
    end
  end

  context 'when EnforcedStyleForClasses is set' do
    let(:cop_config) do
      { 'EnforcedStyle' => 'nested', 'EnforcedStyleForClasses' => enforced_style_for_classes }
    end

    context 'EnforcedStyleForClasses: nil' do
      let(:enforced_style_for_classes) { nil }

      it 'uses the set `EnforcedStyle` for classes' do
        expect_offense(<<~RUBY)
          class FooClass::BarClass
                ^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
          end
        RUBY

        expect_correction(<<~RUBY)
          module FooClass
            class BarClass
            end
          end
        RUBY
      end
    end

    context 'EnforcedStyleForClasses: compact' do
      let(:enforced_style_for_classes) { 'compact' }

      it 'registers an offense for classes with nested children' do
        expect_offense(<<~RUBY)
          class FooClass
                ^^^^^^^^ Use compact module/class definition instead of nested style.
            class BarClass
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class FooClass::BarClass
          end
        RUBY
      end
    end

    context 'EnforcedStyle: compact + EnforcedStyleForClasses: nested' do
      let(:cop_config) do
        { 'EnforcedStyle' => 'compact', 'EnforcedStyleForClasses' => 'nested' }
      end

      it 'registers an offense for a compact class but does not autocorrect it when ' \
         'the module style would immediately re-compact the namespace wrapper' do
        expect_offense(<<~RUBY)
          class FooClass::BarClass
                ^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
          end
        RUBY

        expect_no_corrections
      end

      it 'registers an offense for a compact class with a superclass' do
        expect_offense(<<~RUBY)
          class FooClass::BarClass < Super
                ^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
          end
        RUBY

        expect_no_corrections
      end

      it 'autocorrects a compact class when the namespace is known to be a class' do
        expect_offense(<<~RUBY)
          class FooClass
          end
          class FooClass::BarClass
                ^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
          end
        RUBY

        expect_correction(<<~RUBY)
          class FooClass
          end
          class FooClass
            class BarClass
            end
          end
        RUBY
      end

      it 'registers an offense for modules with nested children' do
        expect_offense(<<~RUBY)
          module FooModule
                 ^^^^^^^^^ Use compact module/class definition instead of nested style.
            module BarModule
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          module FooModule::BarModule
          end
        RUBY
      end

      it 'registers an offense for a module with a nested class but does not autocorrect it ' \
         'when the class style would immediately re-nest the compacted definition' do
        expect_offense(<<~RUBY)
          module FooModule
                 ^^^^^^^^^ Use compact module/class definition instead of nested style.
            class BarClass
            end
          end
        RUBY

        expect_no_corrections
      end
    end
  end

  context 'when EnforcedStyleForModules is set' do
    let(:cop_config) do
      { 'EnforcedStyle' => 'nested', 'EnforcedStyleForModules' => enforced_style_for_modules }
    end

    context 'EnforcedStyleForModules: nil' do
      let(:enforced_style_for_modules) { nil }

      it 'uses the set `EnforcedStyle` for modules' do
        expect_offense(<<~RUBY)
          module FooModule::BarModule
                 ^^^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
          end
        RUBY

        expect_correction(<<~RUBY)
          module FooModule
            module BarModule
            end
          end
        RUBY
      end
    end

    context 'EnforcedStyleForModules: compact' do
      let(:enforced_style_for_modules) { 'compact' }

      it 'registers an offense for modules with nested children' do
        expect_offense(<<~RUBY)
          module FooModule
                 ^^^^^^^^^ Use compact module/class definition instead of nested style.
            module BarModule
              def method_example
              end
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          module FooModule::BarModule
            def method_example
            end
          end
        RUBY
      end
    end

    context 'EnforcedStyle: compact + EnforcedStyleForModules: nested' do
      let(:cop_config) do
        { 'EnforcedStyle' => 'compact', 'EnforcedStyleForModules' => 'nested' }
      end

      it 'registers an offense for a compact module and autocorrects it' do
        expect_offense(<<~RUBY)
          module FooModule::BarModule
                 ^^^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
          end
        RUBY

        expect_correction(<<~RUBY)
          module FooModule
            module BarModule
            end
          end
        RUBY
      end

      it 'registers an offense for classes with nested children' do
        expect_offense(<<~RUBY)
          class FooClass
                ^^^^^^^^ Use compact module/class definition instead of nested style.
            class BarClass
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class FooClass::BarClass
          end
        RUBY
      end
    end
  end

  context 'with a project index', :project_index do
    context 'EnforcedStyle: nested' do
      let(:cop_config) { { 'EnforcedStyle' => 'nested' } }

      it 'nests with the `class` keyword when the index resolves the namespace to a class' do
        cop.project_index = build_index('file:///lib/foo_class.rb' => "class FooClass\nend\n")

        expect_offense(<<~RUBY)
          class FooClass::BarClass
                ^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
          end
        RUBY

        expect_correction(<<~RUBY)
          class FooClass
            class BarClass
            end
          end
        RUBY
      end

      it 'nests with the `module` keyword when the index resolves the namespace to a module' do
        cop.project_index = build_index('file:///lib/foo_mod.rb' => "module FooModule\nend\n")

        expect_offense(<<~RUBY)
          module FooModule::BarModule
                 ^^^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
          end
        RUBY

        expect_correction(<<~RUBY)
          module FooModule
            module BarModule
            end
          end
        RUBY
      end

      it 'resolves the namespace through the lexical nesting' do
        cop.project_index = build_index(
          'file:///lib/wrap.rb' => "module Wrap\n  class FooClass\n  end\nend\n"
        )

        expect_offense(<<~RUBY)
          module Wrap
            class Other
            end
            class FooClass::BarClass
                  ^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          module Wrap
            class Other
            end
            class FooClass
                class BarClass
                end
            end
          end
        RUBY
      end

      it 'falls back to the module keyword when the namespace is not in the index' do
        cop.project_index = build_index('file:///lib/unrelated.rb' => "class Unrelated\nend\n")

        expect_offense(<<~RUBY)
          class FooClass::BarClass
                ^^^^^^^^^^^^^^^^^^ Use nested module/class definitions instead of compact style.
          end
        RUBY

        expect_correction(<<~RUBY)
          module FooClass
            class BarClass
            end
          end
        RUBY
      end
    end

    context 'EnforcedStyle: compact' do
      let(:cop_config) { { 'EnforcedStyle' => 'compact' } }

      # Platform-realistic paths: the cop compares indexed definition paths
      # with the inspected file's path, and drive-less fake paths behave
      # differently on Windows.
      let(:current_path) { File.expand_path('current.rb') }
      let(:other_path) { File.expand_path('other.rb') }

      def file_uri(path)
        path.start_with?('/') ? "file://#{path}" : "file:///#{path}"
      end

      it 'does not autocorrect when the namespace is not defined elsewhere' do
        source = <<~RUBY
          module FooModule
            module BarModule
            end
          end
        RUBY
        cop.project_index = build_index(file_uri(current_path) => source)

        expect_offense(<<~RUBY, current_path)
          module FooModule
                 ^^^^^^^^^ Use compact module/class definition instead of nested style.
            module BarModule
            end
          end
        RUBY

        expect_no_corrections
      end

      it 'autocorrects when the namespace is defined in another file' do
        source = <<~RUBY
          module FooModule
            module BarModule
            end
          end
        RUBY
        cop.project_index = build_index(
          'file:///lib/current.rb' => source,
          'file:///lib/other.rb' => "module FooModule\nend\n"
        )

        expect_offense(<<~RUBY, current_path)
          module FooModule
                 ^^^^^^^^^ Use compact module/class definition instead of nested style.
            module BarModule
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          module FooModule::BarModule
          end
        RUBY
      end

      it 'autocorrects when the namespace is also defined elsewhere in the same file' do
        source = <<~RUBY
          module FooModule
          end

          module FooModule
            module BarModule
            end
          end
        RUBY
        cop.project_index = build_index(file_uri(current_path) => source)

        expect_offense(<<~RUBY, current_path)
          module FooModule
          end

          module FooModule
                 ^^^^^^^^^ Use compact module/class definition instead of nested style.
            module BarModule
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          module FooModule
          end

          module FooModule::BarModule
          end
        RUBY
      end
    end
  end
end
