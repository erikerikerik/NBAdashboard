import SwiftUI

@main struct CourtsidePhone:App {
    @StateObject private var s=Store()
    var body:some Scene {
        WindowGroup {PhoneRoot(s:s).preferredColorScheme(.dark).tint(lime)}
    }
}
struct PhoneRoot:View {
    @ObservedObject var s:Store
    @Environment(\.scenePhase) private var phase
    @AppStorage("lastSync") private var synced=0.0
    @State private var opened=pickedKey(slateDay())
    @State private var tab=0
    @State private var path=[String]()
    var body:some View {
        TabView(selection:$tab) {
            NavigationStack(path:$path) {
                GamesPage(s:s).navigationDestination(for:String.self){GamePage(s:s,id:$0)}
            }.tabItem{Label("Games",systemImage:"basketball.fill")}.tag(0)
            NavigationStack {ReplayTab(s:s)}.tabItem{Label("Season replay",systemImage:"chart.bar.fill")}.tag(2)
            NavigationStack {SavedPage(s:s)}.tabItem{Label("Saved picks",systemImage:"bookmark.fill")}.tag(1)
        }
        .task(id:"\(pickedKey(s.date))-\(s.revision)"){
            s.games=[];s.engine=nil
            await s.load()
            #if DEBUG
            let shot=UserDefaults.standard.string(forKey:"shot")
            if shot=="saved" {tab=1}
            if shot=="replay" {tab=2}
            if shot=="game",path.isEmpty,let g=s.game {path=[g.id]}
            #endif
        }
        .task(id:phase){
            guard phase == .active else{return}
            let today=pickedKey(slateDay())
            if today != opened {opened=today;s.date=slateDay()}
            // Without newer results the game list and the game page disagree. Check at most every 12 hours.
            if Date().timeIntervalSince1970-synced>12*3600 {
                await s.syncYear(s.archive.years.first ?? 2027)
                if s.error.isEmpty {synced=Date().timeIntervalSince1970}
            }
        }
        .alert("Fieldline NBA",isPresented:Binding(get:{!s.error.isEmpty},set:{if !$0{s.error=""}})){Button("OK"){s.error=""}} message:{Text(s.error)}
    }
}
func readable(_ key:Int)->String {
    guard let d=Calendar.current.date(from:DateComponents(year:key/10000,month:key/100%100,day:key%100)) else{return "—"}
    return d.formatted(date:.abbreviated,time:.omitted)
}
struct GamesPage:View {
    @ObservedObject var s:Store
    var newest:Int {s.archive.rows.last?.date ?? 0}
    var stale:Bool {
        guard let today=Int(pickedKey(slateDay())) else{return false}
        return ordinal(today)-ordinal(newest)>3
    }
    var body:some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:12) {
                HStack {
                    Button {shift(-1)} label:{Image(systemName:"chevron.left").frame(width:44,height:44)}.accessibilityLabel("Previous day")
                    Spacer()
                    DatePicker("Date",selection:$s.date,displayedComponents:.date).labelsHidden()
                    Button("Today"){s.date=slateDay()}.font(.subheadline.bold()).frame(minHeight:44)
                    Spacer()
                    Button {shift(1)} label:{Image(systemName:"chevron.right").frame(width:44,height:44)}.accessibilityLabel("Next day")
                }.background(panel,in:RoundedRectangle(cornerRadius:14))
                if !s.notice.isEmpty && s.games.isEmpty {Text(s.notice).foregroundStyle(dim)}
                ForEach(s.games){g in
                    NavigationLink(value:g.id){GameRow(s:s,g:g)}.buttonStyle(.plain)
                }
                VStack(alignment:.leading,spacing:8) {
                    Text("Season results through "+readable(newest)).font(.subheadline.bold())
                    if stale {Text("Forecasts are missing recent games. Tap Update results.").font(.subheadline).foregroundStyle(.orange)}
                    Button {Task{await s.syncYear(s.games.first?.year ?? s.archive.years.first ?? 2027)}} label:{
                        Label(s.syncing ? s.syncText:"Update results",systemImage:"arrow.triangle.2.circlepath").frame(maxWidth:.infinity,minHeight:30)
                    }.buttonStyle(.bordered).disabled(s.syncing)
                }.card()
                Text("Projections are experimental. Data by ESPN. Times are local.").font(.caption).foregroundStyle(dim)
            }.padding(16)
        }.background(ink).navigationTitle("Games").refreshable{await s.load()}
    }
    func shift(_ n:Int){s.date=Calendar.current.date(byAdding:.day,value:n,to:s.date) ?? slateDay()}
}
struct WinBar:View {
    let away:Double
    var body:some View {
        GeometryReader{geo in
            ZStack(alignment:.leading){lime;sky.frame(width:geo.size.width*away)}
        }.frame(height:7).clipShape(Capsule()).accessibilityHidden(true)
    }
}
struct GameRow:View {
    @ObservedObject var s:Store
    let g:Game
    var body:some View {
        let golden=s.isGold(g)
        let p=s.model(g).map{s.prediction(g,$0)}
        VStack(spacing:9) {
            HStack {
                Text(g.label).foregroundStyle(g.state=="in" ? lime:dim)
                Spacer()
                if golden {Label("Gold",systemImage:"sparkles").foregroundStyle(gold).bold()}
            }.font(.caption)
            HStack {
                side(g.away.abbr,p?.win,sky,.leading)
                Spacer()
                VStack(spacing:2) {
                    if g.state=="pre" {
                        Text(p.map{let score=wholeScore($0.a,$0.h);return "\(score.a) – \(score.h)"} ?? "—").font(.title2.bold())
                        Text("Projected").font(.caption).foregroundStyle(dim)
                    } else {
                        Text("\(g.away.score) – \(g.home.score)").font(.title2.bold())
                        if let p,p.win != 0.5 {Text("Pick: "+(p.leader ? g.away.abbr:g.home.abbr)).font(.caption).foregroundStyle(dim)}
                    }
                }
                Spacer()
                side(g.home.abbr,p.map{1-$0.win},lime,.trailing)
            }
            if let p {WinBar(away:p.win)}
        }.monospacedDigit().padding(14).background(panel,in:RoundedRectangle(cornerRadius:16))
            .overlay{if golden {RoundedRectangle(cornerRadius:16).stroke(gold.opacity(0.7),lineWidth:1.5)}}
            .contentShape(Rectangle()).accessibilityElement(children:.combine)
    }
    func side(_ team:String,_ p:Double?,_ color:Color,_ edge:HorizontalAlignment)->some View {
        VStack(alignment:edge,spacing:2){Text(team).font(.title3.bold());Text(p.map(chance) ?? "—").font(.subheadline.bold())}.foregroundStyle(color).frame(minWidth:66,alignment:edge == .leading ? .leading:.trailing)
    }
}
struct GamePage:View {
    @ObservedObject var s:Store
    let id:String
    var body:some View {
        ScrollView {
            if let g=s.games.first(where:{$0.id==id}) {
                VStack(alignment:.leading,spacing:14) {
                    if !s.notice.isEmpty {Text(s.notice).font(.subheadline).foregroundStyle(dim)}
                    if g.state=="in" || g.state=="pre" && (stamp(g.date) ?? .distantFuture)<Date().addingTimeInterval(3600) {
                        Toggle(isOn:$s.live){Label("Live updates",systemImage:"antenna.radiowaves.left.and.right").font(.headline)}.tint(lime).card()
                    }
                    if g.state != "pre" {score(g)}
                    if let m=s.model(g) {
                        let prior=s.prediction(g,m)
                        if s.live && g.state=="in" {forecast(g,prior,true)}
                        forecast(g,prior,false)
                        lines(g,prior)
                    } else {ProgressView("Loading forecast…")}
                    injuries(g)
                    Text("Projections are experimental. ESPN scores may be delayed.").font(.caption).foregroundStyle(dim)
                }.padding(16)
                .navigationTitle(g.away.abbr+" at "+g.home.abbr)
                .toolbar{ToolbarItem(placement:.topBarTrailing){save(g)}}
            } else if s.notice.isEmpty {Text("Game unavailable.").padding()} else {ProgressView().padding()}
        }.background(ink).navigationBarTitleDisplayMode(.inline)
        .task(id:"\(id)-\(s.revision)-\(s.games.isEmpty)"){
            guard let g=s.games.first(where:{$0.id==id}) else{return}
            s.id=id;s.live=g.state=="in"
            await s.detail(g)
        }
        .task(id:"\(s.game?.id ?? "")-\(s.live)-\(s.revision)"){await s.poll()}
    }
    @ViewBuilder func save(_ g:Game)->some View {
        if s.picks.contains(where:{$0.id==g.id}) {Label("Saved",systemImage:"bookmark.fill").foregroundStyle(lime)}
        else if g.state=="pre" {Button("Save pick"){s.save(g)}.bold().disabled(!s.canSave(g))}
    }
    func score(_ g:Game)->some View {
        VStack(alignment:.leading,spacing:8) {
            Text(g.label).foregroundStyle(dim)
            HStack {
                Text("\(g.away.abbr) \(g.away.score)").foregroundStyle(sky)
                Spacer()
                Text("\(g.home.abbr) \(g.home.score)").foregroundStyle(lime)
            }.font(.title.bold())
        }.monospacedDigit().card()
    }
    func forecast(_ g:Game,_ prior:Estimate,_ live:Bool)->some View {
        let p=Projection(prior,g,s.summary,live),golden = !live && s.isGold(g),score=wholeScore(p.a,p.h)
        return VStack(alignment:.leading,spacing:12) {
            HStack {Text(live ? "LIVE PROJECTION":"PREGAME ESTIMATE").tagText();Spacer();if !live && g.state=="pre" {Text(g.label).font(.caption).foregroundStyle(dim)}}
            HStack {
                team(g.away.abbr,p.win,sky)
                Spacer()
                Text("\(score.a) – \(score.h)").font(.system(.largeTitle,design:.rounded).bold()).minimumScaleFactor(0.6).lineLimit(1)
                Spacer()
                team(g.home.abbr,1-p.win,lime)
            }
            Text("WIN CHANCE").tagText()
            WinBar(away:p.win)
            if !live {ScoreLine(a:p.a,h:p.h,final:g.state=="post" ? (g.away.score,g.home.score):nil).dynamicTypeSize(...DynamicTypeSize.xLarge).padding(.top,4)}
            if golden {
                Label("Gold: \(prior.leader ? g.away.abbr:g.home.abbr) is a 70%+ favorite and both teams have played 4+ games.",systemImage:"sparkles").font(.caption.bold()).foregroundStyle(gold).fixedSize(horizontal:false,vertical:true)
            }
        }.monospacedDigit().card().overlay{if golden {EmberBorder(id:g.id,printing:false).id(g.id)}}
    }
    func team(_ name:String,_ p:Double,_ color:Color)->some View {
        VStack {Text(name).font(.title2.bold());Text(chance(p)).font(.headline)}.foregroundStyle(color).frame(minWidth:74)
    }
    @ViewBuilder func lines(_ g:Game,_ prior:Estimate)->some View {
        let odds=s.summary["pickcenter"].first,total=odds["overUnder"].val,spread=odds["spread"].val
        if total>0 {
            let over=Projection.chance(prior.a+prior.h-total,18),cover=Projection.chance(prior.h-prior.a+spread,13)
            VStack(alignment:.leading,spacing:11) {
                Text("PREGAME MODEL VS LINE").tagText()
                if !odds["spread"].str.isEmpty {
                    line("Spread",cover>=0.5 ? g.home.abbr+String(format:" %+.1f",spread):g.away.abbr+String(format:" %+.1f",-spread),max(cover,1-cover))
                }
                line("Total",(over>=0.5 ? "Over ":"Under ")+num(total),max(over,1-over))
                Text("Context only. The NBA replay grades winners, not spreads or totals. Line from \(odds["provider"]["name"].str).").font(.caption).foregroundStyle(dim)
            }.monospacedDigit().card()
        }
    }
    func line(_ label:String,_ pick:String,_ p:Double)->some View {
        HStack {Text(label).foregroundStyle(dim);Spacer();Text(pick).bold();Text(chance(p)).foregroundStyle(dim).frame(minWidth:62,alignment:.trailing)}
    }
    func injuries(_ g:Game)->some View {
        VStack(alignment:.leading,spacing:12) {
            if g.state != "post" {
                Toggle(isOn:$s.lineup){Text("Adjust for missing players").font(.headline)}.tint(sky)
                if s.lineup {Text("\(g.away.abbr) −\(num(s.penalty(s.away))) points, \(g.home.abbr) −\(num(s.penalty(s.home))) points").foregroundStyle(sky)}
            } else {Text("Injury report").font(.headline)}
            let groups=s.summary["injuries"].list
            if groups.allSatisfy({$0["injuries"].list.isEmpty}) {Text(s.loaded==id ? "No injuries listed.":"Loading injuries…").foregroundStyle(dim)}
            ForEach(groups.indices,id:\.self){i in
                let list=groups[i]["injuries"].list
                ForEach(list.indices,id:\.self){j in injury(groups[i]["team"]["abbreviation"].str,list[j],g)}
            }
            if g.state != "post" {Text("When on, players listed as Out are removed. Use the switches to change who is missing. This is a rough estimate from recent scoring.").font(.caption).foregroundStyle(dim)}
        }.card()
    }
    func injury(_ team:String,_ item:J,_ g:Game)->some View {
        let player=item["athlete"]["id"].str
        let known=s.away.logs[player] != nil || s.home.logs[player] != nil
        return HStack {
            Text(team).bold().foregroundStyle(team==g.away.abbr ? sky:lime).frame(minWidth:44,alignment:.leading)
            VStack(alignment:.leading,spacing:2){
                Text(item["athlete"]["displayName"].str)
                Text(item["status"].str).font(.caption).foregroundStyle(dim)
            }
            Spacer()
            if s.lineup && g.state != "post" && known {
                Text(s.missing(player) ? "Missing":"Playing").font(.caption).foregroundStyle(dim)
                Toggle("Playing",isOn:Binding(get:{!s.missing(player)},set:{s.absent[player] = !$0})).labelsHidden().tint(lime)
            }
        }.font(.subheadline)
    }
}
struct ReplayTab:View {
    @ObservedObject var s:Store
    @State private var season=0
    @State private var sum:ReplaySummary?
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:14) {
                HStack {
                    Text("Season").font(.headline)
                    Spacer()
                    Picker("Season",selection:$season){
                        Text("Last 3 full").tag(0)
                        ForEach(s.archive.years,id:\.self){Text(seasonLabel($0)).tag($0)}
                    }.labelsHidden().fixedSize()
                }.card()
                if let sum {
                    VStack(alignment:.leading,spacing:10) {
                        Text("PICKED THE WINNER").tagText()
                        big(sum.all,.white)
                        Text("Every regular-season game, using only results from before that day.").font(.caption).foregroundStyle(dim)
                    }.card()
                    VStack(alignment:.leading,spacing:10) {
                        Label("GOLD PICKS",systemImage:"sparkles").font(.caption.bold()).tracking(1.1).foregroundStyle(gold)
                        big(sum.gold,gold)
                        Text("Favorites at 70% or more, once both teams have played 4 games.").font(.caption).foregroundStyle(dim)
                    }.card()
                    VStack(alignment:.leading,spacing:14) {
                        Text("WHEN THE APP SAID…").tagText()
                        ForEach(ReplaySummary.bands.indices,id:\.self){i in row(ReplaySummary.bands[i],sum.byChance[i])}
                        Text("If the forecasts are honest, each result lands in or near its range.").font(.caption).foregroundStyle(dim)
                    }.card()
                    VStack(alignment:.leading,spacing:14) {
                        Text("BY TEAM HISTORY USED").tagText()
                        ForEach(WindowMode.allCases,id:\.self){row($0.rawValue+($0==s.mode ? " (this app)":""),sum.byHistory[$0] ?? Review())}
                    }.card()
                    Text("This looks back at past games. It does not promise future results.").font(.caption).foregroundStyle(dim)
                } else {ProgressView("Replaying past games…").frame(maxWidth:.infinity).padding(.top,40)}
            }.padding(16)
        }.background(ink).navigationTitle("Season replay")
        .task(id:"\(season)-\(s.mode.rawValue)-\(s.archive.rows.count)"){
            sum=nil
            let archive=s.archive,mode=s.mode,end=(archive.years.first ?? 2027)-1
            let years=season==0 ? Array((end-2)...end):[season]
            let result=await Task.detached{ReplaySummary(archive.replay(years),mode)}.value
            if !Task.isCancelled {sum=result}
        }
    }
    func rate(_ v:Review)->String {v.n==0 ? "—":"\(Int((100*Double(v.hits)/Double(v.n)).rounded()))%"}
    func big(_ v:Review,_ color:Color)->some View {
        HStack(alignment:.firstTextBaseline) {
            Text(rate(v)).font(.system(.largeTitle,design:.rounded).bold()).foregroundStyle(color)
            Spacer()
            Text("\(v.hits) right of \(v.n)").font(.subheadline).foregroundStyle(dim)
        }.monospacedDigit().accessibilityElement(children:.combine)
    }
    func row(_ label:String,_ v:Review)->some View {
        HStack {
            VStack(alignment:.leading,spacing:2){Text(label).bold();Text("\(v.hits) right of \(v.n)").font(.caption).foregroundStyle(dim)}
            Spacer()
            Text(rate(v)+" right").bold()
        }.font(.subheadline).monospacedDigit().accessibilityElement(children:.combine)
    }
}
struct SavedPage:View {
    @ObservedObject var s:Store
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                if s.picks.isEmpty {
                    ContentUnavailableView("No picks saved",systemImage:"bookmark",description:Text("Open an upcoming game and tap Save pick. Come back after the game to grade it."))
                } else {
                    let graded=s.picks.compactMap{$0.correct}
                    Text("Winners: \(graded.filter{$0}.count) right, \(graded.filter{!$0}.count) wrong").font(.headline)
                    ForEach(s.picks){card($0)}
                }
                Text("Saved on this iPhone only. Picks do not sync with the Mac app.").font(.caption).foregroundStyle(dim)
            }.padding(16).frame(maxWidth:.infinity,alignment:.leading)
        }.background(ink).navigationTitle("Saved picks")
    }
    func card(_ p:Saved)->some View {
        let score=wholeScore(p.estimate.a,p.estimate.h)
        return VStack(alignment:.leading,spacing:9) {
            HStack {
                if p.gold {Image(systemName:"sparkles").foregroundStyle(gold).accessibilityLabel("Gold")}
                Text(p.away+" at "+p.home).font(.headline)
                Spacer()
                Text(p.correct.map{$0 ? "Win":"Loss"} ?? "Open").bold().foregroundStyle(lime)
            }
            HStack {Text("Pick: "+(p.estimate.leader ? p.away:p.home)+" "+chance(p.estimate.confidence));Spacer();Text("Projected \(score.a) – \(score.h)").foregroundStyle(dim)}.font(.subheadline)
            if let a=p.actualA,let h=p.actualH {
                Text("Final \(a) – \(h)").foregroundStyle(.orange)
            } else {
                Button("Check result"){Task{await check(p)}}.frame(minHeight:44)
            }
            Text(readable(p.day)).font(.caption).foregroundStyle(dim)
        }.monospacedDigit().card()
    }
    func check(_ p:Saved) async {
        do {
            let day=Calendar.current.date(from:DateComponents(year:p.day/10000,month:p.day/100%100,day:p.day%100,hour:12)) ?? Date()
            for g in try await s.feed.games(day) where g.id==p.id {
                s.grade(g)
                if g.state != "post" {s.error="This game is not final yet."}
            }
        } catch {s.error=error.localizedDescription}
    }
}
