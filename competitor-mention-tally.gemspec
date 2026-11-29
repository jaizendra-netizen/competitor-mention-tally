# frozen_string_literal: true

Gem::Specification.new do |s|
  s.name = 'competitor-mention-tally'
  s.version = '1.0.0'
  s.summary = 'Count how many deals mention each competitor in the deal notes'
  s.description = 'Ruby CLI and library: from a CSV of deal notes and a list of competitors with aliases, count whole-word, case-insensitive mentions, the deals that name each competitor, and the deals that name two or more. Offline.'
  s.authors = ['OneGTMLab']
  s.homepage = 'https://www.onegtmlab.dev/glossary/competitive-intelligence'
  s.license = 'MIT'
  s.required_ruby_version = '>= 2.7'
  s.files = Dir['lib/**/*.rb', 'bin/*', 'README.md', 'LICENSE']
  s.bindir = 'bin'
  s.executables = ['competitor-mention-tally']
  s.add_dependency 'csv'
  s.metadata = {
    'source_code_uri' => 'https://github.com/jaizendra-netizen/competitor-mention-tally'
  }
end
