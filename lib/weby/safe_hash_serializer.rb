# frozen_string_literal: true

require 'json'
require 'ripper'

module Weby
  # Safe serializer/deserializer for structured Hash columns (roles.permissions,
  # skins.variables, components.settings) that writes canonical JSON and reads
  # both JSON and legacy Ruby Hash literal strings without ever calling eval().
  class SafeHashSerializer
    class UnsafePayloadError < StandardError; end

    # Parse a JSON or legacy Ruby Hash string into a Ruby Hash without eval.
    # Returns {} for nil/blank strings. Raises UnsafePayloadError on any
    # non-literal or executable Ruby construct.
    def self.parse(raw, indifferent: false)
      return indifferent ? {}.with_indifferent_access : {} if raw.nil?

      if raw.is_a?(Hash)
        return indifferent ? raw.deep_dup.with_indifferent_access : stringify_top_keys(raw)
      end

      str = raw.to_s.strip
      return indifferent ? {}.with_indifferent_access : {} if str.empty?

      result = parse_json(str)
      result = parse_legacy_ruby_hash(str) if result.nil?

      raise UnsafePayloadError, 'Expected a Hash payload' unless result.is_a?(Hash)

      indifferent ? result.with_indifferent_access : stringify_top_keys(result)
    end

    # Serialize a Hash (or ActionController::Parameters) as canonical JSON.
    def self.dump(value)
      hash = normalize_for_dump(value)
      JSON.generate(hash)
    end

    # Returns true if the stored string is already valid JSON representing an object.
    def self.json_object?(raw)
      return false unless raw.is_a?(String)
      str = raw.strip
      return false if str.empty?

      parsed = JSON.parse(str)
      parsed.is_a?(Hash)
    rescue JSON::ParserError
      false
    end

    class << self
      private

      def parse_json(str)
        parsed = JSON.parse(str)
        parsed.is_a?(Hash) ? parsed : raise(UnsafePayloadError, 'JSON root must be an object')
      rescue JSON::ParserError
        nil
      end

      def parse_legacy_ruby_hash(str)
        sexp = Ripper.sexp(str)
        raise UnsafePayloadError, 'Malformed or unparseable hash string' if sexp.nil?
        raise UnsafePayloadError, 'Unexpected AST root' unless sexp[0] == :program

        stmts = sexp[1]
        raise UnsafePayloadError, 'Multiple statements are not allowed' unless stmts.is_a?(Array) && stmts.length == 1

        value = eval_ast_node(stmts.first)
        raise UnsafePayloadError, 'Root literal must be a Hash' unless value.is_a?(Hash)

        value
      end

      def eval_ast_node(node)
        raise UnsafePayloadError, 'Invalid AST node' unless node.is_a?(Array)

        case node[0]
        when :hash
          eval_hash(node[1])
        when :array
          eval_array(node[1])
        when :string_literal
          eval_string_literal(node[1])
        when :symbol_literal
          eval_symbol_literal(node[1])
        when :dyna_symbol
          eval_dyna_symbol(node[1])
        when :@int
          Integer(node[1], 10)
        when :@float
          Float(node[1])
        when :unary
          eval_unary(node[1], node[2])
        when :var_ref
          eval_var_ref(node[1])
        when :paren
          stmts = node[1]
          raise UnsafePayloadError, 'Invalid parenthesized literal' unless stmts.is_a?(Array) && stmts.length == 1

          eval_ast_node(stmts.first)
        else
          raise UnsafePayloadError, "Disallowed AST construct: #{node[0]}"
        end
      end

      def eval_hash(assoclist)
        return {} if assoclist.nil?
        raise UnsafePayloadError, 'Invalid hash body' unless assoclist.is_a?(Array) && assoclist[0] == :assoclist_from_args

        result = {}
        assoclist[1].each do |assoc|
          raise UnsafePayloadError, "Disallowed hash entry: #{assoc.inspect}" unless assoc.is_a?(Array) && assoc[0] == :assoc_new

          key = eval_hash_key(assoc[1])
          val = eval_ast_node(assoc[2])
          result[key] = val
        end
        result
      end

      def eval_hash_key(key_node)
        if key_node.is_a?(Array) && key_node[0] == :@label
          key_node[1].chomp(':').to_sym
        else
          eval_ast_node(key_node)
        end
      end

      def eval_array(elements)
        return [] if elements.nil?
        raise UnsafePayloadError, 'Invalid array body' unless elements.is_a?(Array)

        elements.map { |el| eval_ast_node(el) }
      end

      def eval_string_literal(content)
        raise UnsafePayloadError, 'Invalid string literal' unless content.is_a?(Array) && content[0] == :string_content

        parts = content[1..] || []
        parts.map do |part|
          if part.is_a?(Array) && part[0] == :@tstring_content
            unescape_ruby_string(part[1])
          else
            raise UnsafePayloadError, "Disallowed string interpolation or construct: #{part.inspect}"
          end
        end.join
      end

      def eval_symbol_literal(sym_node)
        raise UnsafePayloadError, 'Invalid symbol literal' unless sym_node.is_a?(Array) && sym_node[0] == :symbol

        token = sym_node[1]
        raise UnsafePayloadError, 'Invalid symbol token' unless token.is_a?(Array) && %i[@ident @const @op @kw @ivar @cvar @gvar].include?(token[0])

        token[1].to_sym
      end

      def eval_dyna_symbol(parts)
        raise UnsafePayloadError, 'Invalid dynamic symbol' unless parts.is_a?(Array)

        items = parts[0] == :string_content ? (parts[1..] || []) : parts
        str = items.map do |part|
          if part.is_a?(Array) && part[0] == :@tstring_content
            unescape_ruby_string(part[1])
          else
            raise UnsafePayloadError, "Disallowed interpolated symbol: #{part.inspect}"
          end
        end.join
        str.to_sym
      end

      def eval_unary(op, operand)
        val = eval_ast_node(operand)
        raise UnsafePayloadError, 'Unary operator only allowed on numbers' unless val.is_a?(Numeric)

        case op
        when :-@
          -val
        when :+@
          +val
        else
          raise UnsafePayloadError, "Disallowed unary operator: #{op}"
        end
      end

      def eval_var_ref(token)
        raise UnsafePayloadError, 'Invalid var_ref' unless token.is_a?(Array) && token[0] == :@kw

        case token[1]
        when 'true' then true
        when 'false' then false
        when 'nil' then nil
        else
          raise UnsafePayloadError, "Disallowed keyword: #{token[1]}"
        end
      end

      def unescape_ruby_string(str)
        # Ripper returns raw escape sequences as present in the Ruby literal.
        # Decode standard Ruby double/single-quoted escape sequences safely.
        str.gsub(/\\(?:([nrtbfae\\'"\/])|u([0-9a-fA-F]{4})|u\{([0-9a-fA-F\s]+)\}|x([0-9a-fA-F]{1,2})|([0-7]{1,3}))/) do
          if Regexp.last_match(1)
            case Regexp.last_match(1)
            when 'n' then "\n"
            when 'r' then "\r"
            when 't' then "\t"
            when 'b' then "\b"
            when 'f' then "\f"
            when 'a' then "\a"
            when 'e' then "\e"
            when '\\' then '\\'
            when '"' then '"'
            when "'" then "'"
            when '/' then '/'
            end
          elsif Regexp.last_match(2)
            [Regexp.last_match(2).to_i(16)].pack('U')
          elsif Regexp.last_match(3)
            Regexp.last_match(3).split.map { |cp| [cp.to_i(16)].pack('U') }.join
          elsif Regexp.last_match(4)
            Regexp.last_match(4).to_i(16).chr
          elsif Regexp.last_match(5)
            Regexp.last_match(5).to_i(8).chr
          end
        end
      end

      def stringify_top_keys(hash)
        hash.each_with_object({}) do |(k, v), acc|
          acc[k.to_s] = deep_stringify_keys(v)
        end
      end

      def deep_stringify_keys(obj)
        case obj
        when Hash
          obj.each_with_object({}) { |(k, v), acc| acc[k.to_s] = deep_stringify_keys(v) }
        when Array
          obj.map { |item| deep_stringify_keys(item) }
        else
          obj
        end
      end

      def normalize_for_dump(value)
        return {} if value.nil?

        if defined?(ActionController::Parameters) && value.is_a?(ActionController::Parameters)
          return deep_stringify_keys(value.to_unsafe_h)
        end

        return deep_stringify_keys(value) if value.is_a?(Hash)

        raise ArgumentError, "Expected Hash for serialization, got #{value.class}"
      end
    end
  end
end
