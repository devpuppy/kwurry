require "kwurry/version"

module Kwurry
  def kwurry(arity = nil, keywords = nil)
    Kwurry.specialize(self).kwurry(arity, keywords)
  end

  def partial(*args, **kwargs)
    Kwurry.specialize(self).partial(*args, **kwargs)
  end

  # Internal closure factory. Every branch retains the original callable rather
  # than interpreting another wrapper's generic Ruby implementation signature.
  def self.specialize(callable)
    parameters = callable.parameters
    strict = callable.to_proc.lambda?
    positional = parameters.select { |type, _| [:req, :opt, :rest].include?(type) }
    required_keys = parameters.select { |type, _| type == :keyreq }.map(&:last)
    allowed_keys = parameters.select { |type, _| [:keyreq, :key].include?(type) }.map(&:last)
    keyrest = parameters.any? { |type, _| type == :keyrest }
    rest = positional.any? { |type, _| type == :rest }
    minimum = callable.arity < 0 ? -callable.arity - 1 : callable.arity
    minimum -= 1 unless required_keys.empty? # Ruby counts required keywords as one group.
    # Some C Methods expose only :rest metadata despite having fixed arity.
    rest = false if strict && callable.arity >= 0
    maximum = strict && callable.arity >= 0 ? minimum : (rest ? nil : positional.length)

    validate = ->(args, kwargs, curry, bound_count = 0) {
      # A lenient Proc may already have ignored surplus bindings via .partial.
      # Currying that specialization must not reject its captured prefix.
      limit = maximum && [maximum, bound_count].max
      if limit && args.length > limit && (strict || curry)
        raise ArgumentError, "too many positional arguments (given #{args.length}, maximum #{maximum})"
      end
      invalid = kwargs.keys - allowed_keys
      raise ArgumentError, "unknown keywords: #{invalid.inspect}" if !keyrest && !invalid.empty?
    }

    configure = ->(args, arity, keywords) {
      remaining = [minimum - args.length, 0].max
      arity = remaining if arity.nil?
      raise TypeError, "arity must be an Integer or nil" unless arity.is_a?(Integer)
      if arity < remaining || (maximum && arity > [maximum - args.length, 0].max)
        raise ArgumentError, "arity is outside the remaining positional range"
      end
      unless keywords.nil? || (keywords.is_a?(Array) && keywords.all? { |key| key.is_a?(Symbol) })
        raise TypeError, "keywords must be an Array of Symbols or nil"
      end
      invalid = (keywords || []) - allowed_keys
      raise ArgumentError, "unknown keywords: #{invalid.inspect}" if !keyrest && !invalid.empty?
      [args.length + arity, (required_keys + (keywords || [])).uniq.freeze, keywords == []].freeze
    }

    remaining_parameters = ->(args, kwargs, declared = parameters) {
      # With post-required or lenient Proc defaults, a prefix's assignment to
      # formal names can change when more arguments arrive. Do not invent names
      # or a fixed signature for that variable positional tail.
      positions = declared.select { |type, _| [:req, :opt, :rest].include?(type) }
      leading = positions.take_while { |type, _| type == :req }.length
      post_required = positions.drop(leading).any? { |type, _| type == :req }
      proc_defaults = !strict && minimum < positions.count { |type, _| type != :rest }
      before_rest = positions.take_while { |type, _| type != :rest }.length
      proc_post = !strict && rest && positions.length > before_rest + 1 && args.length > before_rest
      ambiguous = !args.empty? && (maximum.nil? || args.length < maximum) &&
        ((post_required && args.length > leading) || proc_defaults || proc_post)
      consumed = args.length
      remaining = declared.each_with_object([]) do |parameter, result|
        type, name = parameter
        if [:req, :opt].include?(type)
          if consumed > 0
            consumed -= 1
          else
            result << parameter
          end
        elsif [:keyreq, :key].include?(type)
          result << parameter unless kwargs.key?(name)
        else
          result << parameter unless type == :rest && !rest && args.length >= maximum
        end
      end
      if ambiguous
        remaining = [[:rest]] + remaining.reject { |type, _| [:req, :opt, :rest].include?(type) }
      end
      remaining
    }

    factory = nil
    factory = ->(applied_args, applied_kwargs, mode, policy = nil) {
      applied_args = applied_args.freeze
      applied_kwargs = applied_kwargs.freeze
      signature = remaining_parameters.(applied_args, applied_kwargs)
      required = [minimum - applied_args.length, 0].max
      keys_required = signature.any? { |type, _| type == :keyreq }
      required += 1 if keys_required
      variable = rest || (strict && ((maximum && maximum - applied_args.length > [minimum - applied_args.length, 0].max) ||
        (!keys_required && signature.any? { |type, _| [:key, :keyrest].include?(type) })))
      remaining_arity = variable ? -required - 1 : required

      invoke = ->(args, kwargs, block) {
        all_args = applied_args + args
        all_kwargs = kwargs.merge(applied_kwargs) # First binding wins, including nil/false.
        if mode == :partial
          # The original owns invocation semantics: strict lambdas/Methods,
          # lenient Procs, array destructuring, keyword/hash conversion and blocks.
          callable.call(*all_args, **all_kwargs, &block)
        else
          validate.(all_args, all_kwargs, true, applied_args.length)
          threshold, keys, deferred = policy
          ready = all_args.length >= threshold && (keys - all_kwargs.keys).empty?
          if deferred && args.empty? && kwargs.empty?
            raise ArgumentError, "configured arguments are not yet bound" unless ready
            callable.call(*all_args, **all_kwargs, &block)
          elsif !deferred && ready
            callable.call(*all_args, **all_kwargs, &block)
          else
            factory.(all_args, all_kwargs, mode, policy)
          end
        end
      }
      wrapper = if strict || mode == :kwurry
        ->(*args, **kwargs, &block) { invoke.(args, kwargs, block) }
      else
        proc { |*args, **kwargs, &block| invoke.(args, kwargs, block) }
      end
      wrapper.define_singleton_method(:parameters) do |**options|
        declared = options.empty? ? parameters : callable.to_proc.parameters(**options)
        remaining_parameters.(applied_args, applied_kwargs, declared).map(&:dup)
      end
      wrapper.define_singleton_method(:arity) { remaining_arity }
      wrapper.define_singleton_method(:partial) do |*args, **kwargs|
        all_args, all_kwargs = applied_args + args, kwargs.merge(applied_kwargs)
        validate.(all_args, all_kwargs, false)
        factory.(all_args, all_kwargs, :partial)
      end
      wrapper.define_singleton_method(:kwurry) do |arity = nil, keywords = nil|
        validate.(applied_args, applied_kwargs, false)
        factory.(applied_args, applied_kwargs, :kwurry, configure.(applied_args, arity, keywords))
      end
      wrapper
    }
    factory.([], {}, :partial)
  end

  refine Proc do
    define_method :kwurry, Kwurry.instance_method(:kwurry)
    define_method :partial, Kwurry.instance_method(:partial)
  end

  refine Method do
    define_method :kwurry, Kwurry.instance_method(:kwurry)
    define_method :partial, Kwurry.instance_method(:partial)
  end
end
