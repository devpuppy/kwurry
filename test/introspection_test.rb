require 'test_helper'

class IntrospectionTest < Minitest::Test
  using Kwurry

  def calculate
    ->(left, right, offset = 0, operation: nil, round: false) {
      result = left.public_send(operation || :+, right) + offset
      round ? result.round : result
    }
  end

  def test_remaining_keyword_names_kinds_and_order
    subtract = ->(from:, amount:) { from - amount }
    assert_equal [[:keyreq, :from]], subtract.partial(amount: 10).parameters
    assert_equal [[:keyreq, :amount]], subtract.partial(from: 100).parameters
    assert_equal [], subtract.partial(from: 100).partial(amount: 10).parameters
    assert_equal [[:keyreq, :from]], subtract.kwurry.(amount: 10).parameters
  end

  def test_remaining_positionals_optional_keywords_rest_and_block
    callable = ->(first, second, offset = 0, *rest, required:, optional: false, **extras, &block) {}
    specialized = callable.partial(1, required: nil, x: 2)
    assert_equal [[:req, :second], [:opt, :offset], [:rest, :rest], [:key, :optional], [:keyrest, :extras], [:block, :block]], specialized.parameters
    assert_equal [[:rest, :rest], [:keyrest, :extras], [:block, :block]], specialized.partial(2, 3, 4, optional: false).parameters
  end

  def test_arity_uses_one_required_keyword_group_and_optional_ruby_rules
    cases = [
      [->(a, b:, c:) {}, [1], {}, 1],
      [->(a, b:, c:) {}, [], {b: 1, c: 2}, 1],
      [->(a, b = 2) {}, [1], {}, -1],
      [->(a, b: 2) {}, [1], {}, -1],
      [->(a:, b: 2, **rest) {}, [], {}, 1],
      [->(a:, b: 2, **rest) {}, [], {a: 1}, -1],
      [proc { |a, b = 2| }, [1], {}, 0],
      [proc { |a, *rest, b:, c:| }, [1], {b: 2}, -2],
    ]
    cases.each do |callable, args, kwargs, expected|
      assert_equal expected, callable.partial(*args, **kwargs).arity
    end
  end

  def test_introspection_does_not_execute_or_expose_mutable_signature_state
    calls = 0
    callable = ->(from:, amount: 10) { calls += 1; from - amount }
    specialized = callable.partial(amount: 3)
    specialized.parameters.first.clear
    assert_equal [[:keyreq, :from]], specialized.parameters
    assert_equal 1, specialized.arity
    assert_equal 0, calls
    assert_equal 7, specialized.call(from: 10)
  end

  def test_post_required_positionals_execute_natively_with_honest_conservative_metadata
    callable = ->(optional = 1, last) { [optional, last] }
    specialized = callable.partial(10)
    assert_equal [1, 10], specialized.call
    assert_equal [10, 20], specialized.call(20)
    assert_equal [[:rest]], specialized.parameters
    assert_equal(-1, specialized.arity)
    assert_equal [], specialized.partial(20).parameters
    assert_raises(ArgumentError) { specialized.call(20, 30) }
  end

  def test_parameters_report_target_signature_not_deferred_invocation_trigger
    specialized = calculate.kwurry(3, []).(10, 20)
    assert_equal [[:opt, :offset], [:key, :operation], [:key, :round]], specialized.parameters
    assert_equal(-1, specialized.arity)
    assert_raises(ArgumentError) { specialized.call }
    assert_equal 35, specialized.(5).call
  end

  def test_signatures_match_independently_written_hardcoded_callables
    callable = ->(left, right = 10, amount:, round: false, **extras, &block) {}
    expected = ->(right = 10, round: false, **extras, &block) {}
    specialized = callable.partial(100, amount: 5)
    assert_equal expected.parameters, specialized.parameters
    assert_equal expected.arity, specialized.arity
    expected = ->(**extras, &block) {}
    specialized = specialized.partial(20, round: false)
    assert_equal expected.parameters, specialized.parameters
    assert_equal expected.arity, specialized.arity
    assert_equal [[:req, :left], [:opt, :right], [:keyreq, :amount], [:key, :round], [:keyrest, :extras], [:block, :block]], callable.parameters
  end

  def test_required_keyword_group_remains_one_until_all_names_are_bound
    callable = ->(first:, second:, third:) { [first, second, third] }
    specialized = callable.partial(first: nil)
    assert_equal 1, specialized.arity
    assert_equal 1, specialized.partial(second: false).arity
    ready = specialized.partial(second: false, third: 3)
    assert_equal 0, ready.arity
    assert_equal [], ready.parameters
    assert_equal [nil, false, 3], ready.call(first: 99)
  end

  def test_method_and_to_proc_signatures_have_named_remaining_parameters
    receiver = Object.new
    def receiver.subtract(from, amount:, offset: 0)
      from - amount + offset
    end
    [receiver.method(:subtract), receiver.method(:subtract).to_proc].each do |callable|
      specialized = callable.partial(amount: 10)
      assert_equal [[:req, :from], [:key, :offset]], specialized.parameters
      assert_equal(-2, specialized.arity)
      assert_equal [[:key, :offset]], specialized.partial(100).parameters
      assert_equal 90, specialized.kwurry.(100)
    end
  end

  def test_fixed_arity_c_method_uses_native_arity_without_inventing_names
    callable = 100.method(:between?)
    at_least_50 = callable.partial(50)
    assert_equal 1, at_least_50.arity
    assert_equal true, at_least_50.call(150)
    assert_raises(ArgumentError) { at_least_50.kwurry(2) }
    ready = at_least_50.partial(150)
    assert_equal [], ready.parameters
    assert_equal 0, ready.arity
    assert_equal true, ready.kwurry.call
  end

  def test_c_method_metadata_respects_native_api_changes_in_ruby_41
    callable = 'abc'.method(:tr)
    if callable.arity < 0
      # Ruby 4.1 adds tr(pairs), changing native metadata to [:rest], arity -1.
      translate_pairs = callable.partial({'a' => 'z'})
      assert_equal [[:rest]], translate_pairs.parameters
      assert_equal(-1, translate_pairs.arity)
      assert_equal 'zbc', translate_pairs.call
      assert_equal 'zbc', translate_pairs.kwurry.call
    else
      assert_equal 1, callable.partial('a').arity
      assert_equal [], callable.partial('a', 'z').parameters
    end
  end

  def test_rest_post_required_arguments_keep_native_execution_and_honest_metadata
    callable = ->(first, *middle, last) { [first, middle, last] }
    leading = callable.partial(1)
    assert_equal [[:rest, :middle], [:req, :last]], leading.parameters
    assert_equal(-2, leading.arity)
    variable = leading.partial(2)
    assert_equal [[:rest]], variable.parameters
    assert_equal(-1, variable.arity)
    assert_equal [1, [], 2], variable.call
    assert_equal [1, [2, 3], 4], variable.call(3, 4)
    ordinary = proc { |first, *middle, last| [first, middle, last] }.partial(1)
    assert_equal [[:rest, :middle], [:opt, :last]], ordinary.parameters
    assert_equal(-2, ordinary.arity)
    assert_equal [[:rest]], ordinary.partial(2).parameters
  end

  def test_plain_proc_default_parameter_names_are_not_guessed
    specialized = proc { |first = 1, last| [first, last] }.partial(10)
    assert_equal [[:rest]], specialized.parameters
    assert_equal 0, specialized.arity
    refute specialized.lambda?
    assert_equal [1, 10], specialized.call
    assert_equal [10, 20], specialized.call(20)
  end

  def test_optional_only_plain_proc_retains_unambiguous_remaining_names
    subtract = proc { |from = 100, amount = 10| from - amount }
    expected = proc { |amount = 10| 50 - amount }
    specialized = subtract.partial(50)
    assert_equal expected.parameters, specialized.parameters
    assert_equal expected.arity, specialized.arity
    assert_equal expected.call, specialized.call
    assert_equal expected.call(20), specialized.call(20)
  end

  def test_parameter_views_preserve_optional_before_required_ambiguity
    callable = ->(optional = 1, last) { [optional, last] }
    assert_parameter_views_preserve_ambiguity(callable, 10)
  end

  def test_parameter_views_preserve_rest_before_required_ambiguity
    callable = ->(first, *middle, last) { [first, middle, last] }
    assert_parameter_views_preserve_ambiguity(callable, 1, 2)
  end

  def test_keyword_rest_and_no_keywords_signatures_preserve_native_kinds
    callable = ->(from:, **options) { from - options.fetch(:amount) }
    specialized = callable.partial(amount: 10)
    assert_equal [[:keyreq, :from], [:keyrest, :options]], specialized.parameters
    assert_equal 1, specialized.arity
    assert_equal 40, specialized.call(from: 50, amount: 20)
    no_keywords = ->(value, **nil) { value }.partial(10)
    assert_equal [[:nokey]], no_keywords.parameters
    assert_equal 0, no_keywords.arity
    assert_raises(ArgumentError) { no_keywords.call(value: 20) }
  end

  def test_parameter_options_follow_the_runtime_native_proc_api
    callable = proc { |first, second| [first, second] }
    specialized = callable.partial(1)
    begin
      expected = callable.parameters(lambda: true).drop(1)
    rescue ArgumentError => error
      actual = assert_raises(ArgumentError) { specialized.parameters(lambda: true) }
      assert_equal error.message, actual.message
    else
      assert_equal expected, specialized.parameters(lambda: true)
    end
  end

  private

  def assert_parameter_views_preserve_ambiguity(callable, *bindings)
    specialized = callable.partial(*bindings)
    assert_equal [[:rest]], specialized.parameters
    begin
      callable.parameters(lambda: false)
    rescue ArgumentError => native_error
      actual = assert_raises(ArgumentError) { specialized.parameters(lambda: false) }
      assert_equal native_error.message, actual.message
    else
      [true, false].each do |view|
        assert_equal [[:rest]], specialized.parameters(lambda: view)
      end
    end
  end
end
