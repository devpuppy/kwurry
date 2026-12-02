require 'test_helper'

class ConfigurationTest < Minitest::Test
  using Kwurry

  def calculate
    ->(left, right, offset = 0, operation: nil, round: false) {
      result = left.public_send(operation || :+, right) + offset
      round ? result.round : result
    }
  end

  def test_configurable_threshold_promotes_optional_positionals
    assert_equal 33, calculate.kwurry(3).(10).(20).(3)
    assert_instance_of Proc, calculate.kwurry(3).(10, 20)
    assert_equal 30, calculate.kwurry.(10, 20)
  end

  def test_extra_keywords_supplement_original_required_keywords
    callable = ->(value, required:, operation: :+) { value.public_send(operation, required) }
    choose_operation = callable.kwurry(1, [:operation]).(10, operation: :-)
    assert_instance_of Proc, choose_operation
    assert_equal 7, choose_operation.(required: 3)
  end

  def test_omitted_and_nil_keyword_configuration_remain_automatic
    assert_equal 30, calculate.kwurry(nil, nil).(10, 20)
    assert_equal(-10, calculate.kwurry(2, [:operation]).(10, 20).(operation: :-))
  end

  def test_deferred_calls_accumulate_until_empty_invocation
    pending = calculate.kwurry(2, []).(10, 20).(operation: :-)
    assert_instance_of Proc, pending
    assert_equal(-10, pending.call)
    assert_equal(-10, pending.())
    assert_equal 33, calculate.kwurry(3, []).(10, 20).(3).call
  end

  def test_deferred_execution_checks_threshold_and_original_keywords
    assert_raises(ArgumentError) { calculate.kwurry(3, []).(10, 20).call }
    required = ->(left, right:) { left - right }
    assert_raises(ArgumentError) { required.kwurry(nil, []).(100).call }
    assert_equal 90, required.kwurry(nil, []).(100).(right: 10).call
  end

  def test_deferred_empty_configuration_infers_threshold_and_preserves_defaults
    assert_equal 30, calculate.kwurry(nil, []).(10, 20).call
    assert_instance_of Proc, calculate.kwurry(nil, []).(10)
  end

  def test_deferred_defaults_are_evaluated_on_each_execution
    default_evaluations = 0
    executions = []
    subtract = ->(from, amount = (default_evaluations += 1) * 10) {
      executions << [from, amount]
      from - amount
    }
    pending = subtract.kwurry(nil, [])
    assert_raises(ArgumentError) { pending.call }
    subtract_from_100 = pending.(100)
    assert_equal 0, default_evaluations
    assert_empty executions

    assert_equal 90, subtract_from_100.call
    assert_equal 80, subtract_from_100.call
    assert_equal 95, subtract_from_100.(5).call
    assert_equal 2, default_evaluations
    assert_equal [[100, 10], [100, 20], [100, 5]], executions
  end

  def test_only_the_executing_calls_block_is_forwarded
    subtract = ->(from, amount:, &transform) {
      difference = from - amount
      transform ? transform.call(difference) : difference
    }
    automatic = subtract.kwurry.call(100) { raise 'intermediate block ran' }
    assert_equal '90', automatic.call(amount: 10) { |difference| difference.to_s }

    deferred = subtract.kwurry(nil, []).call(100) { raise 'intermediate block ran' }
    ready = deferred.call(amount: 10) { raise 'intermediate block ran' }
    assert_equal 90, ready.call
    assert_equal '90', ready.call { |difference| difference.to_s }
  end

  def test_deferred_zero_argument_function_executes_only_on_empty_call
    calls = 0
    callable = ->(flag: false) { calls += 1; flag }
    ready = callable.kwurry(0, []).(flag: nil).(flag: true)
    assert_equal 0, calls
    assert_nil ready.call
    assert_equal 1, calls
  end

  def test_configuration_is_validated_before_invocation
    [-1, 0, 1, 4].each { |arity| assert_raises(ArgumentError) { calculate.kwurry(arity) } }
    [2.0, '2', false].each { |arity| assert_raises(TypeError) { calculate.kwurry(arity) } }
    [false, :operation, 'operation', ['operation'], [nil]].each do |keywords|
      assert_raises(TypeError) { calculate.kwurry(nil, keywords) }
    end
    assert_raises(ArgumentError) { calculate.kwurry(2, [:unknown]) }
    assert_equal 30, calculate.kwurry(2, [:round, :round]).(10, 20, round: false)
  end

  def test_rest_threshold_is_unbounded_but_original_minimum_is_not_lowered
    callable = ->(first, *rest, finish:) { [first, rest, finish] }
    assert_equal [1, [2, 3], false], callable.kwurry(3).(1).(2).(3, finish: false)
    assert_raises(ArgumentError) { callable.kwurry(0) }
  end

  def test_keyword_rest_can_have_additional_required_names
    callable = ->(**options) { options }
    assert_instance_of Proc, callable.kwurry(0, [:chosen]).(other: 1)
    assert_equal({chosen: nil}, callable.kwurry(0, [:chosen]).(chosen: nil))
  end

  def test_deferred_branching_and_first_bindings_survive_duplicate_calls
    root = calculate.kwurry(2, []).(100)
    left = root.(10, operation: :-).(operation: :+)
    right = root.(25, operation: :-)
    assert_equal 90, left.call
    assert_equal 75, right.call
    assert_raises(ArgumentError) { root.(unknown: true) }
    assert_equal 105, root.(5).call
  end

  def test_configuration_array_is_copied
    required = [:operation]
    callable = calculate.kwurry(2, required)
    required.clear
    assert_instance_of Proc, callable.(10, 20)
  end

  def test_plain_proc_counts_required_keyword_group_once
    callable = proc { |left, right, first:, second:| [left, right, first, second] }
    pending = callable.kwurry.(first: false, second: nil).(10)
    assert_instance_of Proc, pending
    assert_equal [10, 20, false, nil], pending.(20)
  end

  def test_methods_support_configured_and_deferred_invocation
    receiver = Object.new
    def receiver.subtract(from, offset = 0, amount:)
      from - amount + offset
    end
    callable = receiver.method(:subtract)
    assert_equal 92, callable.kwurry(2).(100, 2).(amount: 10)
    assert_equal 90, callable.kwurry(nil, []).(100, amount: 10).call
  end
end
