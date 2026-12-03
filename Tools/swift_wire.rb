#!/usr/bin/env ruby
# frozen_string_literal: true
#
# Wires Swift ports into MacDown.xcodeproj. Idempotent: run it as often as you like.
#
# Reads every Tools/swift-ports/*.json manifest:
#   { "ported": [ { "swift": "MacDown/Code/Extension/Foo.swift",
#                   "removes": ["MacDown/Code/Extension/Foo.h", "MacDown/Code/Extension/Foo.m"] } ],
#     "tests":  [ "MacDownTests/MPFooTests.m" ] }
#
# For each entry it
#   * adds the .swift file to the MacDown target (group = its folder),
#   * removes the listed Objective-C files from the project (it does NOT delete files on disk),
#   * adds the test files to the MacDownTests target,
# and across the repo it
#   * replaces `#import "Foo.h"` of a removed header by `#import "MacDown-Swift.h"` in .m files,
#   * drops imports of removed headers from the bridging headers,
#   * reports .h files that still import a removed header (fix those by hand).
#
# Run (needs CocoaPods' xcodeproj gem):
#   Tools/swift_wire.sh
require 'json'
require 'xcodeproj'

ROOT = File.expand_path('..', __dir__)
Dir.chdir(ROOT)

proj  = Xcodeproj::Project.open('MacDown.xcodeproj')
app   = proj.targets.find { |t| t.name == 'MacDown' } or abort 'MacDown target missing'
tests = proj.targets.find { |t| t.name == 'MacDownTests' } or abort 'MacDownTests target missing'

manifests = Dir['Tools/swift-ports/*.json'].sort.map { |f| JSON.parse(File.read(f)) }
ported = manifests.flat_map { |m| m['ported'] || [] }
test_files = manifests.flat_map { |m| m['tests'] || [] }.uniq

# --- helpers -------------------------------------------------------------------------------
groups = proj.main_group.recursive_children.select { |c| c.is_a?(Xcodeproj::Project::Object::PBXGroup) }
group_for_dir = lambda do |dir|
  abs = File.expand_path(dir, ROOT)
  found = groups.find { |g| (g.real_path.to_s rescue nil) == abs }
  return found if found
  # Create missing groups under the closest existing parent directory.
  parent_dir = File.dirname(dir)
  parent = parent_dir == '.' ? proj.main_group : group_for_dir.call(parent_dir)
  g = parent.new_group(File.basename(dir), File.basename(dir))
  groups << g
  g
end

file_refs = ->(path) { proj.files.select { |f| (f.real_path.to_s rescue nil) == File.expand_path(path, ROOT) } }

add_to_target = lambda do |target, path|
  ref = file_refs.call(path).first || group_for_dir.call(File.dirname(path)).new_file(File.basename(path))
  files = target.source_build_phase.files_references
  target.add_file_references([ref]) unless files.include?(ref)
end

remove_from_project = lambda do |path|
  file_refs.call(path).each do |ref|
    proj.native_targets.each do |t|
      t.build_phases.each { |ph| ph.files.select { |bf| bf.file_ref == ref }.each(&:remove_from_project) }
    end
    ref.remove_from_project
  end
end

# --- target settings (asserted every run) --------------------------------------------------
app.build_configurations.each do |c|
  s = c.build_settings
  s['SWIFT_VERSION'] = '6.0'
  s['SWIFT_OBJC_BRIDGING_HEADER'] = 'MacDown/Code/MacDown-Bridging-Header.h'
  s['PRODUCT_MODULE_NAME'] = 'MacDown'
  s['SWIFT_OBJC_INTERFACE_HEADER_NAME'] = 'MacDown-Swift.h'
  s['CLANG_ENABLE_MODULES'] = 'YES'
end

# --- bridging headers appear in the project (not compiled) ---------------------------------
(['MacDown/Code/MacDown-Bridging-Header.h'] + Dir['MacDown/Code/Bridging/*.h'].sort).each do |h|
  group_for_dir.call(File.dirname(h)).new_file(File.basename(h)) if file_refs.call(h).empty?
end

# --- ports ---------------------------------------------------------------------------------
removed_headers = []
ported.each do |entry|
  swift = entry.fetch('swift')
  abort "missing #{swift}" unless File.exist?(swift)
  add_to_target.call(app, swift)
  (entry['removes'] || []).each do |old|
    remove_from_project.call(old)
    removed_headers << File.basename(old) if old.end_with?('.h')
  end
end
test_files.each do |t|
  abort "missing #{t}" unless File.exist?(t)
  add_to_target.call(tests, t)
end
proj.save

# --- importers -----------------------------------------------------------------------------
swift_import = '#import "MacDown-Swift.h"'
unresolved = []
Dir['MacDown/Code/**/*.{m,h}', 'MacDownTests/*.{m,h}'].sort.each do |path|
  next if path.end_with?('MacDown-Bridging-Header.h') && false
  text = File.read(path)
  original = text.dup
  is_bridging = path.include?('Bridging')
  removed_headers.uniq.each do |h|
    pattern = /^[ \t]*#import\s+["<][^">]*#{Regexp.escape(h)}[">][ \t]*\n/
    next unless text =~ pattern
    if path.end_with?('.h') && !is_bridging
      unresolved << "#{path} imports #{h}"
      next
    end
    text = text.gsub(pattern, '')
    next if is_bridging
    text = text.sub(/^(#import[^\n]*\n)/) { "#{$1}#{swift_import}\n" } unless text.include?(swift_import)
  end
  File.write(path, text) if text != original
end
puts "wired #{ported.size} ported entr#{ported.size == 1 ? 'y' : 'ies'}, #{test_files.size} test file(s)"
puts "NEEDS MANUAL FIX (header still imported by a header):\n  #{unresolved.join("\n  ")}" unless unresolved.empty?
