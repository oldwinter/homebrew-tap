# frozen_string_literal: true

# Shared Ruby stdlib Ripper AST helpers for tap security validators and tests.
# Compatible with Ruby 2.6 (macOS system Ruby), 3.x, and 4.x.

require "ripper"

module TapAST
  module_function

  def parse(source)
    Ripper.sexp(source)
  end

  def extract_string(node, vars = {})
    return nil unless node.is_a?(Array)

    case node[0]
    when :string_literal
      extract_string(node[1], vars)
    when :string_content
      parts = node[1..].map { |child| extract_string_part(child, vars) }
      return nil if parts.any?(&:nil?)

      parts.join
    when :@tstring_content
      node[1]
    end
  end

  def extract_string_part(node, vars)
    return nil unless node.is_a?(Array)

    case node[0]
    when :@tstring_content
      node[1]
    when :string_embexpr
      stmts = node[1]
      if stmts.is_a?(Array) && stmts.length == 1
        expr = stmts[0]
        if expr.is_a?(Array) && expr[0] == :vcall && expr[1].is_a?(Array) && expr[1][0] == :@ident
          var_name = expr[1][1]
          return vars[var_name] if vars.key?(var_name)
        end
      end
      "\#{...}"
    end
  end

  def extract_symbol(node)
    return nil unless node.is_a?(Array)

    case node[0]
    when :symbol_literal
      extract_symbol(node[1])
    when :symbol
      tok = node[1]
      tok.is_a?(Array) ? tok[1] : nil
    when :@label
      node[1].chomp(":")
    end
  end

  def extract_arg_list(args_node)
    return [] unless args_node.is_a?(Array)

    case args_node[0]
    when :args_add_block
      args = args_node[1]
      args.is_a?(Array) ? args : []
    when :arg_paren
      extract_arg_list(args_node[1])
    else
      []
    end
  end

  def extract_hash_pairs(node)
    return [] unless node.is_a?(Array)

    case node[0]
    when :bare_assoc_hash
      pairs_from_assoc_list(node[1])
    when :hash
      assoc = node[1]
      assoc.is_a?(Array) && assoc[0] == :assoclist_from_args ? pairs_from_assoc_list(assoc[1]) : []
    else
      []
    end
  end

  def pairs_from_assoc_list(list)
    return [] unless list.is_a?(Array)

    list.map do |item|
      next unless item.is_a?(Array) && item[0] == :assoc_new

      key = extract_symbol(item[1]) || extract_string(item[1])
      [key, item[2]]
    end.compact
  end

  def extract_array_strings(node, vars = {})
    return [] unless node.is_a?(Array)

    if node[0] == :array
      items = node[1]
      return [] unless items.is_a?(Array)

      items.map { |el| extract_string(el, vars) }.compact
    else
      str = extract_string(node, vars)
      str ? [str] : []
    end
  end

  def node_line(node)
    return nil unless node.is_a?(Array)

    if node[0].is_a?(Symbol) && node[0].to_s.start_with?("@") && node[2].is_a?(Array)
      return node[2][0]
    end
    node.each do |child|
      line = node_line(child)
      return line if line
    end
    nil
  end

  def extract_const_name(node)
    return nil unless node.is_a?(Array)

    case node[0]
    when :const_ref, :var_ref
      node[1].is_a?(Array) ? node[1][1] : nil
    when :const_path_ref
      left = extract_const_name(node[1])
      right = node[2].is_a?(Array) ? node[2][1] : nil
      [left, right].compact.join("::")
    when :top_const_ref
      node[1].is_a?(Array) ? "::#{node[1][1]}" : nil
    end
  end

  def call_name_and_args(node)
    return nil unless node.is_a?(Array)

    case node[0]
    when :command
      ident = node[1]
      return nil unless ident.is_a?(Array) && ident[0] == :@ident

      [ident[1], extract_arg_list(node[2]), node_line(ident)]
    when :method_add_arg
      inner = node[1]
      if inner.is_a?(Array) && inner[0] == :fcall && inner[1].is_a?(Array)
        [inner[1][1], extract_arg_list(node[2]), node_line(inner[1])]
      elsif inner.is_a?(Array) && inner[0] == :call && inner[3].is_a?(Array) && inner[3][0] == :@ident
        receiver = extract_const_name(inner[1])
        full = receiver ? "#{receiver}.#{inner[3][1]}" : inner[3][1]
        [full, extract_arg_list(node[2]), node_line(inner[3])]
      end
    when :command_call
      receiver = extract_const_name(node[1])
      method_tok = node[3]
      return nil unless method_tok.is_a?(Array) && method_tok[0] == :@ident

      full = receiver ? "#{receiver}.#{method_tok[1]}" : method_tok[1]
      [full, extract_arg_list(node[4]), node_line(method_tok)]
    when :call
      method_tok = node[3]
      return nil unless method_tok.is_a?(Array) && method_tok[0] == :@ident

      receiver = extract_const_name(node[1])
      full = receiver ? "#{receiver}.#{method_tok[1]}" : method_tok[1]
      [full, [], node_line(method_tok)]
    end
  end

  def call_receiver_node(call_node)
    return nil unless call_node.is_a?(Array)

    case call_node[0]
    when :method_add_arg
      inner = call_node[1]
      inner.is_a?(Array) && inner[0] == :call ? inner[1] : nil
    when :command_call, :call
      call_node[1]
    end
  end

  def collect_strings(node, out = [], vars = {})
    return out unless node.is_a?(Array)

    if node[0] == :string_literal
      str = extract_string(node, vars)
      out << str if str
    else
      node.each { |child| collect_strings(child, out, vars) if child.is_a?(Array) }
    end
    out
  end

  def collect_identifiers(node, out = [])
    return out unless node.is_a?(Array)

    if node[0] == :@ident || node[0] == :@const
      out << node[1]
    else
      node.each { |child| collect_identifiers(child, out) if child.is_a?(Array) }
    end
    out
  end
end
