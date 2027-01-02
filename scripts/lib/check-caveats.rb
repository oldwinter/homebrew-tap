# frozen_string_literal: true

# Shared Ripper AST caveats & conflicts checker for Formula and Cask tests.
# Uses scripts/lib/tap-ast.rb; compatible with Ruby 2.6, 3.x, and 4.x stdlib.

require "optparse"
require "pathname"
require File.expand_path("tap-ast", Pathname(__FILE__).realpath.dirname)

def has_conflict_key?(node, forbidden_key)
  return false unless node.is_a?(Array)

  info = TapAST.call_name_and_args(node)
  if info && info[0] == "conflicts_with"
    return true if info[1].any? { |arg| TapAST.extract_hash_pairs(arg).any? { |k, _v| k == forbidden_key } }
  end
  node.any? { |c| c.is_a?(Array) && has_conflict_key?(c, forbidden_key) }
end

def find_formula_caveats(node, out = [])
  return out unless node.is_a?(Array)

  if node[0] == :def && node[1].is_a?(Array) && node[1][1] == "caveats"
    TapAST.collect_strings(node[3], out)
  end
  node.each { |c| find_formula_caveats(c, out) if c.is_a?(Array) }
  out
end

def find_cask_caveats(node, out = [])
  return out unless node.is_a?(Array)

  if node[0] == :method_add_block
    info = TapAST.call_name_and_args(node[1])
    if info && info[0] == "caveats"
      TapAST.collect_strings(node[2], out)
      return out
    end
  end

  info = TapAST.call_name_and_args(node)
  if info && info[0] == "caveats"
    info[1].each do |arg|
      str = TapAST.extract_string(arg)
      out << str if str
    end
  end

  node.each { |c| find_cask_caveats(c, out) if c.is_a?(Array) }
  out
end

mode = nil
file = nil
forbid_conflicts = []
required_substrings = []
forbidden_substrings = []

parser = OptionParser.new do |opts|
  opts.on("--mode MODE") { |v| mode = v }
  opts.on("--file PATH") { |v| file = v }
  opts.on("--forbid-conflict KEY") { |v| forbid_conflicts << v }
  opts.on("--require TEXT") { |v| required_substrings << v }
  opts.on("--forbid TEXT") { |v| forbidden_substrings << v }
end

begin
  parser.parse!(ARGV)
rescue OptionParser::ParseError
  exit 2
end

exit 2 unless %w[formula cask].include?(mode) && file && File.file?(file)

sexp = TapAST.parse(File.read(file, encoding: "UTF-8"))
exit 1 if sexp.nil? || forbid_conflicts.any? { |key| has_conflict_key?(sexp, key) }

text = (mode == "formula" ? find_formula_caveats(sexp) : find_cask_caveats(sexp)).join("\n")
ok = required_substrings.all? { |needle| text.include?(needle) } &&
     forbidden_substrings.none? { |needle| text.include?(needle) }
exit(ok ? 0 : 1)
