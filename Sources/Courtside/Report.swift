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
            if let m=s.model(g) {
                if s.live && g.state=="in" {forecast(true)}
                forecast(false)
                breakdown(m)
                if s.crew {OfficialPanel(s:s,g:g,printing:printing)}
                let isLive=s.live && g.state=="in"
                Outlook(p:Projection(s.prediction(g,m),g,s.summary,isLive),game:g,actual:actual,live:isLive)
                if !s.away.scores.isEmpty && !s.home.scores.isEmpty {trends}
                if !s.away.logs.isEmpty || !s.home.logs.isEmpty {scorers}
            } else if s.notice.isEmpty {Text("No prior regular-season scores available.").card()}
            context
            Text("Fieldline NBA 1.1   •   ESPN data may be delayed. Estimates are experimental. Player rates describe past games.").font(.caption).foregroundStyle(dim)
        }.monospacedDigit()
    }
    var scoreboard:some View {
        VStack(alignment:.leading,spacing:14){
            HStack{Text("SCOREBOARD").tagText();Spacer();Text(g.label).bold().foregroundStyle(g.state=="in" ? lime:.white)}
            let periods=actual ? max(g.away.quarters.count,g.home.quarters.count):0
            VStack(spacing:9){
                HStack(spacing:0){
                    Text("TEAM").frame(maxWidth:.infinity,alignment:.leading)
                    ForEach(0..<periods,id:\.self){i in Text(periodName(i)).frame(width:62)}
                    Text("TOTAL").frame(width:96,alignment:.trailing)
                }.tagText()
                Divider()
                scoreRow(g.away,g.home,periods)
                Divider()
                scoreRow(g.home,g.away,periods)
            }
            if actual {
                HStack(alignment:.top,spacing:10){
                    foulTile
                    factTile("PACE",possessions(s.summary).map{num($0)} ?? "—","possessions per team, estimated")
                    firstTile
                }.fixedSize(horizontal:false,vertical:true)
            }
        }.card()
    }
    func scoreRow(_ t:Team,_ other:Team,_ periods:Int)->some View {
        HStack(spacing:0){
            Text(t.name).font(.title3.bold()).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth:.infinity,alignment:.leading)
            ForEach(0..<periods,id:\.self){i in
                let mine=i<t.quarters.count ? t.quarters[i]:0,theirs=i<other.quarters.count ? other.quarters[i]:0
                Text("\(mine)").font(.title3.weight(mine>theirs ? .bold:.regular)).foregroundStyle(mine>theirs ? .white:dim).frame(width:62)
            }
            Text("\(t.score)").font(.title.bold()).foregroundStyle(t.score>=other.score ? .orange:dim).frame(width:96,alignment:.trailing)
        }
    }
    func tile<V:View>(_ title:String,@ViewBuilder _ content:()->V)->some View {
        VStack(alignment:.leading,spacing:8){Text(title).tagText();content()}
            .padding(12).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).background(ink,in:RoundedRectangle(cornerRadius:11))
    }
    func factTile(_ title:String,_ value:String,_ detail:String)->some View {
        tile(title){
            Text(value).font(.title2.bold())
            Text(detail).font(.callout).foregroundStyle(dim)
        }
    }
    var foulTile:some View {
        let rows=[g.away,g.home].flatMap{t in players(s.summary,t.id).filter{$0.fouls>=4}.map{(team:t.abbr,line:$0)}}.sorted{$0.line.fouls>$1.line.fouls}
        return tile("FOUL TROUBLE"){
            if rows.isEmpty {Text("No one with 4 or more").foregroundStyle(dim)}
            ForEach(rows,id:\.line.id){r in
                HStack(spacing:8){
                    Text(r.team).font(.callout).foregroundStyle(dim).frame(width:42,alignment:.leading)
                    Text(r.line.name).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength:4)
                    Text(r.line.fouls>=6 ? "Fouled out":"\(r.line.fouls) fouls").font(.callout.bold()).foregroundStyle(r.line.fouls>=6 ? loss:r.line.fouls==5 ? .orange:.white)
                }
            }
        }
    }
    var firstTile:some View {
        let play=s.summary["plays"].list.first{$0["scoringPlay"].yes && $0["scoreValue"].n>0}
        let team=[g.away,g.home].first{$0.id==play?["team"]["id"].str}?.abbr ?? ""
        return tile("FIRST POINTS"){
            if let play {
                Text([team,periodName(play["period"]["number"].n-1),play["clock"]["displayValue"].str].filter{!$0.isEmpty}.joined(separator:"   ")).font(.title3.bold())
                Text(play["text"].str).font(.callout).foregroundStyle(dim).fixedSize(horizontal:false,vertical:true)
            } else {Text("Not reported").foregroundStyle(dim)}
        }
    }
    func forecast(_ live:Bool)->some View {
        let prior=s.model(g).map{s.prediction(g,$0)} ?? Estimate(a:110,h:110,pace:100)
        let p=Projection(prior,g,s.summary,live)
        let goldPick = !live && s.isGold(g)
        let score=wholeScore(p.a,p.h)
        let odds=s.summary["pickcenter"].first
        let total=odds["overUnder"].val,spread=odds["spread"].val
        return VStack(spacing:11){
            HStack{
                Text(live ? "LIVE PROJECTION":"PREGAME ESTIMATE").tagText()
                Spacer()
                Text("Total   \(score.a+score.h)    /    Margin   "+(score.a==score.h ? "Even":(score.a>score.h ? g.away.abbr:g.home.abbr)+" +\(abs(score.a-score.h))")).bold()
            }
            HStack{
                Text(g.away.abbr+"   "+chance(p.win)).foregroundStyle(sky)
                Spacer()
                Text("\(score.a)   –   \(score.h)").font(.largeTitle.bold())
                Spacer()
                Text(chance(1-p.win)+"   "+g.home.abbr).foregroundStyle(lime)
            }.font(.title3.bold())
            HStack{Text("WIN CHANCE").tagText();Spacer()}
            GeometryReader{geo in
                ZStack(alignment:.leading){lime;sky.frame(width:geo.size.width*p.win)}.clipShape(Capsule())
            }.frame(height:9)
            if !live {
                ScoreLine(a:p.a,h:p.h,final:actual && g.state=="post" ? (g.away.score,g.home.score):nil).padding(.top,6)
            }
            if goldPick {
                Label("Gold  •  70%+ favorite  •  Both teams have played 4+ games",systemImage:"sparkles").foregroundStyle(gold).font(.caption.bold())
            }
            if live {
                Text("Every \(g.interval)s   •   \(num(g.seconds*prior.pace/2880)) estimated possessions left per team   •   \(g.period>4 ? "Overtime":"Regulation")").foregroundStyle(dim)
            }
            if total>0 {
                HStack {
                    Text("Over "+num(total)+"    "+chance(Projection.chance(p.a+p.h-total,18*p.sd)))
                    Spacer()
                    if !odds["spread"].str.isEmpty {Text(g.home.abbr+String(format:" %+.1f",spread)+"    "+chance(Projection.chance(p.h-p.a+spread,13*p.sd)))}
                    Spacer()
                    Text("ESPN lines  •  "+odds["provider"]["name"].str).foregroundStyle(dim)
                }.font(.callout)
            }
        }.card().overlay {if goldPick {EmberBorder(id:g.id,printing:printing).id(g.id)}}
    }
    func breakdown(_ m:Panel)->some View {
        let full=m.pick(.all,s.trial,s.refAdjust),recent=m.pick(.adaptive,s.trial,s.refAdjust)
        let base=m.pick(s.mode,false,false)
        return VStack(alignment:.leading,spacing:9){
            HStack{
                Text(s.mode.rawValue).bold().foregroundStyle(lime)
                Spacer()
                Text("Pace   "+num(base.pace)+" possessions / 48 min").foregroundStyle(dim)
            }
            HStack{
                Text(g.away.abbr+" win").bold()
                Text("All history   "+pct(full.win))
                Text("Adaptive   "+pct(recent.win))
                Spacer()
                Text(num(abs(full.win-recent.win)*100)+" pp gap")
                if full.leader != recent.leader {Text("Different favorites").foregroundStyle(sky)}
            }
            Text(String(format:"Home margin   •   Base %+.1f    /    Load %+.2f    /    Refs %+.2f    /    Lineup %+.2f",base.h-base.a,s.trial ? m.rest:0,s.refAdjust ? m.ref:0,s.lineupShift(g))).font(.callout)
            if s.trial {
                let before=m.pick(s.mode,false,s.refAdjust).shifted(s.lineupShift(g))
                let after=s.prediction(g,m)
                Text(g.away.abbr+" win   Load off  "+pct(before.win)+"  /  On  "+pct(after.win)).foregroundStyle(sky)
            }
            if s.trial {Text("Experimental schedule load   •   Back-to-back, three in four nights and four in six.").foregroundStyle(sky)}
            if s.lineup && g.state != "post" {
                Text("Lineup scenario   •   \(g.away.abbr) −\(num(s.penalty(s.away))) pts    /    \(g.home.abbr) −\(num(s.penalty(s.home))) pts").foregroundStyle(sky)
                Text("Out defaults to absent. Adjust a player in Player trends. Missing production is estimated from recent scoring, capped at 9 points per team.").foregroundStyle(dim).font(.caption)
            }
        }.card()
    }
    var trends:some View {
        VStack(alignment:.leading,spacing:10){
            Text("RECENT FORM    /    NEWEST AT RIGHT").tagText()
            form(g.away,s.away,sky)
            form(g.home,s.home,lime)
            Text("Bars show points in the last 15 games. Bright bars are wins. Ratings account for opponent strength, home court and pace.").foregroundStyle(dim).font(.caption)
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
        let sorted=f.logs.values.sorted{sum($0)==sum($1) ? $0[0].name<$1[0].name:sum($0)>sum($1)}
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
                        HStack{
                            if s.lineup && !printing && g.state != "post" {
                                Toggle("Absent",isOn:Binding(get:{s.missing(l.id)},set:{s.absent[l.id]=$0})).toggleStyle(.checkbox).labelsHidden().help("Mark absent")
                            }
                            Text(l.name).bold()
                        }
                        if g.state != "post" && (s.missing(l.id) || !s.status(l.id).isEmpty){
                            Text(s.lineup && s.missing(l.id) ? "Excluded":s.status(l.id)).font(.caption).foregroundStyle(sky)
                        }
                        if actual,let v=current.first(where:{$0.id==l.id}){Text("\(v.pts)  /  \(v.reb)  /  \(v.ast)  /  \(v.three)   •   \(v.minutes)m   \(v.fouls) PF").foregroundStyle(.orange).font(.caption.bold())}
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
            Text("Reports may be incomplete. Recent appearances can include unavailable players.").font(.caption).foregroundStyle(dim)
        }.card()
    }
}

// Games never finish level, so a rounded tie goes to the projected winner.
func wholeScore(_ a:Double,_ h:Double)->(a:Int,h:Int) {
    let x=Int(a.rounded()),y=Int(h.rounded())
    if x != y || a==h {return (x,y)}
    return a>h ? (x+1,y):(x,y+1)
}
// Whole percent. Never shows a certain result.
func chance(_ p:Double)->String {p<0.01 ? "<1%":p>0.99 ? ">99%":"\(Int((100*p).rounded()))%"}
func periodName(_ i:Int)->String {i<4 ? "Q\(i+1)":i==4 ? "OT":"OT\(i-3)"}
struct ScoreLine:View {
    let a,h:Double
    let final:(a:Int,h:Int)?
    // Position by margin, not share of points, which hardly moves. The middle is a tie and each end is a 30-point win.
    static func place(_ a:Int,_ h:Int)->Double {0.5+Double(min(30,max(-30,a-h)))/60}
    var body:some View {
        VStack(alignment:.leading,spacing:6){
            HStack{
                Text("PROJECTED SCORE").tagText()
                Spacer()
                Text("Middle = tied   •   Ends = 30+ point win").font(.caption).foregroundStyle(dim)
            }
            GeometryReader{geo in
                let whole=wholeScore(a,h),w=geo.size.width,meet=w*Self.place(whole.a,whole.h)
                ZStack(alignment:.topLeading){
                    Text("\(whole.a) – \(whole.h)").font(.headline).fixedSize().position(x:min(w-60,max(60,meet)),y:10)
                    HStack(spacing:0){sky.frame(width:meet);lime}.frame(height:12).clipShape(Capsule()).offset(y:26)
                    Rectangle().fill(ink.opacity(0.6)).frame(width:2,height:12).offset(x:w/2-1,y:26)
                    Rectangle().fill(.white).frame(width:2,height:18).offset(x:meet-1,y:23)
                    if let final {
                        let landed=min(w-3,max(3,w*Self.place(final.a,final.h)))
                        Capsule().fill(.orange).frame(width:5,height:26).overlay(Capsule().stroke(ink,lineWidth:1)).offset(x:landed-2.5,y:19)
                        Text("Final  \(final.a) – \(final.h)").font(.headline).foregroundStyle(.orange).fixedSize().position(x:min(w-75,max(75,landed)),y:58)
                    }
                }
            }.frame(height:final==nil ? 42:68)
        }.accessibilityElement(children:.ignore)
        .accessibilityLabel("Projected score \(wholeScore(a,h).a) to \(wholeScore(a,h).h)"+(final.map{". Final \($0.a) to \($0.h)"} ?? ""))
    }
}
