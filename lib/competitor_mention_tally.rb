# frozen_string_literal: true

require 'csv'

# Count which competitors are named in deal notes.
module CompetitorMentionTally
  Competitor = Struct.new(:name, :pattern, keyword_init: true)
  Tally = Struct.new(:name, :deals, :mentions, keyword_init: true)

  # "Alpha|Alpha Cloud,Beta,Gamma" => competitors separated by commas, aliases by |.
  # The first alias is the display name. Longer aliases are tried first so that
  # "Alpha Cloud" is one mention, not two.
  def self.parse_competitors(text)
    list = text.to_s.split(',').map { |part| part.split('|').map(&:strip).reject(&:empty?) }.reject(&:empty?)
    raise ArgumentError, 'no competitors given' if list.empty?

    list.map do |aliases|
      alt = aliases.sort_by { |a| -a.length }.map { |a| Regexp.escape(a) }.join('|')
      # Whole word: not preceded or followed by a letter, digit or underscore.
      pattern = /(?<![[:alnum:]_])(?:#{alt})(?![[:alnum:]_])/i
      Competitor.new(name: aliases.first, pattern: pattern)
    end
  end

  # Returns a hash { deal_id => notes } in file order. Rows with the same deal_id are joined.
  def self.from_csv(text)
    table = CSV.parse(text, headers: true)
    missing = %w[deal_id notes] - table.headers.compact.map(&:strip)
    raise ArgumentError, "missing column(s): #{missing.join(', ')}" unless missing.empty?
    raise ArgumentError, 'no rows in the CSV' if table.empty?

    deals = {}
    table.each_with_index do |r, i|
      id = r['deal_id'].to_s.strip
      raise ArgumentError, "line #{i + 2}: empty deal_id" if id.empty?

      deals[id] = [deals[id], r['notes'].to_s].compact.join("\n")
    end
    deals
  end

  # Returns { deals:, with_any:, with_two_plus:, rows: [Tally, ...] } sorted by deals desc, then name.
  def self.tally(deals, competitors)
    per_deal = deals.transform_values do |notes|
      competitors.to_h { |c| [c.name, notes.scan(c.pattern).size] }
    end
    named = per_deal.values.map { |counts| counts.count { |_, n| n.positive? } }
    rows = competitors.map do |c|
      Tally.new(name: c.name,
                deals: per_deal.values.count { |counts| counts[c.name].positive? },
                mentions: per_deal.values.sum { |counts| counts[c.name] })
    end
    { deals: deals.size, with_any: named.count(&:positive?), with_two_plus: named.count { |n| n >= 2 },
      rows: rows.sort_by { |t| [-t.deals, t.name] } }
  end

  def self.pct(part, whole)
    format('%.1f%%', part * 100.0 / whole)
  end

  def self.render(result)
    total = result[:deals]
    out = +"deals: #{total}\n"
    out << "deals naming at least one competitor: #{result[:with_any]} (#{pct(result[:with_any], total)})\n"
    out << "deals naming two or more competitors: #{result[:with_two_plus]} (#{pct(result[:with_two_plus], total)})\n\n"
    width = [result[:rows].map { |t| t.name.length }.max, 10].max
    out << format("%-#{width}s %5s %7s %9s\n", 'competitor', 'deals', 'share', 'mentions')
    result[:rows].each do |t|
      out << format("%-#{width}s %5d %7s %9d\n", t.name, t.deals, pct(t.deals, total), t.mentions)
    end
    out
  end

  # Parse the command line. Returns [path, competitors_text]; raises ArgumentError on bad input.
  def self.parse_args(argv)
    args = argv.dup
    path = nil
    competitors = nil
    until args.empty?
      arg = args.shift
      case arg
      when '--competitors'
        raise ArgumentError, '--competitors needs a value' if args.empty?

        competitors = args.shift
      when /\A-/ then raise ArgumentError, "unknown option #{arg}"
      else
        raise ArgumentError, "unexpected extra argument #{arg.inspect}" if path

        path = arg
      end
    end
    raise ArgumentError, 'no CSV file given' unless path
    raise ArgumentError, 'no competitors given, use --competitors "Alpha|Alpha Cloud,Beta"' if competitors.nil?

    [path, competitors]
  end
end
