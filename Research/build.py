import csv,glob,collections,datetime,os
out=[]
for f in sorted(glob.glob('nba_schedule*.csv')):
 y=f[-8:-4]
 refs=collections.defaultdict(list);pace=collections.defaultdict(list)
 for r in csv.DictReader(open('officials_'+y+'.csv')):
  if r['official_full_name']:refs[r['game_id']].append(r['official_full_name'])
 for r in csv.DictReader(open('team_box_'+y+'.csv')):
  try:
   p=float(r['field_goals_attempted'])+.44*float(r['free_throws_attempted'])-float(r['offensive_rebounds'])+float(r['total_turnovers'])
   if p>0:pace[r['game_id']].append(p)
  except:pass
 rows=[]
 for r in csv.DictReader(open(f)):
  if r['season_type']!='2' or r['status_type_name']!='STATUS_FINAL' or int(r['home_id'])>30 or int(r['away_id'])>30 or 'Championship' in r['notes_headline']:continue
  gid=r['game_id']; d=r['game_date'].replace('-','')
  if d>'20261226':continue
  p=pace[gid];mins=48+max(0,int(float(r['status_period']))-4)*5
  speed=round(sum(p)/2*48/mins,1) if len(p)==2 else 0
  rows.append([d,y,gid,r['away_id'],r['home_id'],int(float(r['away_score'])),int(float(r['home_score'])),int(r['neutral_site']=='true'),speed,'|'.join(dict.fromkeys(refs[gid]))])
 print(y,len(rows),sum(bool(r[8]) for r in rows),sum(bool(r[9]) for r in rows));out+=rows
with open('courts.tsv','w') as f:
 for row in sorted(out):print(*row,sep='\t',file=f)
