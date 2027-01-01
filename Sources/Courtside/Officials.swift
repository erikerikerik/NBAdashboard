import SwiftUI

struct Whistle:Codable {
    let date,year:Int
    let id,kind,venue,a,h:String
    let homeWin,neutral:Bool
    let af,at,hf,ht:Double
    let names:[String]
    var fouls:Double {af+hf}
    static func read()->[Self]{
        let url=Bundle.main.url(forResource:"whistle",withExtension:"tsv") ?? URL(fileURLWithPath:"whistle.tsv")
        return ((try? String(contentsOf:url,encoding:.utf8)) ?? "").split(separator:"\n").compactMap{line in
            let v=line.split(separator:"\t",omittingEmptySubsequences:false).map(String.init)
            guard v.count==14,let date=Int(v[0]),let y=Int(v[1]),let af=Double(v[9]),let at=Double(v[10]),let hf=Double(v[11]),let ht=Double(v[12]) else{return nil}
            return Self(date:date,year:y,id:v[2],kind:v[3],venue:v[4],a:v[5],h:v[6],homeWin:v[7]=="1",neutral:v[8]=="1",af:af,at:at,hf:hf,ht:ht,names:v[13].components(separatedBy:"|"))
        }
    }
}
// Calls credited to one official in the NBA play-by-play, and crew-level Last Two Minute grades.
func bundled(_ name:String)->[[String]] {
    let url=Bundle.main.url(forResource:name,withExtension:"tsv") ?? URL(fileURLWithPath:name+".tsv")
    return ((try? String(contentsOf:url,encoding:.utf8)) ?? "").split(separator:"\n").map{$0.split(separator:"\t",omittingEmptySubsequences:false).map(String.init)}
}
struct CallTally {
    static let season="2025–26"
    static let all=bundled("calls").compactMap(CallTally.init)
    static let league=Traits(all)
    static func named(_ name:String)->Self? {all.first{$0.name==name}}
    let name:String
    let games,fouls,shooting,technicals,travels:Int
    init?(_ v:[String]){
        let n=v.dropFirst().compactMap(Int.init)
        guard v.count==6,n.count==5,n[0]>0,n[1]>0 else{return nil}
        name=v[0];games=n[0];fouls=n[1];shooting=n[2];technicals=n[3];travels=n[4]
    }
}
struct Traits {
    let fouls,shooting,technicals,travels:Double
    init(_ rows:[CallTally]){
        func sum(_ key:KeyPath<CallTally,Int>)->Double {Double(rows.reduce(0){$0+$1[keyPath:key]})}
        let games=max(1,sum(\.games)),called=max(1,sum(\.fouls))
        fouls=sum(\.fouls)/games;shooting=sum(\.shooting)/called;technicals=sum(\.technicals)/games;travels=sum(\.travels)/games
    }
    // One foul per game is roughly the middle half of regular officials.
    static func verdict(_ fouls:Double,_ league:Double)->String {
        fouls-league>=1 ? "Calls more fouls":league-fouls>=1 ? "Calls fewer fouls":"About average"
    }
}
struct LateReview {
    static let all=bundled("l2m").compactMap(LateReview.init)
    let date,wrong,missed:Int
    let names:[String]
    init?(_ v:[String]){
        guard v.count==6,let d=Int(v[0]),let w=Int(v[3]),let m=Int(v[4]) else{return nil}
        date=d;wrong=w;missed=m;names=v[5].components(separatedBy:"|")
    }
    static func summary(_ crew:[String],_ day:Int,_ rows:[Self]=all)->String? {
        let past=rows.filter{$0.date<day},group=past.filter{!Set(crew).isDisjoint(with:$0.names)}
        guard !crew.isEmpty,!group.isEmpty else{return nil}
        func rate(_ list:[Self])->Double {Double(list.reduce(0){$0+$1.wrong+$1.missed})/Double(list.count)}
        return "\(group.count) reviewed close games   •   "+String(format:"%.2f wrong decisions per game   /   league %.2f",rate(group),rate(past))
    }
}
struct RefStat:Identifiable {
    let id,observed,other:String
    let n,base:Int
}
struct RefStudy {
    var rows=[RefStat]()
    init(_ data:[Whistle],_ game:Game,_ selected:[String]){
        let year=game.year,day=game.key
        let sample=data.filter{$0.date<day && $0.year>year-5 && $0.id != game.id}
        let names=Set(selected)
        let withRef=sample.filter{!names.isDisjoint(with:$0.names)}
        let others=sample.filter{names.isDisjoint(with:$0.names)}
        func line(_ label:String,_ measure:(Whistle)->Double?){
            let x=withRef.compactMap(measure),y=others.compactMap(measure)
            func display(_ list:[Double])->String {
                if list.isEmpty{return "—"}
                let value=list.reduce(0,+)/Double(list.count)
                return num(value)
            }
            rows.append(RefStat(id:label,observed:display(x),other:display(y),n:x.count,base:y.count))
        }
        for t in [game.away,game.home] {
            line(t.abbr+" fouls minus opponent"){r in r.a==t.id ? r.af-r.hf:r.h==t.id ? r.hf-r.af:nil}
        }
        for (k,label) in [("R","Regular season"),("C","NBA Cup"),("P","Play-in & playoffs")] {
            line(label+" • fouls"){r in r.kind==k ? r.fouls:nil}
        }
        line("Free throw attempts • both teams"){$0.at+$0.ht}
        line("Free throw attempts • home minus away"){$0.neutral ? nil:$0.ht-$0.at}
    }
}
struct OfficialPanel:View {
    @ObservedObject var s:Store
    let g:Game
    let printing:Bool
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            HStack{
                Label("Officials",systemImage:"person.3.fill").font(.title3.bold())
                Spacer()
                if !printing {
                    Link("NBA assignments",destination:URL(string:"https://official.nba.com/referee-assignments/")!)
                    Toggle("Adjust margin",isOn:$s.refAdjust).toggleStyle(.switch).tint(lime)
                }else{Text(s.refAdjust ? "Adjustment on":"Adjustment off").foregroundStyle(lime)}
            }
            Text(s.refs.isEmpty ? "Assignment pending • Check the NBA listing on game day.":s.refs.joined(separator:"    /    ")).bold()
            if let m=s.model(g){
                let off=m.pick(s.mode,s.trial,false).shifted(s.lineupShift(g))
                let on=off.shifted(m.ref)
                Text(String(format:"Home margin  %+.2f points",m.ref)+"    •    "+g.home.abbr+" win   Off "+pct(1-off.win)+"   /   On "+pct(1-on.win)).foregroundStyle(sky)
                if !s.refs.isEmpty {
                    Text(s.refs.map{$0+"  "+String(m.counts[$0] ?? 0)}.joined(separator:"    •    ")+"   prior non-neutral games").font(.caption).foregroundStyle(dim)
                }
            }
            Text("Inspecting a name leaves the forecast unchanged. The optional adjustment uses past home margins relative to expectations, with a 40-game minimum per official and a 1-point cap.").font(.caption).foregroundStyle(dim)
            Divider()
            HStack {
                Text("CALL HABITS").tagText()
                Spacer()
                if !printing {
                    Picker("Inspect",selection:$s.inspect){
                        Text("Assigned crew").tag("")
                        ForEach(s.refs,id:\.self){Text($0).tag($0)}
                        Divider()
                        ForEach(s.refNames.filter{!s.refs.contains($0)},id:\.self){Text($0).tag($0)}
                    }.frame(width:260)
                } else {Text(s.inspect.isEmpty ? "Assigned crew":s.inspect)}
            }
            if !s.inspect.isEmpty && !s.refs.contains(s.inspect){Text("Exploring "+s.inspect+" • Not assigned in the feed. Forecast unchanged.").foregroundStyle(sky)}
            if !s.refs.isEmpty || !s.inspect.isEmpty {
                let shown=s.inspect.isEmpty ? s.refs:[s.inspect]
                HStack(alignment:.top,spacing:10){ForEach(shown,id:\.self){card($0)}}
                Text("Calls credited to each official in the NBA play-by-play, \(CallTally.season) regular season. They show how often someone makes a call, not whether it was right.").font(.caption).foregroundStyle(dim)
                Divider()
                Text("LAST TWO MINUTE REPORTS").tagText()
                Text(LateReview.summary(shown,g.key) ?? "No reviewed close games in the archive.").bold()
                Text("NBA grades of close finishes since 2020–21. The archive ends in May 2025. Grades apply to the whole crew, so they do not rate one official.").font(.caption).foregroundStyle(dim)
                Divider()
                HStack{Text("GAME TOTALS");Spacer();Text("SELECTED").frame(width:90);Text("GAMES").frame(width:68);Text("OTHERS").frame(width:84);Text("GAMES").frame(width:68)}.tagText()
                ForEach(s.study){r in
                    HStack{
                        Text(r.id);Spacer()
                        Text(r.observed).bold().foregroundStyle(r.n<20 ? dim:lime).frame(width:90)
                        Text(String(r.n)+(r.n<20 ? "*":"")).frame(width:68)
                        Text(r.other).frame(width:84)
                        Text(String(r.base)).frame(width:68)
                    }
                }
                Text("Up to five seasons before game day. Archive through Dec 26, 2026 plus locally collected finals. Crew includes games worked by any listed member, once. Others excludes those games. * Fewer than 20 games. Positive team differences mean more fouls charged to that team.").font(.caption).foregroundStyle(dim)
            }else{Text("Choose an official to explore their history while the assignment is pending.").foregroundStyle(dim)}
            Text("Game totals reflect teams, opponents and all officials. They do not establish bias.").font(.caption).foregroundStyle(dim)
            if !printing {
                HStack {
                    Link("NBAstuffer splits",destination:URL(string:"https://www.nbastuffer.com/2026-2027-nba-referee-stats/")!)
                    Link("Attributed calls",destination:URL(string:"https://www.donaghyeffect.com/nba/referees")!)
                    Link("Playoff study",destination:URL(string:"https://arxiv.org/abs/2210.13687")!)
                    Link("Crowd study",destination:URL(string:"https://journals.sagepub.com/doi/10.1177/15270025211073337")!)
                }.font(.callout)
            }
        }.card()
    }
    func card(_ name:String)->some View {
        VStack(alignment:.leading,spacing:7){
            Text(name).font(.headline).lineLimit(1).minimumScaleFactor(0.75)
            if let c=CallTally.named(name) {
                let t=Traits([c]),avg=CallTally.league,small=c.games<20
                let verdict=small ? "Small sample":Traits.verdict(t.fouls,avg.fouls)
                let plain=small || verdict=="About average"
                Text(verdict).font(.callout.bold()).foregroundStyle(plain ? .white:ink)
                    .padding(.horizontal,9).padding(.vertical,4).background(plain ? Color.white.opacity(0.14):.white,in:Capsule())
                HStack{Text("\(c.games) GAMES");Spacer();Text("LEAGUE").frame(width:58,alignment:.trailing)}.tagText()
                trait("Fouls per game",num(t.fouls),num(avg.fouls))
                trait("Shooting fouls",pct(t.shooting),pct(avg.shooting))
                trait("Technicals per game",String(format:"%.2f",t.technicals),String(format:"%.2f",avg.technicals))
                trait("Travels per game",String(format:"%.2f",t.travels),String(format:"%.2f",avg.travels))
            } else {Text("No \(CallTally.season) call data").foregroundStyle(dim)}
        }.padding(12).frame(maxWidth:.infinity,alignment:.topLeading).background(ink,in:RoundedRectangle(cornerRadius:11))
    }
    func trait(_ label:String,_ value:String,_ league:String)->some View {
        HStack(spacing:4){
            Text(label).lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength:2)
            Text(value).bold()
            Text(league).foregroundStyle(dim).frame(width:58,alignment:.trailing)
        }.font(.callout).accessibilityElement(children:.ignore).accessibilityLabel("\(label) \(value), league \(league)")
    }
}

extension Whistle {
    static func finished(_ data:J)->Whistle? {
        let c=data["header"]["competitions"].first,teams=c["competitors"].list
        let year=data["header"]["season"]["year"].n
        let type=data["header"]["season"]["type"].n
        let names=data["gameInfo"]["officials"].list.map{$0["displayName"].str}.filter{!$0.isEmpty}
        guard c["status"]["type"]["name"].str=="STATUS_FINAL",!names.isEmpty,year>0,[2,3,5].contains(type),
              !c["id"].str.isEmpty,let date=stamp(c["date"].str),let day=Int(dayKey(date)),
              let a=teams.first(where:{$0["homeAway"].str=="away"}),let h=teams.first(where:{$0["homeAway"].str=="home"}) else{return nil}
        func stats(_ t:J)->(Double,Double)? {
            guard let row=data["boxscore"]["teams"].list.first(where:{$0["team"]["id"].str==t["id"].str}) else{return nil}
            let s=row["statistics"].list
            guard let fouls=s.first(where:{$0["name"].str=="fouls"})?["displayValue"].str,
                  let shots=s.first(where:{$0["name"].str=="freeThrowsMade-freeThrowsAttempted"})?["displayValue"].str,
                  let n=Double(fouls),let last=shots.split(separator:"-").last,let count=Double(last) else{return nil}
            return (n,count)
        }
        guard let x=stats(a),let y=stats(h) else{return nil}
        let cup=c["notes"].list.contains{$0["headline"].str.contains("Cup")}
        return Whistle(date:day,year:year,id:c["id"].str,kind:type==2 ? (cup ? "C":"R"):"P",venue:data["gameInfo"]["venue"]["id"].str,a:a["id"].str,h:h["id"].str,homeWin:h["score"].n>a["score"].n,neutral:c["neutralSite"].yes,af:x.0,at:x.1,hf:y.0,ht:y.1,names:names)
    }
}
extension Store {
    func ingest(_ new:[Whistle]){
        let items=new.filter{$0.date>20261226}
        guard !items.isEmpty else{return}
        var known=Set(whistles.map{$0.id})
        let add=items.filter{known.insert($0.id).inserted}
        guard !add.isEmpty else{return}
        whistles+=add
        do{try store(whistles.filter{$0.date>20261226},"officials.json")}catch{self.error=error.localizedDescription}
        updateStudy()
    }
    func withCrews(_ data:[ResultRow])->[ResultRow]{
        let extra=Dictionary(whistles.filter{$0.date>20261226 && $0.kind != "P"}.map{($0.id,$0.names)},uniquingKeysWith:{a,_ in a})
        return data.map{row in
            var copy=row
            if let names=extra[row.id]{copy.crew=names}
            return copy
        }
    }
}
