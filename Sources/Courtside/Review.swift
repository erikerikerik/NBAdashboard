import SwiftUI
struct ReplayPage:View {
    @ObservedObject var s:Store
    @State var rows=[(Panel,ResultRow)]()
    @State var three=true
    @State var year=2026
    @State var threshold=50
    var body:some View {
        VStack(alignment:.leading,spacing:15){
            Text("Season replay").font(.largeTitle.bold())
            HStack{
                Picker("Season",selection:$year){ForEach(s.archive.years,id:\.self){Text(seasonLabel($0)).tag($0)}}.frame(width:180).disabled(three)
                Toggle("Last 3 complete",isOn:$three)
                Spacer()
                Picker("Minimum",selection:$threshold){ForEach([50,55,60,65,70,75,80],id:\.self){Text("\($0)%")}}.frame(width:165)
            }
            HStack{Toggle("Referee adjustment",isOn:$s.refAdjust);Toggle("Experimental load",isOn:$s.trial)}.toggleStyle(.switch).tint(lime)
            if rows.isEmpty {ProgressView("Replaying earlier games…")}
            else{
                Text("\(rows.count) regular-season games   •   "+seasonLabel(rows.first!.1.season)+" through "+seasonLabel(rows.last!.1.season)).foregroundStyle(dim)
                VStack(spacing:10){
                    HStack{Text("TEAM HISTORY");Spacer();Text("WINS / PICKS").frame(width:126);Text("HIT RATE").frame(width:85);Text("BRIER").frame(width:82);Text("TOTAL MAE").frame(width:94)}.tagText()
                    ForEach(WindowMode.allCases,id:\.self){mode in
                        Button {s.mode=mode} label:{stat(mode.rawValue,review(mode,s.trial,s.refAdjust))}.buttonStyle(.plain).foregroundStyle(s.mode==mode ? lime:.white)
                    }
                }.card()
                VStack(spacing:12){
                    Label("Gold selections  •  "+s.mode.rawValue,systemImage:"sparkles").foregroundStyle(gold).font(.headline)
                    stat("Gold",review(s.mode,s.trial,s.refAdjust,1))
                    stat("Any 70%+ pick",review(s.mode,s.trial,s.refAdjust,2))
                    Text("Gold is a 70%+ favorite in both the selected and All history forecasts. Each team needs four earlier games this season.").font(.caption).foregroundStyle(dim)
                }.card()
                VStack(spacing:12){
                    Text("Compare the same games").font(.headline)
                    stat("Base",review(s.mode,false,false,3))
                    stat("Referees only",review(s.mode,false,true,3))
                    stat("Schedule load only",review(s.mode,true,false,3))
                    stat("Both",review(s.mode,true,true,3))
                }.card()
                Text("The minimum applies to the first table. Lower Brier means smaller probability errors. Total MAE is average absolute error in combined points. Exact 50% picks are skipped. Replays use earlier dates and recorded crews, with no lineup overrides or betting lines. They are retrospective.").foregroundStyle(dim).font(.callout)
            }
        }.monospacedDigit().task(id:"\(year)-\(three)-\(s.archive.rows.count)"){
            rows=[]
            let archive=s.archive,end=(archive.years.first ?? 2027)-1
            let years=three ? Array((end-2)...end):[year]
            let result=await Task.detached{archive.replay(years)}.value
            if !Task.isCancelled {rows=result}
        }
    }
    func review(_ mode:WindowMode,_ load:Bool,_ refs:Bool,_ filter:Int=0)->Review{
        var v=Review()
        for (m,r) in rows {
            let p=m.pick(mode,load,refs)
            if filter==0 && p.confidence<Double(threshold)/100 {continue}
            if filter==1 && !m.golden(mode,load,refs){continue}
            if filter==2 && p.confidence<0.7 {continue}
            v.add(p,r)
        }
        return v
    }
    func stat(_ label:String,_ v:Review)->some View {
        HStack{
            Text(label);Spacer()
            Text("\(v.hits) / \(v.n)").frame(width:126)
            Text(v.rate).bold().frame(width:85)
            Text(v.brier).frame(width:82)
            Text(v.n>0 ? num(v.totalError/Double(v.n)):"—").frame(width:94)
        }
    }
}
let win=Color(red:0.36,green:0.85,blue:0.52)
let loss=Color(red:1,green:0.45,blue:0.42)
struct PicksPage:View {
    @ObservedObject var s:Store
    var body:some View {
        VStack(alignment:.leading,spacing:15){
            Text("Saved picks").font(.largeTitle.bold())
            let grades=s.picks.compactMap{$0.correct}
            Text("\(grades.filter{$0}.count) of \(grades.count) graded winners  •  Saved locally before tip").foregroundStyle(dim)
            if s.picks.isEmpty {Text("Open an upcoming matchup and choose Save pick.")}
            ForEach(s.picks){p in
                VStack(alignment:.leading,spacing:8){
                    HStack{
                        if p.gold {Image(systemName:"sparkles").foregroundStyle(gold)}
                        Text(p.away+" at "+p.home+"   •   "+String(p.day)).font(.title3.bold())
                        Spacer()
                        Text(p.correct.map{$0 ? "Win":"Loss"} ?? "Pending").bold().foregroundStyle(p.correct.map{$0 ? win:loss} ?? dim)
                    }
                    Text(p.mode+"   •   Saved "+p.stampDate.formatted()).foregroundStyle(dim)
                    let score=wholeScore(p.estimate.a,p.estimate.h)
                    Text("\(score.a) – \(score.h)   •   \(p.estimate.leader ? p.away:p.home) \(chance(p.estimate.confidence))")
                    if let a=p.actualA,let h=p.actualH {
                        Text("Final  \(a) – \(h)").foregroundStyle(.orange)
                        if let line=p.spread {Text("Home spread  "+num(line)+"   "+p.grade(p.estimate.h-p.estimate.a+line,Double(h-a)+line))}
                        if let line=p.total {Text("Total  "+num(line)+"   "+p.grade(p.estimate.h+p.estimate.a-line,Double(h+a)-line))}
                    }else{
                        Button("Check result"){Task{do{for g in try await s.feed.games(Calendar.current.date(from:DateComponents(year:p.day/10000,month:p.day/100%100,day:p.day%100,hour:12)) ?? Date()) where g.id==p.id {s.grade(g)}}catch{s.error=error.localizedDescription}}}
                    }
                }.card()
            }
        }
    }
}
