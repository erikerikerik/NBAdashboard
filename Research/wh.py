import csv,collections
out=[]
for y in range(2011,2028):
 refs=collections.defaultdict(list);box={}
 for r in csv.DictReader(open(f'officials_{y}.csv')):
  if r['official_full_name']:refs[r['game_id']].append(r['official_full_name'])
 for r in csv.DictReader(open(f'team_box_{y}.csv')):
  try:box[r['game_id'],r['team_home_away']]=[int(float(r['fouls'])),int(float(r['free_throws_attempted']))]
  except:pass
 for r in csv.DictReader(open(f'nba_schedule_{y}.csv')):
  gid=r['game_id'];date=r['game_date'].replace('-','')
  if r['season_type'] not in ('2','3','5') or r['status_type_name']!='STATUS_FINAL' or int(r['home_id'])>30 or int(r['away_id'])>30 or date>'20261226':continue
  if not all((gid,k) in box for k in ['away','home']) or not refs[gid]:continue
  kind='P' if r['season_type'] in ('3','5') else 'C' if 'Cup' in r['notes_headline'] or 'In-Season Tournament' in r['notes_headline'] else 'R'
  out.append([date,y,gid,kind,r['venue_id'] or '-',r['away_id'],r['home_id'],int(r['home_winner']=='true'),int(r['neutral_site']=='true'),*box[gid,'away'],*box[gid,'home'],'|'.join(dict.fromkeys(refs[gid]))])
print(len(out),sum(x[7] for x in out),collections.Counter(x[3] for x in out))
with open('whistle.tsv','w') as f:
 for r in sorted(out):print(*r,sep='\t',file=f)
