import XCTest
import SwiftUI
@testable import Courtside
final class Checks:XCTestCase {
    func testNormal(){
        XCTAssertEqual(Projection.chance(0,13),0.5)
        XCTAssertEqual(Projection.chance(5,13)+Projection.chance(-5,13),1,accuracy:0.0001)
    }
    func testLive() throws {
        let st:[String:Any]=["type":["state":"in"],"period":3,"clock":720]
        let teams:[[String:Any]]=[["homeAway":"away","score":60],["homeAway":"home","score":48]]
        let g=try XCTUnwrap(Game(J(["status":st,"competitions":[["competitors":teams,"neutralSite":true]]] as [String:Any])))
        var form=Form()
        form.scores=[(110,110)]
        let p=Projection(form,form,g,true)
        XCTAssertEqual(p.a,115)
        XCTAssertEqual(p.h,103)
        XCTAssertEqual(Projection(form,form,g,false).win,0.5)
        XCTAssertGreaterThan(p.win,0.8)
    }
    func testScheduleDay()throws{
        let pacific=try XCTUnwrap(TimeZone(identifier:"America/Los_Angeles")),eastern=try XCTUnwrap(TimeZone(identifier:"America/New_York"))
        func at(_ s:String)->Date {ISO8601DateFormatter().date(from:s)!}
        // 9:30 p.m. Pacific, 12:30 a.m. Eastern: West Coast games are still on.
        for zone in [pacific,eastern] {XCTAssertEqual(pickedKey(slateDay(at("2026-12-27T05:30:00Z"),zone),zone),"20261226")}
        XCTAssertEqual(pickedKey(slateDay(at("2026-12-27T17:00:00Z"),pacific),pacific),"20261227")
        XCTAssertEqual(pickedKey(at("2026-12-27T05:30:00Z"),pacific),"20261226")
    }
    func testWholeNumbers(){
        func score(_ a:Double,_ h:Double)->String {let s=wholeScore(a,h);return "\(s.a)-\(s.h)"}
        XCTAssertEqual(score(111.5,113.6),"112-114")
        XCTAssertEqual(score(112.4,112.1),"113-112")
        XCTAssertEqual(score(112.1,112.4),"112-113")
        XCTAssertEqual(score(110,110),"110-110")
        XCTAssertEqual([0.436,0.564,0.003,0.998].map{chance($0)},["44%","56%","<1%",">99%"])
    }
    func testScoreLine(){
        XCTAssertEqual(ScoreLine.place(110,110),0.5)
        XCTAssertEqual(ScoreLine.place(109,104),0.583,accuracy:0.001)
        XCTAssertEqual(ScoreLine.place(115,93),0.867,accuracy:0.001)
        XCTAssertEqual(ScoreLine.place(104,109),0.417,accuracy:0.001)
        XCTAssertEqual(ScoreLine.place(90,140),0)
    }
    func testOfficialCards()throws{
        XCTAssertEqual(CallTally.all.count,75)
        XCTAssertEqual(Set(CallTally.all.map{$0.name}).count,75)
        let foster=try XCTUnwrap(CallTally.named("Scott Foster"))
        XCTAssertEqual(Traits([foster]).fouls,16.63,accuracy:0.01)
        XCTAssertEqual(Traits.verdict(Traits([foster]).fouls,CallTally.league.fouls),"Calls more fouls")
        XCTAssertNil(CallTally.named("Nobody"))
        XCTAssertEqual(LateReview.all.count,2123)
        let rows=["20240101","20240105"].compactMap{LateReview([$0,"GS","MEM","2","1","A|B"])}
        XCTAssertEqual(LateReview.summary(["A"],20240105,rows)?.hasPrefix("1 reviewed"),true)
        XCTAssertNil(LateReview.summary(["A"],20240101,rows))
        XCTAssertNil(LateReview.summary(["C"],20240110,rows))
    }
    // Set NBA_SHOTS to a folder to look at the results.
    @MainActor func testScreens()throws{
        _=NSApplication.shared
        func game(_ state:String,_ period:Int,_ clock:Int)throws->Game {
            let teams:[[String:Any]]=[["id":"29","homeAway":"away","score":101,"team":["abbreviation":"MEM","displayName":"Memphis Grizzlies"]],["id":"9","homeAway":"home","score":104,"team":["abbreviation":"GS","displayName":"Golden State Warriors"]]]
            return try XCTUnwrap(Game(J(["id":"sample","date":"2026-12-27T03:00Z","season":["year":2027,"type":2],"status":["type":["state":state],"period":period,"clock":clock],"competitions":[["competitors":teams]]] as [String:Any])))
        }
        func shoot<V:View>(_ name:String,_ view:V)throws{
            let bytes=try DashboardJPEG.encode(view.padding(20).frame(width:800).fixedSize(horizontal:false,vertical:true).foregroundStyle(.white).background(ink))
            XCTAssertGreaterThan(bytes.count,10_000)
            if let dir=ProcessInfo.processInfo.environment["NBA_SHOTS"] {try bytes.write(to:URL(fileURLWithPath:dir).appendingPathComponent(name+".jpg"))}
        }
        let s=Store(feed:Feed{_ in throw PlayError.bad("Offline")})
        let g=try game("pre",0,0)
        s.games=[g];s.id=g.id
        s.engine=s.archive.prior(g.year,g.key)
        let crew=["Scott Foster","Evan Scott","Dannica Baroody"].map{["displayName":$0]}
        s.summary=J(["gameInfo":["officials":crew]])
        s.updateStudy()
        XCTAssertEqual(s.refs.count,3)
        try shoot("officials",OfficialPanel(s:s,g:g,printing:true))
        let last=try game("in",4,8)
        try shoot("range-last-seconds",Outlook(p:Projection(Estimate(a:112,h:114,pace:100),last,J(NSNull()),true),game:last,actual:false,live:true))
        try shoot("score-line",VStack(spacing:20){
            ScoreLine(a:108.4,h:113.9,final:(123,114))
            ScoreLine(a:108.4,h:113.9,final:nil)
            ScoreLine(a:109.4,h:104.4,final:(115,93))
            ScoreLine(a:116,h:108,final:(116,111))
            ScoreLine(a:112.1,h:112.4,final:(90,140))
        })
        let sample=Estimate(a:108,h:116,pace:100)
        s.picks=[("won",101,110),("lost",112,104),("open",nil,nil)].map{(id:String,a:Int?,h:Int?) in Saved(id:id,away:"MEM",home:"GS",mode:"All history",stampDate:Date(timeIntervalSince1970:1_798_000_000),day:20261226,estimate:sample,gold:false,actualA:a,actualH:h)}
        try shoot("picks",PicksPage(s:s))
    }
    @MainActor func testFeed() async throws {
        guard let path=ProcessInfo.processInfo.environment["NBA_EXPORT"] else{throw XCTSkip("Set NBA_EXPORT to a JPEG path to run the ESPN smoke test")}
        _=NSApplication.shared
        let feed:Feed
        if let dir=ProcessInfo.processInfo.environment["NBA_FIXTURES"] {
            feed=Feed { path in
                let name=path.hasPrefix("scoreboard") ? "scoreboard" : (path.hasPrefix("teams/") ? String(path.split(separator:"/")[1]) : String(path.split(separator:"=").last!))
                return try Data(contentsOf:URL(fileURLWithPath:dir).appendingPathComponent(name))
            }
        }else{feed=Feed()}
        let s=Store(feed:feed)
        s.date=ISO8601DateFormatter().date(from:"2026-12-26T18:00:00Z")!
        await s.load()
        let g=try XCTUnwrap(s.games.first{$0.id=="401910187"},s.notice)
        await s.detail(g)
        s.actual=true
        let source=try XCTUnwrap(Whistle.finished(s.summary))
        XCTAssertEqual(source.names.count,3)
        XCTAssertEqual(source.af,23)
        let prior=Whistle(date:g.key-1,year:g.year,id:"past",kind:"R",venue:g.venueID,a:g.away.id,h:g.home.id,homeWin:true,neutral:false,af:22,at:18,hf:18,ht:21,names:source.names)
        let study=RefStudy([source,prior],g,source.names)
        XCTAssertEqual(study.rows.first?.n,1)
        XCTAssertEqual(study.rows.first?.observed,"4.0")
        XCTAssertEqual(s.study.count,7)
        print("DATA",s.notice,g.away.abbr,g.home.abbr,s.away.samples,s.home.samples,s.away.scores.count,s.home.scores.count)
        XCTAssertEqual(g.home.score,123)
        XCTAssertEqual(s.away.scores.count,15)
        XCTAssertEqual(s.home.scores.count,15)
        XCTAssertGreaterThan(s.away.samples,5)
        XCTAssertGreaterThan(s.home.samples,5)
        XCTAssertEqual(players(s.summary,g.home.id).reduce(0){$0+$1.pts},g.home.score)
        let bytes=try DashboardJPEG.encode(Report(s:s,g:g,printing:true).padding(28).frame(width:1040).fixedSize(horizontal:false,vertical:true).foregroundStyle(.white).background(ink))
        try bytes.write(to:URL(fileURLWithPath:path))
    }
}
