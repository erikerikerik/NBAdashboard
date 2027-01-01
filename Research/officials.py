"""Build calls.tsv and l2m.tsv for the referee cards.

Usage: python3 Research/officials.py cdnnba_2025.csv L2M_stats_nba.csv courts.tsv whistle.tsv OUTPUT_DIR
"""
import collections
import csv
import re
import sys
import unicodedata

csv.field_size_limit(10**9)
calls_csv, l2m_csv, courts, whistle, output = sys.argv[1:]
SEASON = '2026'  # season-ending year of the play-by-play file
# NBA name to ESPN name. All 39 games in 2025-26 match.
ALIASES = {'dannicamosher': 'dannicabaroody'}


def simple(name):
    name = unicodedata.normalize('NFKD', name).encode('ascii', 'ignore').decode()
    key = re.sub('[^a-z]', '', name.lower())
    return ALIASES.get(key, key)


def rows(path):
    with open(path, encoding='utf8', errors='replace', newline='') as f:
        yield from csv.DictReader(f)


# Both sources are matched to the ESPN spelling the app receives.
espn = {}
worked = collections.Counter()
for path, column in [(whistle, 13), (courts, 9)]:
    with open(path, encoding='utf8') as f:
        for line in f:
            v = line.rstrip('\n').split('\t')
            for name in filter(None, v[column].split('|')):
                espn[simple(name)] = name.strip()
                if path == courts and v[1] == SEASON:
                    worked[simple(name)] += 1

names = {}
games = {}
for r in rows(l2m_csv):
    for i in '1234':
        if r['OFFICIAL_' + i] not in ('', 'NA'):
            names[r['OFFICIAL_ID_' + i]] = r['OFFICIAL_' + i]
    if int(r['season']) < 2021:
        continue
    g = games.setdefault((r['date'].replace('-', ''), r['away'], r['home']), [0, 0, set()])
    g[0] += r['decision'] == 'IC'
    g[1] += r['decision'] == 'INC'
    g[2] |= {r['OFFICIAL_' + i] for i in '1234'} - {'', 'NA'}

tally = collections.defaultdict(lambda: [set(), 0, 0, 0, 0])
missing = collections.Counter()
for r in rows(calls_csv):
    kind = r['actionType']
    if kind not in ('foul', 'turnover', 'violation'):
        continue
    who = r['officialId'].split('.')[0]
    if who in ('', '0', 'NA'):
        missing[kind] += 1
        continue
    t = tally[who]
    t[0].add(r['gameId'])
    if kind == 'foul':
        t[1] += 1
        t[2] += r['descriptor'] == 'shooting'
        t[3] += r['subType'] == 'technical'
    t[4] += kind == 'turnover' and r['subType'] == 'traveling'

with open(output + '/calls.tsv', 'w', encoding='utf8') as f:
    for who, (ids, *counts) in sorted(tally.items(), key=lambda x: names.get(x[0], x[0])):
        name = names.get(who)
        if not name:
            print('no name for official', who, len(ids), 'games')
            continue
        key = simple(name)
        if key not in espn:
            print('not in ESPN data:', name)
        if abs(worked[key] - len(ids)) > 2:
            print('game count differs:', name, 'play-by-play', len(ids), 'ESPN', worked[key])
        print(espn.get(key, name), len(ids), *counts, sep='\t', file=f)
with open(output + '/l2m.tsv', 'w', encoding='utf8') as f:
    kept = 0
    for (date, away, home), (wrong, missed, crew) in sorted(games.items()):
        if crew:
            kept += 1
            print(date, away, home, wrong, missed, '|'.join(sorted(espn.get(simple(n), n) for n in crew)), sep='\t', file=f)
print('officials', len(tally), 'unattributed', dict(missing), 'reviewed games', kept, 'of', len(games))
