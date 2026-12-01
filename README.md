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
class MyClass
  using Kwurry
  ...
end
```

Now let's curry a kwargs lambda with `kwurry`:

```ruby
mult = ->(multiplier:, multiplicand:) { multiplier * multiplicand }
mult_100 = mult.kwurry.(multiplicand: 100)
mult_100.(multiplier: 5)
```

### Previously bound keywords

Partial application specializes the callable: the first supplied value for a
keyword is retained. Subsequent attempts to bind the same keyword are silently
ignored, including keywords accepted through `**options`.

```ruby
mult_100.(multiplier: 5, multiplicand: 200) # => 500
```

New, undeclared keywords still raise `ArgumentError` unless the original
callable accepts arbitrary keywords through a keyword rest parameter.
Optional keywords are only bound when explicitly supplied; otherwise their
defaults apply when the callable executes.

This changes the previous last-binding-wins behavior.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake test` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and tags, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/devpuppy/kwurry. This project is intended to be a safe, welcoming space for collaboration, and contributors are expected to adhere to the [Contributor Covenant](http://contributor-covenant.org) code of conduct.


## License

The gem is available as open source under the terms of the [MIT License](http://opensource.org/licenses/MIT).

