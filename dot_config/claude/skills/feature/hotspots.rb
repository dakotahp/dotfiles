#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "open3"
require "tmpdir"

GRADES = ["A", "B", "C", "D", "E", "F"].freeze
COST_RISE = 1.0
COMPLEXITY = ["HighComplexity", "VeryHighComplexity"].freeze
SKIP = %r{(\A|/)(test|spec|db)/}

def git(*args)
  out, status = Open3.capture2("git", *args)
  abort("git #{args.join(' ')} failed") unless status.success?
  out
end

def changed_files(merge_base)
  git("diff", "--name-status", "-M", merge_base, "HEAD", "--", "*.rb", "*.rake").lines.filter_map do |line|
    status, *paths = line.chomp.split("\t")
    next if status.start_with?("D")

    head = paths.last
    next if head.match?(SKIP)

    base = paths.first unless status == "A"
    { head:, base: }
  end
end

def export(ref, paths, dir)
  return nil if paths.empty?

  Open3.pipeline(["git", "archive", ref, "--", *paths], ["tar", "-x", "-C", dir])
end

def analyse(dir, paths, gemfile)
  return {} if paths.empty?

  report = File.join(dir, ".rubycritic")
  env = { "BUNDLE_GEMFILE" => gemfile }
  _, err, status = Open3.capture3(env, "bundle", "exec", "rubycritic", "--format", "json", "--no-browser",
                                  "--path", report, *paths, chdir: dir)
  abort("rubycritic failed:\n#{err}") unless status.success?

  JSON.parse(File.read(File.join(report, "report.json")))["analysed_modules"].to_h { |m| [m["path"], m] }
end

def complex_methods(mod)
  mod["smells"].select { |s| COMPLEXITY.include?(s["type"]) }.map do |s|
    { name: s["context"].split("#").last, type: s["type"], flog: s["message"][/\d+/].to_i,
      line: s["locations"].first["line"] }
  end
end

def new_complexity(base, head)
  before = complex_methods(base).to_h { |m| [m[:name], m[:type]] }
  complex_methods(head).reject { |m| before[m[:name]] == m[:type] || before[m[:name]] == "VeryHighComplexity" }
end

def duplicates(mod)
  mod["smells"].select { |s| s["type"] == "DuplicateCode" }
end

def describe(methods)
  methods.sort_by { |m| -m[:flog] }.first(3).map { |m| "#{m[:name]} (flog #{m[:flog]}, L#{m[:line]})" }.join(", ")
end

def grade(mod)
  format("%<rating>s %<cost>.1f", rating: mod["rating"], cost: mod["cost"])
end

def classify(base, head)
  if base.nil?
    return ["OK", "new, #{grade(head)}"] unless ["D", "E", "F"].include?(head["rating"])

    return ["Rule 1", "new file graded #{grade(head)}", "complex: #{describe(complex_methods(head))}"]
  end

  delta = head["cost"] - base["cost"]
  change = format("%<b>s -> %<h>s (%<d>+.1f)", b: grade(base), h: grade(head), d: delta)
  added = new_complexity(base, head)
  new_dups = duplicates(head).size - duplicates(base).size
  worse = GRADES.index(head["rating"]) > GRADES.index(base["rating"]) || delta >= COST_RISE

  if worse || added.any? || new_dups.positive?
    details = []
    details << "new complex: #{describe(added)}" if added.any?
    if new_dups.positive?
      lines = duplicates(head).last["locations"].map { |l| "L#{l['line']}" }
      details << "new duplicate: #{lines.join(', ')}"
    end
    details << "also an old F file" if base["rating"] == "F"
    return ["Rule 2", change, *details]
  end
  return ["Rule 3", "old F file, #{change}", "complex: #{describe(complex_methods(head))}"] if base["rating"] == "F"

  ["OK", change]
end

base_ref = ARGV.fetch(0) { abort("usage: ruby hotspots.rb <base-ref>") }
root = git("rev-parse", "--show-toplevel").chomp
Dir.chdir(root)
lockfile = File.join(root, "Gemfile.lock")
unless File.exist?(lockfile) && File.read(lockfile).match?(/^    rubycritic /)
  puts "Skip: rubycritic is not in this bundle."
  exit
end

merge_base = git("merge-base", base_ref, "HEAD").chomp
files = changed_files(merge_base)
if files.empty?
  puts "Skip: no Ruby files outside tests changed."
  exit
end

puts "RubyCritic hotspots: #{base_ref} (#{merge_base[0, 10]}) -> HEAD (#{git('rev-parse', '--short=10', 'HEAD').chomp})"
Dir.mktmpdir("hotspots") do |tmp|
  base_dir = File.join(tmp, "base").tap { |d| Dir.mkdir(d) }
  head_dir = File.join(tmp, "head").tap { |d| Dir.mkdir(d) }
  base_paths = files.filter_map { |f| f[:base] }
  head_paths = files.map { |f| f[:head] }
  export(merge_base, base_paths, base_dir)
  export("HEAD", head_paths, head_dir)
  gemfile = File.join(root, "Gemfile")
  base_modules = analyse(base_dir, base_paths, gemfile)
  head_modules = analyse(head_dir, head_paths, gemfile)

  files.each do |file|
    head = head_modules[file[:head]] or next
    rule, summary, *details = classify(base_modules[file[:base]], head)
    puts "#{rule.ljust(6)}  #{file[:head]}  #{summary}"
    details.each { |d| puts "        #{d}" }
  end
end
