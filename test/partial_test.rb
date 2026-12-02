require 'test_helper'

class PartialTest < Minitest::Test
  using Kwurry

  def calculate
    ->(left, right, offset = 0, operation: nil, round: false) {
      result = left.public_send(operation || :+, right) + offset
      round ? result.round : result
    }
  end

  def test_partial_never_executes_during_binding_even_when_fully_bound
    calls = 0
    subtract = ->(from:, amount:) { calls += 1; from - amount }
    ready = subtract.partial(amount: 10).partial(from: 50)
    assert_instance_of Proc, ready
    assert_equal 0, calls
    assert_equal 40, ready.call
    assert_equal 40, ready.call
    assert_equal 2, calls
  end

  def test_partial_preserves_first_binding_on_final_invocation
    subtract = ->(from:, amount:) { from - amount }
    assert_equal 40, subtract.partial(amount: 10).call(from: 50, amount: 20)
    assert_equal 75, subtract.partial(from: 100).call(amount: 25, from: 200)
    assert_equal 40, subtract.partial(amount: 10).partial(amount: 90).call(from: 50)
  end

  def test_partial_optional_defaults_nil_false_and_keyword_rest
    callable = ->(first, second = 20, required:, optional: 10, **extras) { [first, second, required, optional, extras] }
    specialized = callable.partial(100, optional: false, x: nil).partial(x: true)
    assert_equal [100, 20, 1, false, {x: nil}], specialized.call(required: 1, optional: nil, x: 9)
    assert_equal [100, 5, 2, false, {x: nil, y: 3}], specialized.call(5, required: 2, y: 3)
  end

  def test_partial_normal_invocation_raises_instead_of_currying
    subtract = ->(from:, amount:) { from - amount }
    assert_raises(ArgumentError) { subtract.partial(amount: 10).call }
    assert_raises(ArgumentError) { subtract.partial(amount: 10).call(from: 50, unknown: 1) }
    assert_raises(ArgumentError) { subtract.partial(unknown: 1) }
    assert_raises(ArgumentError) { ->(a) { a }.partial(1, 2) }
    assert_raises(ArgumentError) { ->(a) { a }.partial(1).call(2) }
  end

  def test_partial_of_plain_proc_keeps_native_leniency_and_array_destructuring
    callable = proc { |a, b| [a, b] }
    assert_equal [1, nil], callable.partial(1).call
    assert_equal [1, 2], callable.partial(1).call(2, 3)
    assert_equal [1, 2], callable.partial.call([1, 2])
    assert_equal [1, 2], callable.partial(1, 2, 3).call
    refute callable.partial.lambda?
    assert ->(a) { a }.partial.lambda?
  end

  def test_partial_without_bindings_preserves_rest_and_trailing_destructuring
    endpoints = proc { |first, *middle, last| [first, middle, last] }
    assert_equal [100, [], 10], endpoints.partial.call([100, 10])
  end

  def test_partial_bound_array_preserves_rest_and_trailing_destructuring
    endpoints = proc { |first, *middle, last| [first, middle, last] }
    specialized = endpoints.partial([100, 10])
    assert_equal [100, [], 10], specialized.call
    assert_equal [[100, 10], [], 25], specialized.call(25)
    assert_equal [[100, 10], [25], 5], specialized.call(25, 5)
    assert_equal [100, [], 10], specialized.call
  end

  def test_partial_nested_destructuring_matches_native_calls
    endpoints = proc { |(first, second), *middle, last| [first, second, middle, last] }
    specialized = endpoints.partial([100, 10])
    [[], [25], [25, 5]].each do |remaining|
      assert_equal endpoints.call([100, 10], *remaining), specialized.call(*remaining)
    end
  end

  def test_partial_rest_and_trailing_positionals_preserve_real_keywords
    endpoints = proc { |first, *middle, last, **options| [first, middle, last, options] }
    assert_equal endpoints.call([100, 10]), endpoints.partial.call([100, 10])
    expected = endpoints.call([100, 10], label: false)
    assert_equal expected, endpoints.partial(label: false).call([100, 10], label: true)
    assert_equal expected, endpoints.partial([100, 10], label: false).call(label: true)
  end

  def test_empty_keyword_hashes_are_normalized_to_positional_only_calls
    endpoints = proc { |first, *middle, last| [first, middle, last] }
    assert_equal [100, [], 10], endpoints.partial.call([100, 10], **{})
    assert_equal [100, [], 10], endpoints.partial([100, 10]).call(**{})
  end

  def test_kwurry_modes_and_partial_composition_keep_native_destructuring
    trailing = proc { |*prefix, last| [prefix, last] }
    expected = trailing.call([100, 10])
    assert_equal [[100], 10], expected
    assert_equal expected, trailing.kwurry.call([100, 10])
    assert_equal expected, trailing.kwurry(nil, []).call([100, 10]).call
    assert_equal expected, trailing.partial([100, 10]).kwurry.call
  end

  def test_partial_preserves_strict_lambda_and_method_array_arguments
    receiver = Object.new
    def receiver.endpoints(first, last)
      [first, last]
    end
    [->(first, last) { [first, last] }, receiver.method(:endpoints)].each do |endpoints|
      specialized = endpoints.partial([100, 10])
      assert_raises(ArgumentError) { specialized.call }
      assert_equal [[100, 10], 25], specialized.call(25)
      assert_raises(ArgumentError) { specialized.call(25, 5) }
    end
  end

  def test_partial_preserves_explicit_keyword_rejection
    positional_only = ->(value, **nil) { value }
    specialized = positional_only.partial
    assert_equal({amount: 10}, specialized.call({amount: 10}))
    expected = assert_raises(ArgumentError) { positional_only.call(amount: 10) }
    actual = assert_raises(ArgumentError) { specialized.call(amount: 10) }
    assert_equal expected.message, actual.message
  end

  def test_partial_keeps_mutable_bound_values_shared_without_rebinding_branches
    values = [100]
    subtract = ->(values:, amount:) { [values.object_id, values.first - amount] }
    root = subtract.partial(values: values)
    subtract_ten = root.partial(amount: 10)
    subtract_twenty = root.partial(amount: 20)
    values[0] = 200
    assert_equal [values.object_id, 190], subtract_ten.call(values: [500])
    assert_equal [values.object_id, 180], subtract_twenty.call
    refute values.frozen?
  end

  def test_partial_preserves_legacy_keyword_hash_forwarding
    keywords = ->(required:, **extras) { [required, extras] }
    legacy_hash = Hash.ruby2_keywords_hash({required: 10, extra: false})
    expected = keywords.call(*[legacy_hash])
    assert_equal expected, keywords.partial.call(*[legacy_hash])
    assert_equal expected, keywords.partial(*[legacy_hash]).call(required: 99)
  end

  def test_fully_bound_policy_changes_do_not_execute_during_configuration
    calls = 0
    subtract = ->(from:, amount:) { calls += 1; from - amount }
    ready = subtract.partial(amount: 10).kwurry(nil, []).call(from: 100).partial
    automatic = ready.kwurry
    deferred = automatic.kwurry(nil, [])
    assert_equal 0, calls
    assert_equal 90, automatic.call
    assert_equal 90, deferred.call
    assert_equal 2, calls
  end

  def test_positional_partial_forwards_only_the_executing_calls_block
    subtract = proc { |first, *middle, last, &transform| transform.call(first - last) }
    subtract_ten_from_100 = subtract.partial([100, 10]) { raise 'binding block ran' }
    assert_equal 180, subtract_ten_from_100.call { |difference| difference * 2 }
  end

  def test_partial_normal_calls_keep_ruby_positional_hash_conversion
    callable = ->(value) { value }
    assert_equal({value: 1}, callable.partial.call(value: 1))
    assert_equal({value: 2}, callable.partial.call({value: 2}))
  end

  def test_partial_rest_arguments_and_branches_accumulate_without_mutation
    callable = ->(first, *rest, subtract:) { [first - subtract, rest] }
    root = callable.partial(100)
    assert_equal [90, [2, 3]], root.partial(2).call(3, subtract: 10)
    assert_equal [75, [5]], root.partial(5).call(subtract: 25)
    assert_equal [99, []], root.call(subtract: 1)
  end

  def test_final_invocation_forwards_blocks
    callable = ->(from:, amount:, &transform) { transform.call(from - amount) }
    assert_equal 80, callable.partial(amount: 10).call(from: 50) { |n| n * 2 }
    assert_equal 80, callable.kwurry.(amount: 10).call(from: 50) { |n| n * 2 }
    assert_equal 80, callable.kwurry(nil, []).(amount: 10, from: 50).call { |n| n * 2 }
  end

  def test_partial_then_kwurry_uses_remaining_bindings_and_signature
    subtract_ten = ->(from:, amount:) { from - amount }.partial(amount: 10)
    assert_equal 40, subtract_ten.kwurry.(from: 50, amount: 99)
    assert_equal 90, subtract_ten.kwurry(nil, []).(from: 100).call
    assert_equal 5, ->(a, b, c = 0) { a - b + c }.partial(10).kwurry(2).(7).(2)
  end

  def test_kwurry_then_partial_switches_to_normal_invocation
    pending = calculate.kwurry(3, []).(100)
    specialized = pending.partial(10)
    assert_equal 90, specialized.call(operation: :-)
    assert_raises(ArgumentError) { calculate.kwurry.partial(100).call }
    assert_equal 90, specialized.kwurry(0, [:operation]).(operation: :-)
  end

  def test_threshold_validation_uses_remaining_positionals_after_specialization
    pending = calculate.partial(100)
    assert_raises(ArgumentError) { pending.kwurry(0) }
    assert_raises(ArgumentError) { pending.kwurry(3) }
    assert_equal 110, pending.kwurry(1).(10)
    assert_equal 115, pending.kwurry(2).(10).(5)
  end

  def test_bound_keywords_are_accepted_in_configuration_and_unknowns_still_fail
    pending = calculate.partial(operation: :-)
    assert_equal(-10, pending.kwurry(2, [:operation]).(10, 20))
    assert_raises(ArgumentError) { pending.kwurry(2, [:unknown]) }
    assert_raises(ArgumentError) { pending.kwurry.(10, 20, operation: :+, unknown: 1) }
  end

  def test_native_method_specialization_and_currying
    receiver = Object.new
    def receiver.subtract(from, amount:, offset: 0)
      from - amount + offset
    end
    callable = receiver.method(:subtract)
    assert_equal 90, callable.partial(amount: 10).call(100)
    assert_equal 90, callable.kwurry.(100).(amount: 10)
    assert callable.partial.lambda?
  end

  def test_optional_default_expressions_run_only_on_normal_invocation
    defaults = 0
    callable = ->(from, amount = (defaults += 1)) { from - amount }
    subtract_default = callable.partial(100)
    assert_equal 0, defaults
    assert_equal 99, subtract_default.call
    assert_equal 98, subtract_default.call
    assert_equal 2, defaults
  end

  def test_native_missing_argument_errors_are_not_replaced_by_wrapper_errors
    callable = ->(from, amount:) { from - amount }
    expected = assert_raises(ArgumentError) { callable.call(100) }
    actual = assert_raises(ArgumentError) { callable.partial(100).call }
    assert_equal expected.message, actual.message
    expected = assert_raises(ArgumentError) { callable.call(amount: 10) }
    actual = assert_raises(ArgumentError) { callable.partial(amount: 10).call }
    assert_equal expected.message, actual.message
  end

  def test_lenient_overbinding_remains_composable_with_kwurry
    callable = proc { |first, second| first - second }
    specialized = callable.partial(100, 10, :ignored)
    assert_equal 90, specialized.call
    assert_equal 90, specialized.kwurry.call
    assert_equal 90, specialized.kwurry(nil, []).call
    assert_raises(ArgumentError) { specialized.kwurry(1) }
  end

  def test_partial_required_nil_and_false_bindings_remain_permanent
    callable = ->(first:, second:) { [first, second] }
    specialized = callable.partial(first: false).partial(second: nil)
    assert_equal [false, nil], specialized.call(first: true, second: 1)
    assert_equal [false, nil], specialized.kwurry.call(first: true, second: 1)
  end
end
