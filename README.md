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

## Upgrading to 0.4.0

**Breaking change: the first keyword binding now wins.** Earlier versions let a
later call replace an already-bound keyword. In 0.4.0, later bindings of that
keyword are silently ignored, including optional keywords and keys accepted by
`**options`. Explicit `nil` and `false` values are bindings too.

```ruby
subtract = ->(from:, amount:) { from - amount }
subtract_ten = subtract.kwurry.(amount: 10)

subtract_ten.(from: 50, amount: 20)
# Earlier versions: 30
# 0.4.0:           40
```

If your code relied on overriding a bound keyword, create a new specialization
from the original callable with the desired value:

```ruby
subtract_twenty = subtract.kwurry.(amount: 20)
subtract_twenty.(from: 50) # => 30
```

**New: explicit partial application.** Procs and Methods now support
`.partial(*args, **kwargs)`. It always returns a Proc without executing the
original, even when all arguments are bound. Call the returned Proc to execute,
or use `.partial` again to bind more arguments. The same first-binding-wins rule
applies.

```ruby
ready = subtract.partial(from: 50, amount: 10) # Returns a Proc.
ready.call                                   # => 40

subtract.kwurry.(from: 50, amount: 10)         # => 40 immediately
```

Use `.partial` when you want to bind now and execute on a normal call later.
Keep using `.kwurry` to accumulate arguments until its invocation threshold is
met. See [Explicit partial application](#explicit-partial-application) and
[Configurable currying and deferred invocation](#configurable-currying-and-deferred-invocation)
for the full behavior.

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

### Explicit partial application

`.partial(*args, **kwargs)` always returns a native Proc. Binding never invokes the
original, even when every argument is supplied. A normal call executes; missing
arguments follow the original callable's Ruby semantics instead of currying.
Use `.partial` again to bind more arguments.

```ruby
subtract = ->(from:, amount:) { from - amount }

subtract_ten = subtract.partial(amount: 10)
subtract_ten.call(from: 50) # => 40
subtract_ten_from_50 = subtract_ten.partial(from: 50)
subtract_ten_from_50.call # => 40

subtract_from_100 = subtract.partial(from: 100)
subtract_from_100.call(amount: 25) # => 75
subtract_ten.call(from: 50, amount: 20) # => 40: first binding wins

subtract_ten.kwurry.(from: 100) # => 90
subtract_ten.kwurry(nil, []).(from: 100).call # => 90
```

#### Choosing between `.partial` and `.kwurry`

**`.partial` separates binding from execution; `.kwurry` combines them.**

- `.partial`: bind arguments and return a callable. A normal `.call` executes
  it; use `.partial` again to bind more arguments without executing.
- `.kwurry`: accumulate arguments until ready, then execute. In automatic mode,
  each call either returns another callable or produces the result.

```ruby
subtract = ->(from:, amount:) { from - amount }

partial = subtract.partial(amount: 10)
partial.partial(from: 50) # => another Proc
partial.call(from: 50)    # => 40

curried = subtract.kwurry.(amount: 10)
curried.call(from: 50)    # => 40, because it is now ready
```

When required arguments are missing, a normal call to a partial attempts
execution and follows Ruby's usual argument rules. For this lambda,
`partial.call` raises `ArgumentError`; `curried.call` returns another callable
and keeps waiting. Both preserve the first value bound to each keyword.

Deferred `.kwurry(nil, [])` is an explicit alternative: nonempty calls keep
binding, and an empty call executes once ready. See
[Configurable currying and deferred invocation](#configurable-currying-and-deferred-invocation).

Positionals append in order; keyword bindings can arrive independently. Defaults
are evaluated by the original only at invocation. Lambdas and Methods retain
strict calls; ordinary Procs retain leniency and native array destructuring.
The final call forwards its block and preserves Ruby's keyword/positional-hash
rules. Explicit `.partial` bindings validate declared keywords (or accept arbitrary
ones with `**options`) and reject too many positionals for strict callables.
Later calls still accept already-bound keywords but silently keep the first value.
New invalid keywords are never hidden by duplicates.

Empty keyword hashes are treated as omitted keywords, including an explicit
`**{}`. Ruby distinguishes these call forms for some ordinary Procs; partial
and curried calls normalize both to positional-only invocation.

Partial and curried results own their `.partial`/`.kwurry` operations, so chains
work even when only refinements or the Method extension are installed. Switching
mode keeps bindings but chooses a new invocation policy: `.partial` selects normal
Ruby execution; `.kwurry` infers readiness from the original remaining arguments,
or uses the new configuration. It does not retain an earlier deferred flag or
optional-argument promotion. Branches never mutate another branch's bindings;
values themselves remain ordinary Ruby references, as in a captured closure.

### Inspecting the remaining callable

Returned Procs expose the remaining target signature through `.parameters` and
`.arity`, without executing the body or evaluating defaults:

```ruby
subtract = ->(from:, amount:) { from - amount }
subtract_ten = subtract.partial(amount: 10)
subtract_ten.parameters # => [[:keyreq, :from]]
subtract_ten.arity      # => 1

subtract_ten_from_50 = subtract_ten.partial(from: 50)
subtract_ten_from_50.parameters # => []
subtract_ten_from_50.arity      # => 0
subtract_ten_from_50.call       # => 40

subtract_from_100 = subtract.kwurry.(from: 100)
subtract_from_100.parameters # => [[:keyreq, :amount]]
subtract_from_100.(amount: 25) # => 75
```

Binding removes known positional slots and declared keyword names, preserving
remaining names, kinds and order, optional arguments, keyword-rest, positional
rest and blocks. Required keywords count as **one** group in Ruby arity. Lambda
optional/variable signatures use Ruby's negative `-(minimum + 1)` convention;
ordinary Proc arity retains its native treatment of defaults. A specialized
Ruby-defined Method returns a Proc with its remaining named signature. Native
fixed-arity C Methods use their arity even when their parameter names are opaque.

Introspection has deliberate boundaries:

- Metadata describes the **original target's remaining signature**, not the
  accumulation wrapper's readiness or the configured threshold. Promoting an
  optional argument does not change its declaration to required. Deferred mode
  still needs an empty execution call even when this metadata shows required
  parameters, and an optional original argument can be required by configuration.
- Bound keyword names disappear from `.parameters`, but duplicate bindings are
  still accepted and ignored under first-binding-wins. `**options` stays visible
  even after individual keys are bound.
- Prefix binding can move between formal slots when optional or rest arguments
  precede trailing required arguments. For example, `->(optional = 1, last) {...}`
  partially bound to `10` receives `[1, 10]` on an empty call and `[10, 20]` when
  later called with `20`. Such ambiguous positional tails are reported as
  `[[:rest]]`, with keyword/block metadata retained; exact names/default positions
  cannot be expressed by one fixed Ruby signature. On ordinary Procs, native
  parameter metadata also hides default positions, so affected tails are reported
  conservatively. `.arity` still reports the remaining native minimum/variability;
  original strict limits are enforced on invocation, even when `:rest` is shown.
- Native C Methods may not expose names or full optional-argument information.
  Kwurry cannot reconstruct information Ruby does not provide. Parameter options
  such as `lambda: true` are forwarded to the original's Proc view on runtimes
  that support them; Ruby 3.1 rejects them just as its native API does.
  Native APIs can also change between releases: Ruby 4.1 adds `String#tr(pairs)`,
  so that Method now reports variable arity. Kwurry follows the runtime metadata
  rather than assuming the older fixed-arity API.
- These are singleton metadata methods on native Procs, not generated executable
  signatures. `method(:call).parameters`, `source_location`, `binding`, and native
  `.curry` still see the wrapper's Ruby implementation. Use `.kwurry` for further
  currying of specializations; it reads captured original metadata, not a generic
  wrapper signature. No native `.curry` method is replaced.
- `.partial.lambda?` matches the original Proc or Method's Proc view. `.kwurry`
  results remain lambdas, including when their target is an ordinary Proc, as in
  earlier Kwurry versions. Their reported target parameter kinds therefore need
  not describe the wrapper's accumulation mechanics.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake test` to run the tests. CI runs the full suite on stable Ruby 3.1, 3.2, 3.3, 3.4, 4.0 and 4.1 (pinned to 4.1.0). The Ruby 4.1 job rejects preview, release-candidate and development builds. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`.

For a manual release, finalize the version in `lib/kwurry/version.rb` and the
changelog, then run:

```sh
bundle install
bundle exec rake test
gem build kwurry.gemspec --output kwurry-0.4.1.gem
gem install --local kwurry-0.4.1.gem --no-document
(cd / && ruby /absolute/path/to/kwurry/test/package_smoke.rb)
```

After reviewing the package, publish it explicitly with
`gem push kwurry-0.4.1.gem`, then create and push the matching `v0.4.1` tag at the
commit used for the build. Do not move an existing release tag. Commits and tags
do not publish a gem automatically. `bundle exec rake release` also publishes
the gem and pushes tags; use the explicit steps above for manual control.


## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/devpuppy/kwurry. This project is intended to be a safe, welcoming space for collaboration, and contributors are expected to adhere to the [Contributor Covenant](http://contributor-covenant.org) code of conduct.


## License

The gem is available as open source under the terms of the [MIT License](http://opensource.org/licenses/MIT).

