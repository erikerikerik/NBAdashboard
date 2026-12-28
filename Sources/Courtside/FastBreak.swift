import SwiftUI
extension Game {
    var seconds:Double {period>4 ? min(clock,300):max(0,Double(4-period)*720+clock)}
    var interval:Int {
        if state != "in" {return 30}
        if period>=4 && seconds<=120 && abs(home.score-away.score)<=10 {return 5}
        return 12
    }
}
func possessions(_ data:J)->Double? {
    let counts=data["boxscore"]["teams"].list.compactMap{t->Double? in
        let stats=t["statistics"].list
        func n(_ k:String)->Double? {
            guard let v=stats.first(where:{$0["name"].str==k})?["displayValue"].str else{return nil}
            return Double(v.components(separatedBy:"-").last ?? "")
        }
        guard let f=n("fieldGoalsMade-fieldGoalsAttempted"),let ft=n("freeThrowsMade-freeThrowsAttempted"),let o=n("offensiveRebounds"),let to=n("totalTurnovers") ?? n("turnovers") else{return nil}
        return f+0.44*ft-o+to
    }
    return counts.count==2 ? counts.reduce(0,+)/2:nil
}
extension Projection {
    init(_ prior:Estimate,_ game:Game,_ data:J,_ running:Bool) {
        let live=running && game.state=="in" && game.period>0
        let fraction=live ? min(1,game.seconds/2880):1
        var ratio=1.0
        if live,game.period<=4,fraction<=0.875,let count=possessions(data){
            let observed=count/(1-fraction)
            ratio+=min(0.18,max(-0.18,observed/prior.pace-1))*(1-fraction)*0.65
        }
        let scale=fraction*ratio
        let sides=data["header"]["competitions"].first["competitors"].list
        let owner=sides.first(where:{$0["possession"].yes})?["id"].str
        let bonus=live && game.period>=4 && game.seconds<=120 && game.seconds>0 ? 0.45:0
        a=(live ? Double(game.away.score):0)+prior.a*scale+(owner==game.away.id ? bonus:0)
        h=(live ? Double(game.home.score):0)+prior.h*scale+(owner==game.home.id ? bonus:0)
        sd=sqrt(max(1.0/160,scale))
        win=Self.chance(a-h,13*sd)
    }
}
struct Saved:Identifiable,Codable {
    let id,away,home,mode:String
    let stampDate:Date
    let day:Int
    let estimate:Estimate
    let gold:Bool
    var spread:Double?,total:Double?
    var actualA:Int?,actualH:Int?
    var correct:Bool? {
        guard let a=actualA,let h=actualH,a != h,estimate.win != 0.5 else{return nil}
        return (a>h)==estimate.leader
    }
    func grade(_ diff:Double,_ observed:Double)->String {
        if diff==0{return "Pass"}
        if observed==0{return "Push"}
        return (diff>0)==(observed>0) ? "Win":"Loss"
    }
}
extension Feed {
    func seasonRows(_ team:String,_ year:Int) async throws->[ResultRow] {
        let data=try await get("teams/\(team)/schedule?season=\(year)")
        guard data["events"].raw is [Any] else{throw PlayError.bad("Schedule unavailable")}
        return data["events"].list.compactMap{e in
            let c=e["competitions"].first,teams=c["competitors"].list
            guard c["status"]["type"]["completed"].yes,e["seasonType"]["type"].n==2,
                  let time=stamp(e["date"].str),let day=Int(dayKey(time)),
                  let a=teams.first(where:{$0["homeAway"].str=="away"}),let h=teams.first(where:{$0["homeAway"].str=="home"}),
                  a["score"]["value"].n>0,h["score"]["value"].n>0,
                  !c["notes"].list.contains(where:{$0["headline"].str.contains("Cup Championship")}) else{return nil}
            return ResultRow(date:day,season:year,id:e["id"].str,away:a["id"].str,home:h["id"].str,a:a["score"]["value"].n,h:h["score"]["value"].n,neutral:c["neutralSite"].yes,pace:0,crew:[])
        }
    }
}
extension Store {
    var refs:[String] {
        let names=summary["gameInfo"]["officials"].list.map{$0["displayName"].str}.filter{!$0.isEmpty}
        if names.isEmpty,let g=game,g.state=="post" {return whistles.first{$0.id==g.id}?.names ?? []}
        return names
    }
    func model(_ g:Game)->Panel? {engine?.panel(g.away.id,g.home.id,g.key,g.neutral,game?.id==g.id ? refs:[])}
    func isGold(_ g:Game)->Bool {
        guard g.regular,let m=model(g),m.golden(mode,trial,refAdjust),m.golden(mode,false,false) else{return false}
        let p=m.pick(mode,trial,refAdjust),q=prediction(g,m)
        return p.leader==q.leader && q.confidence>=0.70 && m.pick(mode,false,false).leader==q.leader
    }
    func status(_ id:String)->String {
        for group in summary["injuries"].list {
            if let row=group["injuries"].list.first(where:{$0["athlete"]["id"].str==id}){return row["status"].str}
        }
        return ""
    }
    func missing(_ id:String)->Bool {absent[id] ?? (status(id).lowercased()=="out")}
    func penalty(_ form:Form)->Double {
        var sum=0.0
        for (id,lines) in form.logs where missing(id){
            let points=Double(lines.reduce(0){$0+$1.pts})/Double(max(1,form.boxes))
            sum+=max(0,points-5)*0.22
        }
        return min(9,sum)
    }
    func lineupShift(_ g:Game)->Double {lineup && g.state != "post" ? penalty(away)-penalty(home):0}
    func prediction(_ g:Game,_ m:Panel)->Estimate {
        var p=m.pick(mode,trial,refAdjust)
        if lineup && game?.id==g.id && g.state != "post" {p.a-=penalty(away);p.h-=penalty(home)}
        return p
    }
    var folder:URL {FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("FieldlineNBA")}
    func store<T:Encodable>(_ value:T,_ name:String)throws {
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        try JSONEncoder().encode(value).write(to:folder.appendingPathComponent(name),options:.atomic)
    }
    func restore(){
        let url=folder.appendingPathComponent("picks.json")
        if FileManager.default.fileExists(atPath:url.path) {
            do {picks=try JSONDecoder().decode([Saved].self,from:Data(contentsOf:url))}
            catch {locked=true;self.error="Could not read picks. Saving is disabled to protect them."}
        }
        if let bytes=try? Data(contentsOf:folder.appendingPathComponent("officials.json")),let rows=try? JSONDecoder().decode([Whistle].self,from:bytes){whistles+=rows.filter{$0.date>20261226}}
        if let bytes=try? Data(contentsOf:folder.appendingPathComponent("extra.json")),let rows=try? JSONDecoder().decode([ResultRow].self,from:bytes){archive.merge(rows)}
    }
    func grade(_ g:Game){
        guard g.state=="post",g.away.score != g.home.score,let i=picks.firstIndex(where:{$0.id==g.id}) else{return}
        if picks[i].actualA==g.away.score && picks[i].actualH==g.home.score{return}
        var next=picks;next[i].actualA=g.away.score;next[i].actualH=g.home.score
        writePicks(next)
    }
    func writePicks(_ next:[Saved]){
        guard !locked else{return}
        do {try store(next,"picks.json");picks=next}catch{self.error=error.localizedDescription}
    }
    func canSave(_ g:Game)->Bool {
        !locked && g.state=="pre" && (stamp(g.date) ?? .distantPast)>Date() && checked != nil && loaded==g.id && !picks.contains{$0.id==g.id}
    }
    func save(_ g:Game){
        guard canSave(g),let m=model(g) else{return}
        let odds=summary["pickcenter"].first
        let tag=mode.rawValue+(trial ? " • Load":"")+(refAdjust ? " • Refs":"")+(lineup ? " • Lineup":"")
        let item=Saved(id:g.id,away:g.away.abbr,home:g.home.abbr,mode:tag,stampDate:Date(),day:g.key,estimate:prediction(g,m),gold:isGold(g),spread:Double(odds["spread"].str),total:Double(odds["overUnder"].str))
        writePicks([item]+picks)
    }
    func syncYear(_ year:Int) async {
        guard !syncing else{return}
        syncing=true;defer{syncing=false;syncText=""}
        do {
            var pool=[ResultRow]()
            for i in 1...30 {
                syncText="Updating team \(i) of 30"
                pool+=try await feed.seasonRows(String(i),year)
            }
            var next=archive;next.merge(pool);next.rows=withCrews(next.rows)
            try store(next.rows.filter{!originalIDs.contains($0.id)},"extra.json")
            archive=next
            var nextPicks=picks
            let finals=Dictionary(uniqueKeysWithValues:next.rows.map{($0.id,$0)})
            for i in nextPicks.indices {
                if let row=finals[nextPicks[i].id] {nextPicks[i].actualA=row.a;nextPicks[i].actualH=row.h}
            }
            writePicks(nextPicks)
            revision+=1
        }catch{self.error="Schedule update incomplete. Kept existing history. "+error.localizedDescription}
    }
}
