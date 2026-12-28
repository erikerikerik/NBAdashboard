import SwiftUI

struct Report:View {
    @ObservedObject var s:Store
    let g:Game
    let printing:Bool
    var actual:Bool {s.actual && g.state != "pre"}
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            HStack{
                Text("FIELDLINE    /    NBA").tagText()
                Spacer()
                Text(s.live ? "● Live on":"Live off").foregroundStyle(s.live ? lime:dim)
                Text(s.actual ? "● Actual on":"Actual off").foregroundStyle(s.actual ? .orange:dim)
                if let date=s.checked {Text(date.formatted(date:.abbreviated,time:.standard)).foregroundStyle(dim)}
            }.font(.caption)
            Text(g.away.name+" at "+g.home.name).font(.system(size:25,weight:.bold,design:.rounded)).minimumScaleFactor(0.75)
            Text(g.venue+"    /    "+(g.state=="pre" ? "" : s.date.formatted(date:.abbreviated,time:.omitted)+"    /    ")+g.label).foregroundStyle(dim)
            if actual || (s.live && g.state != "pre") {scoreboard}
            if !s.away.scores.isEmpty && !s.home.scores.isEmpty {
                if s.live && g.state=="in" {forecast(true)}
                forecast(false)
                trends
                if !s.away.logs.isEmpty || !s.home.logs.isEmpty {scorers}
            } else if s.notice.isEmpty {Text("No prior regular-season scores available.").card()}
            context
            Text("Fieldline NBA 1.0   •   ESPN data may be delayed. Estimates are experimental. Player rates describe past games.").font(.caption).foregroundStyle(dim)
        }.monospacedDigit()
    }
    var scoreboard:some View {
        VStack(alignment:.leading,spacing:10){
            HStack{Text("SCOREBOARD").tagText();Spacer();Text(g.label).bold()}
            ForEach([g.away,g.home],id:\.id){t in
                HStack{
                    Text(t.abbr).bold().frame(width:60,alignment:.leading)
                    if actual {
                        ForEach(t.quarters.indices,id:\.self){i in
                            Text((i<4 ? "Q\(i+1)":"OT\(i-3)")+"  \(t.quarters[i])").frame(minWidth:54)
                        }
                    }
                    Spacer()
                    Text("\(t.score)").font(.title.bold())
                }
            }
            if actual,let first=s.summary["plays"].list.first(where:{$0["scoringPlay"].yes && $0["scoreValue"].n>0}){
                Text("First points   •   Q\(first["period"]["number"].n)  \(first["clock"]["displayValue"].str)   \(first["text"].str)")
            }
        }.foregroundStyle(actual ? .orange:lime).card()
    }
    func forecast(_ live:Bool)->some View {
        let p=Projection(s.away,s.home,g,live)
        let odds=s.summary["pickcenter"].first
        let total=odds["overUnder"].val,spread=odds["spread"].val
        return VStack(spacing:11){
            HStack{
                Text(live ? "LIVE PROJECTION":"PREGAME ESTIMATE").tagText()
                Spacer()
                Text("Total   "+num(p.a+p.h)+"    /    Margin   "+(p.a>p.h ? g.away.abbr:g.home.abbr)+" +"+num(abs(p.a-p.h))).bold()
            }
            HStack{
                Text(g.away.abbr+"   "+pct(p.win)).foregroundStyle(sky)
                Spacer()
                Text(num(p.a)+"   –   "+num(p.h)).font(.largeTitle.bold())
                Spacer()
                Text(pct(1-p.win)+"   "+g.home.abbr).foregroundStyle(lime)
            }.font(.title3.bold())
            GeometryReader{geo in
                ZStack(alignment:.leading){lime;sky.frame(width:geo.size.width*p.win)}.clipShape(Capsule())
            }.frame(height:9)
            if total>0 {
                HStack {
                    Text("Over "+num(total)+"    "+pct(Projection.chance(p.a+p.h-total,18*p.sd)))
                    Spacer()
                    if !odds["spread"].str.isEmpty {Text(g.home.abbr+String(format:" %+.1f",spread)+"    "+pct(Projection.chance(p.h-p.a+spread,13*p.sd)))}
                    Spacer()
                    Text("ESPN lines  •  "+odds["provider"]["name"].str).foregroundStyle(dim)
                }.font(.callout)
            }
        }.card()
    }
    var trends:some View {
        VStack(alignment:.leading,spacing:10){
            Text("RECENT FORM    /    NEWEST AT RIGHT").tagText()
            form(g.away,s.away,sky)
            form(g.home,s.home,lime)
            Text("Estimates blend scoring and points allowed, with home court and short rest (<36h). Live uses score and time remaining.").foregroundStyle(dim).font(.caption)
        }.card()
    }
    func form(_ t:Team,_ f:Form,_ color:Color)->some View {
        HStack{
            Text(t.abbr).bold().foregroundStyle(color).frame(width:45,alignment:.leading)
            HStack(alignment:.bottom,spacing:4){
                ForEach(f.scores.indices.reversed(),id:\.self){i in
                    let row=f.scores[i]
                    RoundedRectangle(cornerRadius:3).fill(color.opacity(row.0>row.1 ? 1:0.32)).frame(height:max(3,(row.0-60)*0.46))
                }
            }.frame(height:54,alignment:.bottom)
            Text("\(f.scores.count) GP    "+num(f.offense)+" scored    "+num(f.defense)+" allowed").frame(width:250)
            Text(f.back ? "Short rest":"").foregroundStyle(.orange).frame(width:72)
        }
    }
    var scorers:some View {
        VStack(alignment:.leading,spacing:11){
            HStack{
                Text("PLAYER TRENDS    /    LAST 8 TEAM GAMES").tagText()
                Spacer()
                if !printing {Toggle("All players",isOn:$s.all).toggleStyle(.switch).tint(lime)}
            }
            Text("First points by clock   •   Q1").bold()
            let n=s.away.samples+s.home.samples
            HStack{
                ForEach(0..<5,id:\.self){i in
                    VStack{
                        Text(["12:00–11:46","11:45–11:31","11:30–11:16","11:15–11:01","11:00 or less"][i]).foregroundStyle(dim)
                        Text(n>0 ? pct(Double(s.away.windows[i]+s.home.windows[i])/Double(n)):"—").font(.title3.bold()).foregroundStyle(lime)
                    }.frame(maxWidth:.infinity).padding(9).background(ink,in:RoundedRectangle(cornerRadius:9))
                }
            }
            Text("First points include free throws. Clock rates pool \(n) team observations. A head-to-head game can count twice.").font(.caption).foregroundStyle(dim)
            roster(g.away,s.away,sky)
            roster(g.home,s.home,lime)
            Text("First = opening scorer per sampled team game. Other rates are per appearance. Orange shows actual PTS / REB / AST / 3PM.").font(.caption).foregroundStyle(dim)
        }.card()
    }
    func roster(_ t:Team,_ f:Form,_ color:Color)->some View {
        let current=players(s.summary,t.id)
        let sorted=f.logs.values.sorted{sum($0)>sum($1)}
        return VStack(alignment:.leading,spacing:8){
            HStack{
                Text(t.abbr+"   /   "+String(f.samples)+" games").foregroundStyle(color)
                Spacer()
                ForEach(["GP","PPG","First","20+ pts","5+ reb","5+ ast","3+ 3PM"],id:\.self){label in
                    Text(label).frame(width:61,alignment:.trailing)
                }
            }.font(.caption.bold())
            ForEach(Array(sorted.prefix(s.all ? sorted.count:5)),id:\.[0].id){rows in
                let l=rows[0]
                HStack{
                    VStack(alignment:.leading){
                        Text(l.name).bold()
                        if actual,let v=current.first(where:{$0.id==l.id}){Text("\(v.pts)  /  \(v.reb)  /  \(v.ast)  /  \(v.three)").foregroundStyle(.orange).font(.caption.bold())}
                    }
                    Spacer()
                    let values=stats(rows,f)
                    ForEach(values.indices,id:\.self){i in Text(values[i]).frame(width:61,alignment:.trailing)}
                }
                Divider()
            }
        }
    }
    func sum(_ rows:[Line])->Int {rows.reduce(0){$0+$1.pts}}
    func stats(_ rows:[Line],_ f:Form)->[String]{
        let count=Double(rows.count)
        func rate(_ condition:(Line)->Bool)->String {pct(Double(rows.filter(condition).count)/count)}
        return [String(rows.count),num(Double(sum(rows))/count),f.samples==0 ? "—":pct(Double(f.first[rows[0].id] ?? 0)/Double(f.samples)),rate{$0.pts>=20},rate{$0.reb>=5},rate{$0.ast>=5},rate{$0.three>=3}]
    }
    var context:some View {
        VStack(alignment:.leading,spacing:10){
            if s.crew {
                Text("OFFICIALS").tagText()
                let refs=s.summary["gameInfo"]["officials"].list.map{$0["displayName"].str}
                Text(refs.isEmpty ? "Crew unavailable":refs.joined(separator:"    •    "))
                Divider()
            }
            Text("INJURY REPORT").tagText()
            let groups=s.summary["injuries"].list
            if groups.flatMap({$0["injuries"].list}).isEmpty {Text("No injury entries supplied for this matchup.")}
            ForEach(groups.indices,id:\.self){i in
                let list=groups[i]["injuries"].list
                ForEach(list.indices,id:\.self){j in
                    let item=list[j]
                    HStack{
                        Text(groups[i]["team"]["abbreviation"].str).bold().frame(width:45,alignment:.leading)
                        Text(item["athlete"]["displayName"].str)
                        Spacer()
                        Text(item["details"]["type"].str).foregroundStyle(dim)
                        Text(item["status"].str).bold().frame(width:125,alignment:.trailing)
                    }
                }
            }
            Text("Officials and availability are for context only. Recent player stats can include inactive players.").font(.caption).foregroundStyle(dim)
        }.card()
    }
}
