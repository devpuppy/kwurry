# Run from outside the checkout, without -Ilib or Bundler, after gem install.
require 'kwurry/proc'
require 'kwurry/method'
require 'rubygems/package'

spec = Gem.loaded_specs.fetch('kwurry')
raise 'wrong installed version' unless spec.version.to_s == '0.4.1'
loaded = $LOADED_FEATURES.find { |path| path.end_with?('/kwurry.rb') }
raise 'loaded checkout instead of installed gem' unless loaded.start_with?(spec.full_gem_path + '/')
subtract = ->(from:, amount:) { from - amount }
raise 'first binding' unless subtract.kwurry.(amount: 10).(from: 50, amount: 20) == 40
partial = subtract.partial(amount: 10)
raise 'partial signature' unless partial.parameters == [[:keyreq, :from]] && partial.arity == 1
raise 'partial execution' unless partial.call(from: 50) == 40
raise 'deferred execution' unless subtract.kwurry(nil, []).(amount: 10).(from: 50).call == 40
raise 'Method extension' unless 100.method(:between?).partial(50).call(150)
puts "Installed #{spec.full_name} smoke checks passed on #{RUBY_DESCRIPTION}"
