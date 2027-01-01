import Foundation

enum WindowMode:String,CaseIterable,Codable {
    case current="Current season",all="All history",adaptive="Adaptive"
    var span:Int {self == .current ? 1:100}
}
func seasonLabel(_ year:Int)->String {"\(year-1)–\(String(year).suffix(2))"}
func stamp(_ value:String)->Date? {ISO8601DateFormatter().date(from:value.count==17 ? value.replacingOccurrences(of:"Z",with:":00Z"):value)}
func ordinal(_ key:Int)->Int {
    let y=key/10000,m=(key/100)%100,d=key%100
    let a=(14-m)/12,b=y+4800-a
    return d+(153*(m+12*a-3)+2)/5+365*b+b/4-b/100+b/400
}
struct ResultRow:Codable,Identifiable {
    let date,season:Int
    let id,away,home:String
    let a,h:Int
    let neutral:Bool
    let pace:Double
    var crew:[String]
    static func archive()->[Self] {
        let path=Bundle.main.url(forResource:"courts",withExtension:"tsv") ?? URL(fileURLWithPath:"courts.tsv")
        let s=(try? String(contentsOf:path,encoding:.utf8)) ?? ""
        return s.split(separator:"\n").compactMap{line in
            let v=line.split(separator:"\t",omittingEmptySubsequences:false)
            guard v.count==10,let date=Int(v[0]),let y=Int(v[1]),let a=Int(v[5]),let h=Int(v[6]),a>0,h>0,a != h else{return nil}
            return Self(date:date,season:y,id:String(v[2]),away:String(v[3]),home:String(v[4]),a:a,h:h,neutral:v[7]=="1",pace:Double(v[8]) ?? 0,crew:v[9].split(separator:"|").map(String.init))
        }
    }
}
struct Rating {
    var attack=0.0,stop=0.0,speed=0.0
    var dates=[Int]()
    func load(_ today:Int)->Double {
        let recent=dates.map{today-$0}
        return (recent.contains(1) ? 1.4:0)+(recent.filter{$0<=3}.count>=2 ? 0.7:0)+(recent.filter{$0<=5}.count>=3 ? 0.45:0)
    }
}
struct Estimate:Codable {
    var a,h,pace:Double
    var win:Double {Projection.chance(a-h,13)}
    var confidence:Double {max(win,1-win)}
    var leader:Bool {a>h}
    func shifted(_ homeEdge:Double)->Self {Self(a:a-homeEdge/2,h:h+homeEdge/2,pace:pace)}
}
struct Ratings {
    var teams=[String:Rating]()
    var league=106.0,tempo=94.0,year=0
    let fast:Bool
    mutating func advance(_ y:Int){
        if y==year{return}
        for key in teams.keys {
            let carry=fast ? 0.32:0.56
            teams[key]!.attack*=carry;teams[key]!.stop*=carry;teams[key]!.speed*=carry
            teams[key]!.dates=[]
        }
        if year==0 {league=y>=2021 ? 112:106;tempo=y>=2018 ? 100:94}
        year=y
    }
    func estimate(_ away:String,_ home:String,_ neutral:Bool)->Estimate {
        let x=teams[away] ?? Rating(),y=teams[home] ?? Rating()
        let pace=tempo+(x.speed+y.speed)/2
        let edge=neutral ? 0.0:1.1
        return Estimate(a:(league+x.attack-y.stop)*pace/100-edge,h:(league+y.attack-x.stop)*pace/100+edge,pace:pace)
    }
    mutating func record(_ r:ResultRow){
        var x=teams[r.away] ?? Rating(),y=teams[r.home] ?? Rating()
        let pred=estimate(r.away,r.home,r.neutral)
        let p=(72...130).contains(r.pace) ? r.pace:pred.pace
        let edge=r.neutral ? 0.0:1.1
        let a=Double(r.a)+edge,h=Double(r.h)-edge
        let ea=min(26,max(-26,a*100/p-(league+x.attack-y.stop)))
        let eh=min(26,max(-26,h*100/p-(league+y.attack-x.stop)))
        let k=fast ? 0.105:0.053
        x.attack+=k*ea;x.stop-=k*eh;y.attack+=k*eh;y.stop-=k*ea
        x.speed+=0.09*(p-tempo-x.speed);y.speed+=0.09*(p-tempo-y.speed)
        league+=0.006*((a+h)*50/p-league);tempo+=0.006*(p-tempo)
        let day=ordinal(r.date)
        x.dates=Array((x.dates+[day]).suffix(4));y.dates=Array((y.dates+[day]).suffix(4))
        teams[r.away]=x; teams[r.home]=y
    }
}
struct Panel {
    var forecasts:[WindowMode:Estimate]
    let rest,ref:Double
    let counts:[String:Int]
    let ready:Bool
    func pick(_ mode:WindowMode,_ exp:Bool,_ refs:Bool)->Estimate {
        forecasts[mode]!.shifted((exp ? rest:0)+(refs ? ref:0))
    }
    func golden(_ mode:WindowMode,_ exp:Bool,_ refs:Bool)->Bool {
        let f=pick(mode,exp,refs)
        guard ready,f.confidence>=0.7 else{return false}
        if refs && (!golden(mode,false,false) || f.leader != pick(mode,false,false).leader) {return false}
        // Adaptive alone is overconfident at 70%, so All history must agree in every mode.
        return [mode,.all].allSatisfy{m in
            let p=pick(m,false,refs)
            return p.confidence>=0.7 && p.leader==f.leader
        }
    }
}
struct Review {
    var n=0,hits=0,errors=0.0,totalError=0.0
    mutating func add(_ p:Estimate,_ r:ResultRow){
        guard p.win != 0.5 else{return}
        n+=1
        if p.leader==(r.a>r.h){hits+=1}
        errors+=pow(p.win-(r.a>r.h ? 1:0),2)
        totalError+=abs(p.a+p.h-Double(r.a+r.h))
    }
    var rate:String {n==0 ? "—":pct(Double(hits)/Double(n))}
    var brier:String {n==0 ? "—":String(format:"%.4f",errors/Double(n))}
}
struct ReplaySummary {
    static let bands=["50–59%","60–69%","70–79%","80% and up"]
    var games=0,all=Review(),gold=Review()
    var byChance=Array(repeating:Review(),count:4)
    var byHistory=[WindowMode:Review]()
    init(_ rows:[(Panel,ResultRow)],_ mode:WindowMode){
        games=rows.count
        for (m,r) in rows {
            let p=m.pick(mode,false,false)
            all.add(p,r)
            if m.golden(mode,false,false){gold.add(p,r)}
            byChance[p.confidence<0.6 ? 0:p.confidence<0.7 ? 1:p.confidence<0.8 ? 2:3].add(p,r)
            for other in WindowMode.allCases {byHistory[other,default:Review()].add(m.pick(other,false,false),r)}
        }
    }
}
struct SeasonEngine {
    var states=[WindowMode:Ratings]()
    var refs=[String:(Int,Double)]()
    init(_ archive:[ResultRow],year:Int){
        for m in WindowMode.allCases {
            var state=Ratings(fast:m == .adaptive)
            for r in archive where r.season<year && r.season>year-m.span {
                state.advance(r.season)
                if m == .all {recordRefs(r,state.estimate(r.away,r.home,r.neutral))}
                state.record(r)
            }
            state.advance(year);states[m]=state
        }
    }
    mutating func recordRefs(_ r:ResultRow,_ p:Estimate){
        if r.neutral{return}
        let residual=max(-25,min(25,Double(r.h-r.a)-(p.h-p.a)))
        for name in r.crew {
            let old=refs[name] ?? (0,0)
            refs[name]=(old.0+1,old.1+residual)
        }
    }
    func panel(_ away:String,_ home:String,_ day:Int,_ neutral:Bool,_ crew:[String])->Panel{
        let a=states[.all]!.teams[away] ?? Rating(),h=states[.all]!.teams[home] ?? Rating()
        let rest=a.load(ordinal(day))-h.load(ordinal(day))
        var offset=0.0,counts=[String:Int]()
        for name in crew {
            let (n,v)=refs[name] ?? (0,0)
            counts[name]=n
            if n>=40 {offset+=max(-1,min(1,v/Double(n+200)))}
        }
        return Panel(forecasts:states.mapValues{$0.estimate(away,home,neutral)},rest:rest,ref:neutral ? 0:offset/Double(max(1,crew.count)),counts:counts,ready:a.dates.count>=4 && h.dates.count>=4)
    }
    mutating func record(_ r:ResultRow) {
        recordRefs(r,states[.all]!.estimate(r.away,r.home,r.neutral))
        for m in WindowMode.allCases {states[m]!.record(r)}
    }
}
struct Archive {
    var rows:[ResultRow]
    init(_ base:[ResultRow]=ResultRow.archive()){rows=base}
    var years:[Int]{Array(Set(rows.map{$0.season})).sorted(by:>)}
    mutating func merge(_ new:[ResultRow]){
        var ids=Set(rows.map{$0.id})
        let extra=new.filter{ids.insert($0.id).inserted}
        if !extra.isEmpty {rows+=extra;rows.sort{($0.date,$0.id)<($1.date,$1.id)}}
    }
    func prior(_ year:Int,_ day:Int)->SeasonEngine {
        var engine=SeasonEngine(rows,year:year)
        for r in rows where r.season==year && r.date<day {engine.record(r)}
        return engine
    }
    func replay(_ years:[Int])->[(Panel,ResultRow)] {
        var output=[(Panel,ResultRow)]()
        for year in years {
            var engine=SeasonEngine(rows,year:year)
            let days=Dictionary(grouping:rows.filter{$0.season==year},by:{$0.date})
            for day in days.keys.sorted(){
                for r in days[day]! {output.append((engine.panel(r.away,r.home,r.date,r.neutral,r.crew),r))}
                for r in days[day]! {engine.record(r)}
            }
        }
        return output
    }
}
