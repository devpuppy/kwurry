require "kwurry/version"

module Kwurry
  def kwurry(arity = nil, keywords = nil)
    signature = parameters
    required_keys = signature.select { |type, _| type == :keyreq }.map(&:last)
    allowed_keys = signature.select { |type, _| [:keyreq, :key].include?(type) }.map(&:last)
    keyrest = signature.any? { |type, _| type == :keyrest }
    rest = signature.any? { |type, _| type == :rest }
    # Proc#parameters loses the distinction between required/default positionals.
    # Native arity retains the minimum; required keywords count as ONE group.
    minimum = self.arity < 0 ? -self.arity - 1 : self.arity
    minimum -= 1 unless required_keys.empty?
    maximum = rest ? nil : signature.count { |type, _| [:req, :opt].include?(type) }

    arity = minimum if arity.nil?
    raise TypeError, "arity must be an Integer or nil" unless arity.is_a?(Integer)
    if arity < minimum || (maximum && arity > maximum)
      raise ArgumentError, "arity is outside the positional range"
    end
    unless keywords.nil? || (keywords.is_a?(Array) && keywords.all? { |key| key.is_a?(Symbol) })
      raise TypeError, "keywords must be an Array of Symbols or nil"
    end
    invalid = (keywords || []) - allowed_keys
    raise ArgumentError, "unknown keywords: #{invalid.inspect}" if !keyrest && !invalid.empty?
    deferred = keywords == []
    keys = (required_keys + (keywords || [])).uniq.freeze

    validate = ->(args, kwargs) {
      if maximum && args.length > maximum
        raise ArgumentError, "too many positional arguments (given #{args.length}, maximum #{maximum})"
      end
      invalid = kwargs.keys - allowed_keys
      raise ArgumentError, "unknown keywords: #{invalid.inspect}" if !keyrest && !invalid.empty?
      args.length >= arity && (keys - kwargs.keys).empty?
    }

    factory = nil
    factory = ->(applied_args, applied_kwargs) {
      ->(*args, **kwargs, &block) {
        all_args = applied_args + args
        all_kwargs = kwargs.merge(applied_kwargs) # First binding wins, including nil/false.
        ready = validate.(all_args, all_kwargs)
        if deferred && args.empty? && kwargs.empty?
          raise ArgumentError, "configured arguments are not yet bound" unless ready
          self.call(*all_args, **all_kwargs, &block)
        elsif !deferred && ready
          self.call(*all_args, **all_kwargs, &block)
        else
          factory.(all_args, all_kwargs)
        end
      }
    }
    factory.([], {})
  end

  refine Proc do
    define_method :kwurry, Kwurry.instance_method(:kwurry)
  end

  refine Method do
    define_method :kwurry, Kwurry.instance_method(:kwurry)
  end
end
