# competitor-mention-tally

Ruby command line tool and library. Give it a CSV of deal notes and a list of competitors and it counts how many deals name each competitor, how many times each is mentioned, how many deals name at least one competitor and how many name two or more.

Part of the [OneGTMLab](https://www.onegtmlab.dev) free GTM tools. Background on the idea: [competitive intelligence](https://www.onegtmlab.dev/glossary/competitive-intelligence).

## Install

```
gem install competitor-mention-tally
```

## Use

CSV columns: deal_id, notes. Pass the competitors with --competitors: commas separate competitors, a | separates aliases of one competitor, and the first alias is the display name (Alpha|Alpha Cloud,Beta,Gamma is three competitors). Matching is case-insensitive and whole word, so a note that says Betamax does not count as Beta. A competitor's longer aliases are tried first, so Alpha Cloud counts as one mention of Alpha, not two. Each competitor is counted on its own, so a note can count for several competitors. Rows that share a deal_id are one deal. Output is sorted by deals, most first, then by name; shares are a percentage of all deals. A missing file, a missing column or no competitors stops the run with an error and a non-zero exit code.

```
$ ruby bin/competitor-mention-tally sample.csv --competitors "Alpha|Alpha Cloud,Beta,Gamma"
deals: 8
deals naming at least one competitor: 5 (62.5%)
deals naming two or more competitors: 2 (25.0%)

competitor deals   share  mentions
Alpha          3   37.5%         4
Beta           3   37.5%         4
Gamma          2   25.0%         2
```

## Test

```
ruby test/run.rb
```

Offline, no network calls, no dependencies beyond the language runtime. MIT licensed.
