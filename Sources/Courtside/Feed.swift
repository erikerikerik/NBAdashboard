import SwiftUI

enum PlayError:LocalizedError {
    case bad(String)
    var errorDescription:String? {switch self {case .bad(let message):return message}}
}
struct J {
    var raw:Any
    init(_ value:Any){raw=value}
    subscript(_ key:String)->J {J((raw as? [String:Any])?[key] ?? NSNull())}
    var list:[J] {(raw as? [Any] ?? []).map(J.init)}
    var str:String {raw as? String ?? (raw as? NSNumber)?.stringValue ?? ""}
    var val:Double {Double(str) ?? 0}
    var n:Int {Int(val)}
    var yes:Bool {raw as? Bool ?? false}
    var first:J {list.first ?? J(NSNull())}
}
func dayKey(_ date:Date)->String {
    let f=DateFormatter()
    f.locale=Locale(identifier:"en_US_POSIX")
    f.timeZone=TimeZone(identifier:"America/New_York")
    f.dateFormat="yyyyMMdd"
    return f.string(from:date)
}
// A picked date is a calendar day on this Mac. Converting it to Eastern time would skip ahead a day in the evening out West.
func pickedKey(_ date:Date,_ zone:TimeZone = .current)->String {
    var c=Calendar(identifier:.gregorian);c.timeZone=zone
    let d=c.dateComponents([.year,.month,.day],from:date)
    return String(format:"%04d%02d%02d",d.year!,d.month!,d.day!)
}
// The NBA day rolls over at 5 a.m. Eastern, after the last West Coast final. Returns local noon.
func slateDay(_ now:Date=Date(),_ zone:TimeZone = .current)->Date {
    let key=Int(dayKey(now.addingTimeInterval(-5*3600))) ?? 0
    var c=Calendar(identifier:.gregorian);c.timeZone=zone
    return c.date(from:DateComponents(year:key/10000,month:key/100%100,day:key%100,hour:12)) ?? now
}
struct Team {
    let id,abbr,name:String
    let score:Int
    let quarters:[Int]
    init(_ row:J){
        id=row["id"].str
        abbr=row["team"]["abbreviation"].str
        name=row["team"]["displayName"].str
        score=row["score"].n
        quarters=row["linescores"].list.map{$0["value"].n}
    }
}
struct Game:Identifiable {
    let id,date,state,label,venue:String
    let away,home:Team
    let year,period:Int
    let clock:Double
    let key:Int
    let neutral,regular:Bool;let venueID:String
    init?(_ row:J){
        let c=row["competitions"].first, teams=c["competitors"].list, st=row["status"]
        guard let a=teams.first(where:{$0["homeAway"].str=="away"}),let h=teams.first(where:{$0["homeAway"].str=="home"}) else{return nil}
        away=Team(a);home=Team(h);id=row["id"].str;date=row["date"].str
        state=st["type"]["state"].str;year=row["season"]["year"].n
        period=st["period"].n;clock=st["clock"].val
        venueID=c["venue"]["id"].str
        regular=row["season"]["type"].n==2 && c["type"]["abbreviation"].str != "CC" && !c["notes"].list.contains{$0["headline"].str.contains("Cup Championship")}
        neutral=c["neutralSite"].yes;venue=c["venue"]["fullName"].str
        let stamp=ISO8601DateFormatter().date(from:date.replacingOccurrences(of:"Z",with:date.count==17 ? ":00Z":"Z"))
        key=stamp.map{Int(dayKey($0)) ?? 0} ?? 0
        label=state=="pre" && st["type"]["name"].str=="STATUS_SCHEDULED" ? (stamp?.formatted(date:.abbreviated,time:.shortened) ?? date) : st["type"]["shortDetail"].str
    }
}
struct Line {
    let id,name:String
    let pts,reb,ast,three,minutes,fouls:Int
}
func players(_ data:J,_ team:String)->[Line] {
    guard let box=data["boxscore"]["players"].list.first(where:{$0["team"]["id"].str==team}) else{return []}
    let stats=box["statistics"].first,labels=stats["labels"].list.map{$0.str}
    return stats["athletes"].list.compactMap{row in
        let a=row["athlete"],values=row["stats"].list
        func get(_ key:String)->Int {
            guard let i=labels.firstIndex(of:key),i<values.count else{return 0}
            return Int(values[i].str.components(separatedBy:"-")[0]) ?? 0
        }
        guard !row["didNotPlay"].yes,!values.isEmpty,get("MIN")>0 || get("PTS")>0 else{return nil}
        return Line(id:a["id"].str,name:a["displayName"].str,pts:get("PTS"),reb:get("REB"),ast:get("AST"),three:get("3PT"),minutes:get("MIN"),fouls:get("PF"))
    }
}
struct Form {
    var whistles=[Whistle]()
    var finals=[ResultRow]()
    var scores=[(Double,Double)]()
    var ids=[String]()
    var logs=[String:[Line]]()
    var first=[String:Int]()
    var windows=[0,0,0,0,0]
    var boxes=0
    var samples=0
    var back=false
    var offense:Double {scores.reduce(0){$0+$1.0}/Double(max(1,scores.count))}
    var defense:Double {scores.reduce(0){$0+$1.1}/Double(max(1,scores.count))}
    mutating func add(_ data:J,team:String){
        if let w=Whistle.finished(data){whistles.append(w)}
        let lines=players(data,team)
        guard !lines.isEmpty else{return}
        boxes+=1
        for l in lines {logs[l.id,default:[]].append(l)}
        if let play=data["plays"].list.first(where:{$0["scoringPlay"].yes && $0["scoreValue"].n>0}),play["period"]["number"].n==1 {
            samples+=1
            if play["team"]["id"].str==team {
                first[play["participants"].first["athlete"]["id"].str,default:0]+=1
            }
            let parts=play["clock"]["displayValue"].str.split(separator:":").compactMap{Int($0)}
            if parts.count==2 {
                let elapsed=720-parts[0]*60-parts[1]
                windows[min(4,max(0,elapsed/15))]+=1
            }
        }
    }
}
actor Feed {
    nonisolated let local:Bool
    let fixture:((String)throws->Data)?
    init(fixture:((String)throws->Data)?=nil){self.fixture=fixture;local=fixture != nil}
    var cache=[String:J]()
    func get(_ path:String,keep:Bool=false) async throws->J {
        if let hit=cache[path]{return hit}
        if let fixture {return J(try JSONSerialization.jsonObject(with:fixture(path)))}
        let url=URL(string:"https://site.api.espn.com/apis/site/v2/sports/basketball/nba/"+path)!
        let (bytes,response)=try await URLSession.shared.data(for:URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:16))
        guard (response as? HTTPURLResponse)?.statusCode==200 else{throw PlayError.bad("ESPN feed unavailable. Try Refresh.")}
        let value=J(try JSONSerialization.jsonObject(with:bytes))
        if keep {if cache.count>=60 {cache.removeAll()};cache[path]=value}
        return value
    }
    func games(_ date:Date) async throws->[Game]{
        let board=try await get("scoreboard?dates="+pickedKey(date))
        guard board["events"].raw is [Any] else{throw PlayError.bad("Schedule unavailable.")}
        return board["events"].list.compactMap(Game.init)
    }
    func form(_ t:Team,_ g:Game) async throws->Form {
        var f=Form()
        let schedule=try await get("teams/\(t.id)/schedule?season=\(g.year)")
        let events=schedule["events"].list.filter{$0["date"].str<g.date && $0["competitions"].first["status"]["type"]["completed"].yes}.sorted{$0["date"].str>$1["date"].str}
        for e in events {
            let c=e["competitions"].first
            let teams=c["competitors"].list
            if let time=stamp(e["date"].str),let day=Int(dayKey(time)),day>20261226,
               let a=teams.first(where:{$0["homeAway"].str=="away"}),let h=teams.first(where:{$0["homeAway"].str=="home"}),
               a["score"]["value"].n>0,h["score"]["value"].n>0,
               !c["notes"].list.contains(where:{$0["headline"].str.contains("Cup Championship")}) {
                f.finals.append(ResultRow(date:day,season:g.year,id:e["id"].str,away:a["id"].str,home:h["id"].str,a:a["score"]["value"].n,h:h["score"]["value"].n,neutral:c["neutralSite"].yes,pace:0,crew:[]))
            }
        }
        for e in events.prefix(15) {
            let teams=e["competitions"].first["competitors"].list
            guard let a=teams.first(where:{$0["id"].str==t.id}),let b=teams.first(where:{$0["id"].str != t.id}) else{continue}
            let pts=a["score"]["value"].val,opp=b["score"]["value"].val
            if pts>0 && opp>0 {f.scores.append((pts,opp));f.ids.append(e["id"].str)}
        }
        let fmt=ISO8601DateFormatter()
        if let last=events.first,let prev=fmt.date(from:last["date"].str.replacingOccurrences(of:"Z",with:":00Z")),let now=fmt.date(from:g.date.replacingOccurrences(of:"Z",with:":00Z")){
            f.back=now.timeIntervalSince(prev)<36*3600
        }
        return f
    }
    func fill(_ f:Form,_ t:Team) async->Form {
        var result=f
        for id in f.ids.prefix(8) {
            if Task.isCancelled {break}
            if let data=try? await get("summary?event="+id,keep:true){result.add(data,team:t.id)}
        }
        return result
    }
}
struct Projection {
    let a,h,win,sd:Double
    static func chance(_ diff:Double,_ spread:Double)->Double {0.5*erfc(-diff/(sqrt(2)*spread))}
    init(_ away:Form,_ home:Form,_ g:Game,_ live:Bool){
        let edge=g.neutral ? 0.0 : 1.1
        let x=(away.offense+home.defense)/2-edge-(away.back ? 1:0)
        let y=(home.offense+away.defense)/2+edge-(home.back ? 1:0)
        let running=live && g.state=="in" && g.period>0
        let left=g.period>4 ? min(300,g.clock) : Double(4-g.period)*720+g.clock
        let fraction=running ? max(0,min(1,left/2880)) : 1
        a=x*fraction+(running ? Double(g.away.score):0)
        h=y*fraction+(running ? Double(g.home.score):0)
        sd=sqrt(max(0.005,fraction))
        win=Self.chance(a-h,13*sd)
    }
}
