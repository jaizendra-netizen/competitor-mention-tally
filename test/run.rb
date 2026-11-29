# frozen_string_literal: true

require 'open3'
require 'tmpdir'
require_relative '../lib/competitor_mention_tally'

$failures = 0
$count = 0

def check(name, expected, actual)
  $count += 1
  return if expected == actual

  $failures += 1
  warn "FAIL #{name}: expected #{expected.inspect}, got #{actual.inspect}"
end

def raises(name, pattern)
  $count += 1
  yield
  $failures += 1
  warn "FAIL #{name}: no error raised"
rescue ArgumentError => e
  return if e.message.match?(pattern)

  $failures += 1
  warn "FAIL #{name}: message #{e.message.inspect} does not match #{pattern.inspect}"
end

M = CompetitorMentionTally
ROOT = File.expand_path('..', __dir__)
BIN = File.join(ROOT, 'bin/competitor-mention-tally')
SPEC = 'Alpha|Alpha Cloud,Beta,Gamma'

def mentions(notes, spec = SPEC)
  comps = M.parse_competitors(spec)
  comps.to_h { |c| [c.name, notes.scan(c.pattern).size] }
end

# Parsing the competitor list.
comps = M.parse_competitors(' Alpha | Alpha Cloud , Beta,, Gamma ')
check('names', %w[Alpha Beta Gamma], comps.map(&:name))

# Matching rules.
check('case insensitive', 2, mentions('ALPHA and alpha')['Alpha'])
check('whole word, Betamax is not Beta', 0, mentions('uses Betamax')['Beta'])
check('whole word, prefix', 0, mentions('the unBeta thing')['Beta'])
check('punctuation is a boundary', 1, mentions('(Beta), done')['Beta'])
check('underscore is not a boundary', 0, mentions('Beta_two')['Beta'])
check('alias counts for the display name', 1, mentions('alpha cloud only')['Alpha'])
check('alias and name in one note', 2, mentions('Alpha then Alpha Cloud')['Alpha'])
check('long alias is one mention, not two', 1, mentions('Alpha Cloud')['Alpha'])
check('regex characters are literal', 1, mentions('we saw C++ today', 'C++')['C++'])
check('regex characters do not wildcard', 0, mentions('we saw Cxx today', 'C++')['C++'])
check('empty notes', 0, mentions('')['Alpha'])

# The README example, counted by hand.
# D-101: Alpha, Alpha Cloud (Alpha 2).  D-102: Beta 1, Gamma 1.  D-103: Betamax, none.
# D-104: Beta 2.  D-105, D-106: none.  D-107: alpha cloud (Alpha 1).  D-108: Alpha 1, Beta 1, Gamma 1.
# Deals naming any: 101, 102, 104, 107, 108 = 5.  Two or more: 102, 108 = 2.
# Alpha: deals 101, 107, 108 = 3, mentions 4.  Beta: deals 102, 104, 108 = 3, mentions 4.  Gamma: deals 102, 108 = 2, mentions 2.
deals = M.from_csv(File.read(File.join(ROOT, 'sample.csv')))
check('deal count', 8, deals.size)
res = M.tally(deals, M.parse_competitors(SPEC))
check('with any', 5, res[:with_any])
check('with two or more', 2, res[:with_two_plus])
check('row order', %w[Alpha Beta Gamma], res[:rows].map(&:name))
check('row deals', [3, 3, 2], res[:rows].map(&:deals))
check('row mentions', [4, 4, 2], res[:rows].map(&:mentions))
out = M.render(res)
check('render deals line', true, out.include?("deals: 8\n"))
check('render any line', true, out.include?('deals naming at least one competitor: 5 (62.5%)'))
check('render two plus line', true, out.include?('deals naming two or more competitors: 2 (25.0%)'))
check('render Alpha row', true, out.include?('Alpha          3   37.5%         4'))
check('render Gamma row', true, out.include?('Gamma          2   25.0%         2'))

# Sorting: deals desc, then name.
tie = M.tally({ 'a' => 'Zed', 'b' => 'Abe', 'c' => 'Abe Zed Zed' }, M.parse_competitors('Zed,Abe,Mid'))
check('sort by deals desc then name', %w[Abe Zed Mid], tie[:rows].map(&:name))
check('mentions of Zed', 3, tie[:rows].find { |t| t.name == 'Zed' }.mentions)

# Same deal_id on two rows is one deal, and a competitor counted in both rows is still one deal.
dup = M.from_csv("deal_id,notes\nX,Beta here\nX,Beta again\nY,none\n")
dres = M.tally(dup, M.parse_competitors('Beta'))
check('duplicate id is one deal', 2, dres[:deals])
check('duplicate id distinct deals', 1, dres[:rows].first.deals)
check('duplicate id mentions', 2, dres[:rows].first.mentions)

# Quoted commas in notes.
q = M.from_csv(%(deal_id,notes\nQ1,"Beta, then Gamma"\n))
check('quoted comma', 1, M.tally(q, M.parse_competitors('Beta,Gamma'))[:with_two_plus])

# Errors.
raises('no competitors', /no competitors given/) { M.parse_competitors(' , | ,') }
raises('nil competitors', /no competitors given/) { M.parse_competitors(nil) }
raises('missing column', /missing column\(s\): notes/) { M.from_csv("deal_id,text\nA,x\n") }
raises('no rows', /no rows/) { M.from_csv("deal_id,notes\n") }
raises('empty deal id', /line 3: empty deal_id/) { M.from_csv("deal_id,notes\nA,x\n,y\n") }
raises('args: no file', /no CSV file/) { M.parse_args(['--competitors', 'A']) }
raises('args: no competitors', /no competitors given/) { M.parse_args(['f.csv']) }
raises('args: option needs value', /--competitors needs a value/) { M.parse_args(['f.csv', '--competitors']) }
raises('args: unknown option', /unknown option --x/) { M.parse_args(['f.csv', '--x']) }
check('args ok', ['f.csv', 'A,B'], M.parse_args(['f.csv', '--competitors', 'A,B']))

# Command line.
o, _e, st = Open3.capture3(BIN, File.join(ROOT, 'sample.csv'), '--competitors', SPEC)
check('cli ok exit', true, st.success?)
check('cli output matches render', out, o)
_o, e, st = Open3.capture3(BIN, File.join(ROOT, 'nope.csv'), '--competitors', SPEC)
check('cli missing file exit', false, st.success?)
check('cli missing file message', true, e.start_with?('error: No such file'))
_o, e, st = Open3.capture3(BIN, File.join(ROOT, 'sample.csv'))
check('cli no competitors exit', false, st.success?)
check('cli no competitors message', true, e.start_with?('error: no competitors given'))
Dir.mktmpdir do |d|
  bad = File.join(d, 'bad.csv')
  File.write(bad, "id,notes\nA,x\n")
  _o, e, st = Open3.capture3(BIN, bad, '--competitors', 'Beta')
  check('cli missing column exit', false, st.success?)
  check('cli missing column message', true, e.start_with?('error: missing column(s): deal_id'))
end

puts "#{$count - $failures} of #{$count} checks passed"
exit($failures.zero? ? 0 : 1)
