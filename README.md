# Kwurry

Add `Proc#kwurry` to curry kwargs

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'kwurry'
```

And then execute:

    $ bundle

Or install it yourself as:

    $ gem install kwurry

## Usage

```ruby
require 'kwurry/proc'
```

Or, to use it more cautiously as a refinement:

```ruby
require 'kwurry'

class MyClass
  using Kwurry
  ...
end
```

Use `require 'kwurry/method'` to extend `Method` globally instead.
The refinement supports both `Proc` and `Method` without global installation.
Native Ruby `.curry` is unchanged.

Now let's curry a kwargs lambda with `kwurry`:

```ruby
subtract = ->(from:, amount:) { from - amount }

subtract_ten = subtract.kwurry.(amount: 10)
subtract_ten.(from: 50) # => 40

subtract_from_100 = subtract.kwurry.(from: 100)
subtract_from_100.(amount: 25) # => 75
```

### Previously bound keywords

Partial application specializes the callable: the first supplied value for a
keyword is retained. Subsequent attempts to bind the same keyword are silently
ignored, including keywords accepted through `**options`.

```ruby
subtract_ten.(from: 50, amount: 20) # => 40
subtract_from_100.(amount: 25, from: 200) # => 75
```

New, undeclared keywords still raise `ArgumentError` unless the original
callable accepts arbitrary keywords through a keyword rest parameter.
Optional keywords are only bound when explicitly supplied; otherwise their
defaults apply when the callable executes.

This changes the previous last-binding-wins behavior.

### Configurable currying and deferred invocation

`kwurry(arity = nil, keywords = nil)` counts positional arguments separately
from keywords. With no configuration it still invokes as soon as all original
required arguments are bound; omitted optional arguments keep their defaults.

```ruby
calculate = ->(left, right, offset = 0, operation: nil, round: false) {
  result = left.public_send(operation || :+, right) + offset
  round ? result.round : result
}

choose_operation = calculate.kwurry(2, [:operation]).(10, 20)
choose_operation.(operation: :-) # => -10

# Promote the optional offset into the positional invocation threshold.
include_offset = calculate.kwurry(3).(10, 20)
include_offset.(5) # => 35

# An explicit empty keyword list selects deferred invocation.
subtract_twenty_from_ten = calculate.kwurry(nil, []).(10, 20).(operation: :-)
subtract_twenty_from_ten.call # => -10
```

In deferred mode every nonempty call returns another callable, even when ready.
Only an empty `.call` or `.()` executes. Premature execution raises `ArgumentError`;
unknown keywords and excess positional arguments also fail before execution.
Branches can be reused, and the first keyword binding still wins. A block supplied
on the executing call is forwarded; intermediate blocks are not accumulated.

`nil` infers the positional minimum. An explicit threshold must be an Integer
between the original minimum and finite maximum, or at least the minimum when
there is a positional rest parameter. Negative/sentinel arities are unsupported.
A nonempty Array of Symbols supplements the original required keywords; it never
replaces them. Names must be declared unless the callable accepts `**options`.
Repeated names are harmless, and explicit `nil`/`false` values count as bindings.
An omitted or `nil` keyword list is automatic; `[]` is deliberately different.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake test` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and tags, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/devpuppy/kwurry. This project is intended to be a safe, welcoming space for collaboration, and contributors are expected to adhere to the [Contributor Covenant](http://contributor-covenant.org) code of conduct.


## License

The gem is available as open source under the terms of the [MIT License](http://opensource.org/licenses/MIT).

