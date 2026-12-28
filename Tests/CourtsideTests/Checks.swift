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
        XCTAssertEqual(study.rows.first?.observed,"100.0%")
        XCTAssertEqual(s.study.count,9)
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
