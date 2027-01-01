import SwiftUI

let lime=Color(red:0.79,green:0.95,blue:0.39)
let sky=Color(red:0.39,green:0.78,blue:1)
let ember=Color(red:0.93,green:0.42,blue:0.22)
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
@main struct Courtside:App {
    @StateObject var s=Store()
    var body:some Scene {
        Window("Fieldline NBA",id:"nba"){
            Root(s:s).preferredColorScheme(.dark).frame(minWidth:1010,minHeight:600)
        }.defaultSize(width:1240,height:780)
    }
}
struct Root:View {
    @ObservedObject var s:Store
    var body:some View {
        HStack(spacing:0){
            VStack(alignment:.leading,spacing:16){
                Label("Fieldline  /  NBA",systemImage:"basketball.fill").font(.title2.bold()).foregroundStyle(lime)
                ForEach(0..<3,id:\.self){i in
                    Button {s.page=i} label:{
                        Label(["Matchups","Season replay","Saved picks"][i],systemImage:["square.grid.2x2","chart.xyaxis.line","bookmark"][i]).font(.headline).foregroundStyle(s.page==i ? lime:.white)
                    }.buttonStyle(.plain)
                }
                Picker("History",selection:$s.mode){ForEach(WindowMode.allCases,id:\.self){Text($0.rawValue).tag($0)}}.labelsHidden()
                Toggle("Experimental load",isOn:$s.trial).toggleStyle(.switch).tint(sky).help("Test short rest, three in four and four in six")
                HStack{
                    Button {shift(-1)} label:{Image(systemName:"chevron.left")}
                    DatePicker("Schedule",selection:$s.date,displayedComponents:.date).labelsHidden()
                    Button {shift(1)} label:{Image(systemName:"chevron.right")}
                }
                HStack{Text("SCHEDULE  ·  ET").tagText();Spacer();Button("Today"){s.date=slateDay()}}
                ScrollView {
                    ForEach(s.games){g in
                        Button {s.page=0;s.id=g.id} label:{
                            VStack(alignment:.leading,spacing:6){
                                HStack{if s.isGold(g){Image(systemName:"sparkles").foregroundStyle(gold)};Text(g.away.abbr+"   @   "+g.home.abbr).font(.headline)}
                                Text(g.label).font(.caption).foregroundStyle(g.state=="in" ? lime:dim)
                            }.padding(11).frame(maxWidth:.infinity,alignment:.leading)
                            .background(s.id==g.id ? lime.opacity(0.13):ink,in:RoundedRectangle(cornerRadius:10))
                        }.buttonStyle(.plain)
                    }
                }
                Button(s.syncing ? s.syncText:"Sync season results"){Task{await s.syncYear(s.game?.year ?? s.archive.years.first ?? 2027)}}.disabled(s.syncing)
                Text("ESPN  •  Local tip times").font(.caption).foregroundStyle(dim)
            }.padding(16).frame(width:237).background(panel)
            VStack(spacing:0){
                if s.page==0 {
                HStack(spacing:12){
                    Toggle("Live",isOn:$s.live).tint(lime)
                    Toggle("Actual",isOn:$s.actual).tint(.orange).onChange(of:s.actual){_,on in if on && s.game?.state=="in" {s.live=true}}
                    Toggle("Refs",isOn:$s.crew).tint(lime)
                    Toggle("Lineup",isOn:$s.lineup).tint(sky).disabled(s.game?.state=="post")
                    Spacer()
                    if let g=s.game {
                        Button(s.picks.contains{$0.id==g.id} ? "Saved":"Save pick"){s.save(g)}.disabled(!s.canSave(g))
                    }
                    Button {s.revision+=1} label:{Image(systemName:"arrow.clockwise")}.help("Refresh schedule and matchup")
                    Menu("JPEG"){
                        Button("Save JPEG…"){export(false)}
                        Button("Share JPEG…"){export(true)}
                    }.frame(width:90).disabled(s.game==nil || s.checked==nil)
                }.toggleStyle(.switch).padding(15)
                Divider()
                if !s.notice.isEmpty {Text(s.notice).foregroundStyle(dim).padding(7)}
                if let g=s.game {
                    ScrollView {Report(s:s,g:g,printing:false).padding(20)}.id(g.id)
                }else{Spacer()}
                } else {
                    ScrollView {if s.page==1 {ReplayPage(s:s).padding(20)} else {PicksPage(s:s).padding(20)}}
                }
            }
        }.background(ink).foregroundStyle(.white)
        .task(id:"\(pickedKey(s.date))-\(s.revision)"){
            if let g=s.game, !g.date.isEmpty {s.checked=nil}
            s.games=[];s.engine=nil
            await s.load()
        }
        .task(id:"\(s.game?.id ?? "")-\(s.revision)"){if let g=s.game {await s.detail(g)}}
        .task(id:"\(s.game?.id ?? "")-\(s.live)-\(s.revision)"){await s.poll()}
        .alert("Fieldline NBA",isPresented:Binding(get:{!s.error.isEmpty},set:{_ in s.error=""})){Button("OK") {s.error=""}} message:{Text(s.error)}
    }
    func shift(_ n:Int){s.date=Calendar.current.date(byAdding:.day,value:n,to:s.date) ?? slateDay()}
    @MainActor func export(_ share:Bool){
        guard let window=NSApp.mainWindow,let g=s.game else{return}
        do{
            let data=try DashboardJPEG.encode(Report(s:s,g:g,printing:true).padding(28).frame(width:1040).fixedSize(horizontal:false,vertical:true).foregroundStyle(.white).background(ink))
            try DashboardJPEG.present(data,filename:"Fieldline-NBA-\(g.away.abbr)-at-\(g.home.abbr)-\(pickedKey(s.date))-\(Int(Date().timeIntervalSince1970)).jpg",share:share,window:window,store:s)
        }catch{s.error=error.localizedDescription}
    }
}
