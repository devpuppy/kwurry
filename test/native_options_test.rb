require 'test_helper'
require 'json'
require 'tempfile'

class NativeOptionsTest < Minitest::Test
  using Kwurry

  def test_json_options_follow_the_runtime_signature
    [JSON.method(:parse), JSON.method(:parse).to_proc].each do |parser|
      if parser.parameters.any? { |type, name| type == :keyrest || ([:key, :keyreq].include?(type) && name == :symbolize_names) }
        assert_equal({a: 1}, parser.kwurry.(symbolize_names: true).('{"a":1}'))
        assert_equal({a: 1}, parser.partial(symbolize_names: true).call('{"a":1}'))
      else
        assert_raises(ArgumentError) { parser.kwurry.(symbolize_names: true) }
        assert_raises(ArgumentError) { parser.partial(symbolize_names: true) }
      end
    end
  end

  def test_explicit_keyword_wrapper_specializes_native_file_reader
    reader = ->(path, **options) { File.read(path, **options) }
    Tempfile.create('kwurry') do |file|
      file.binmode
      file.write("hello\n")
      file.flush
      expected = File.read(file.path, mode: 'rb')
      assert_equal expected, reader.kwurry.(mode: 'rb').(file.path)
      partial = reader.partial(mode: 'rb')
      assert_equal expected, partial.call(file.path)
      assert_equal Encoding::BINARY, partial.call(file.path).encoding
    end
  end
end
