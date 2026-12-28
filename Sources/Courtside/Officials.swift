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
        func line(_ label:String,_ percent:Bool=false,_ measure:(Whistle)->Double?){
            let x=withRef.compactMap(measure),y=others.compactMap(measure)
            func display(_ list:[Double])->String {
                if list.isEmpty{return "—"}
                let value=list.reduce(0,+)/Double(list.count)
                return percent ? pct(value):num(value)
            }
            rows.append(RefStat(id:label,observed:display(x),other:display(y),n:x.count,base:y.count))
        }
        line("01   Home wins • non-neutral",true){$0.neutral ? nil:($0.homeWin ? 1:0)}
        for t in [game.away,game.home] {
            line("02   "+t.abbr+" fouls minus opponent"){r in r.a==t.id ? r.af-r.hf:r.h==t.id ? r.hf-r.af:nil}
        }
        for (k,label) in [("R","Regular season"),("C","NBA Cup"),("P","Play-in & playoffs")] {
            line("03   "+label+" • fouls"){r in r.kind==k ? r.fouls:nil}
        }
        line("04   This venue • home wins",true){r in r.venue==game.venueID && !r.neutral ? (r.homeWin ? 1:0):nil}
        line("05   Free throw attempts • both teams"){$0.at+$0.ht}
        line("        Home minus away attempts"){$0.neutral ? nil:$0.ht-$0.at}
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
                Text("FIVE REFEREE COMPARISONS").tagText()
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
                HStack{Text("PER GAME");Spacer();Text("SELECTED").frame(width:90);Text("GAMES").frame(width:68);Text("OTHERS").frame(width:84);Text("GAMES").frame(width:68)}.tagText()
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
            Text("Game totals reflect teams, opponents and all officials. They do not identify who made a call or establish bias.").font(.caption).foregroundStyle(dim)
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
