import SwiftUI

let lime=Color(red:0.79,green:0.95,blue:0.39)
let sky=Color(red:0.39,green:0.78,blue:1)
let ink=Color(red:0.064,green:0.078,blue:0.10)
let panel=Color(red:0.116,green:0.14,blue:0.175)
let dim=Color(white:0.73)
func pct(_ p:Double)->String {String(format:"%.1f%%",100*p)}
func num(_ p:Double)->String {String(format:"%.1f",p)}
extension View {
    func card()->some View {padding(16).frame(maxWidth:.infinity,alignment:.leading).background(panel,in:RoundedRectangle(cornerRadius:15))}
    func tagText()->some View {font(.caption.bold()).tracking(1.1).foregroundStyle(dim)}
}
@MainActor final class Store:ObservableObject {
    let feed:Feed
    init(feed:Feed=Feed()){
        self.feed=feed
        let data=Archive()
        archive=data;originalIDs=Set(data.rows.map{$0.id})
        whistles=Whistle.read()
        if !feed.local {restore()}
    }
    let originalIDs:Set<String>
    var whistles:[Whistle]
    @Published var refNames=[String]()
    @Published var archive:Archive
    @Published var engine:SeasonEngine?
    @Published var study=[RefStat]()
    @Published var inspect="" {didSet{updateStudy()}}
    func updateStudy(){
        guard let g=game else{study=[];return}
        let names=inspect.isEmpty ? refs:[inspect]
        study=names.isEmpty ? []:RefStudy(whistles,g,names).rows
    }
    @Published var mode=WindowMode(rawValue:UserDefaults.standard.string(forKey:"nbaHistory") ?? "") ?? .all {
        didSet{UserDefaults.standard.set(mode.rawValue,forKey:"nbaHistory")}
    }
    @Published var page=0
    @Published var trial=false
    @Published var lineup=false
    @Published var refAdjust=false
    @Published var absent=[String:Bool]()
    @Published var picks=[Saved]()
    @Published var syncing=false
    @Published var syncText=""
    @Published var loaded=""
    var locked=false
    @Published var date=slateDay()
    @Published var games=[Game]()
    @Published var id=""
    @Published var live=false
    @Published var actual=false
    @Published var crew=true {didSet{if !crew {refAdjust=false}}}
    @Published var all=false
    @Published var error=""
    @Published var notice=""
    @Published var summary=J(NSNull())
    @Published var away=Form(); @Published var home=Form()
    @Published var checked:Date?
    @Published var revision=0
    var game:Game? {games.first{$0.id==id}}
    func load() async {
        notice="Loading schedule…"
        do {
            let rows=try await feed.games(date)
            try Task.checkCancellation()
            games=rows
            for g in rows {grade(g)}
            if let first=rows.first {engine=archive.prior(first.year,first.key)}
            if game==nil {id=rows.first(where:{$0.state=="in"})?.id ?? rows.first(where:{$0.home.abbr=="GS" || $0.away.abbr=="GS"})?.id ?? rows.first?.id ?? ""}
            notice=rows.isEmpty ? "No games scheduled for this date.":""
        }catch{if !Task.isCancelled {notice=error.localizedDescription}}
    }
    func detail(_ g:Game) async {
        away=Form();home=Form();summary=J(NSNull());checked=nil;loaded="";absent=[:];inspect=""
        let day=g.key
        refNames=Array(Set(whistles.filter{$0.year>=g.year-4 && $0.date<day}.flatMap{$0.names})).sorted()
        notice="Loading matchup…"
        do {
            async let a=feed.form(g.away,g)
            async let h=feed.form(g.home,g)
            let box=try? await feed.get("summary?event="+g.id)
            let (x,y)=try await (a,h)
            try Task.checkCancellation()
            if !(x.finals+y.finals).isEmpty {
                archive.merge(x.finals+y.finals)
                engine=archive.prior(g.year,g.key)
            }
            summary=box ?? J(NSNull());away=x;home=y;checked=Date();updateStudy()
            notice="Loading recent box scores…"
            async let a1=feed.fill(x,g.away)
            async let h1=feed.fill(y,g.home)
            let (u,v)=await (a1,h1)
            try Task.checkCancellation()
            away=u;home=v
            ingest(u.whistles+v.whistles+[Whistle.finished(summary)].compactMap{$0})
            if !(x.finals+y.finals).isEmpty {
                archive.rows=withCrews(archive.rows)
                engine=archive.prior(g.year,g.key)
            }
            loaded=g.id;notice=box==nil ? "Game details unavailable. Try Refresh.":""
        }catch{if !Task.isCancelled {notice=error.localizedDescription}}
    }
    func poll() async {
        while live,let g=game,g.state != "post" {
            do {
                try await Task.sleep(for:.seconds(g.interval))
                async let refresh=feed.get("summary?event="+g.id)
                let rows=try await feed.games(date)
                guard rows.contains(where:{$0.id==g.id}) else{throw PlayError.bad("Game unavailable")}
                let data=try? await refresh
                try Task.checkCancellation()
                let old=refs
                games=rows;checked=Date()
                summary=data ?? J(NSNull())
                if let finished=Whistle.finished(summary){ingest([finished])}
                if refs != old {updateStudy()}
                for row in rows {grade(row)}
                notice=data==nil ? "Box score unavailable • Scoreboard updated":""
            }catch{if Task.isCancelled{return};notice="Refresh failed • Showing last snapshot"}
        }
    }
}
