require 'test_helper'
require 'open3'
require 'rbconfig'

class InstallationTest < Minitest::Test
  def ruby_check(code)
    output, status = Open3.capture2e(RbConfig.ruby, '-Ilib', '-e', code)
    assert status.success?, output
  end

  def test_refinements_do_not_install_global_methods
    ruby_check <<~'RUBY'
      require 'kwurry'
      raise if Proc.method_defined?(:kwurry) || Proc.method_defined?(:partial)
      raise if Method.method_defined?(:kwurry) || Method.method_defined?(:partial)
      module Scoped
        using Kwurry
        def self.subtract
          ->(from:, amount:) { from - amount }.partial(amount: 10)
        end
        def self.method_example
          'hello'.method(:slice).partial(1).call(2)
        end
      end
      subtract_ten = Scoped.subtract
      raise unless subtract_ten.call(from: 50) == 40
      raise unless subtract_ten.kwurry.call(from: 50) == 40
      raise unless Scoped.method_example == 'el'
      raise if ->{}.respond_to?(:partial) || ->{}.respond_to?(:kwurry)
      raise if 'hello'.method(:slice).respond_to?(:partial)
    RUBY
  end

  def test_global_proc_installation_and_native_curry_remain_independent
    ruby_check <<~'RUBY'
      require 'kwurry/proc'
      subtract = ->(from:, amount:) { from - amount }
      raise unless subtract.partial(amount: 10).kwurry.call(from: 50) == 40
      raise unless ->(left, right) { left - right }.curry.(100).(10) == 90
      raise unless Proc.instance_method(:curry).owner == Proc
      raise if Method.method_defined?(:partial)
    RUBY
  end

  def test_global_method_installation_keeps_procs_unextended_but_results_composable
    ruby_check <<~'RUBY'
      require 'kwurry/method'
      def subtract(from:, amount:)
        from - amount
      end
      raise unless method(:subtract).partial(amount: 10).kwurry.call(from: 50) == 40
      raise unless method(:subtract).kwurry.call(amount: 10).partial.call(from: 50) == 40
      raise if Proc.method_defined?(:partial) || Proc.method_defined?(:kwurry)
    RUBY
  end
end
