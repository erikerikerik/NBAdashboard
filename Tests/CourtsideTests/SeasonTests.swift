import XCTest
@testable import Courtside
final class SeasonTests:XCTestCase {
    static let archive=Archive()
    func testReplay()throws{
        let archive=Self.archive
        XCTAssertEqual(archive.rows.count,19583)
        XCTAssertEqual(Set(archive.rows.map{$0.id}).count,archive.rows.count)
        for range in [[2024,2025,2026],[2027]] {
            let rows=archive.replay(range)
            XCTAssertEqual(rows.count,range.count==3 ? 3690:465)
            for (load,refs) in [(false,false),(true,false),(false,true),(true,true)] {
                var basic=Review(),high=Review(),gold=Review()
                for (m,r) in rows {
                    let p=m.pick(.all,load,refs)
                    XCTAssertLessThanOrEqual(abs(m.ref),1.0)
                    basic.add(p,r)
                    if p.confidence>=0.7{high.add(p,r)}
                    if m.golden(.all,load,refs) {
                        XCTAssertGreaterThanOrEqual(p.confidence,0.7)
                        XCTAssertGreaterThanOrEqual(m.pick(.all,false,refs).confidence,0.7)
                        gold.add(p,r)
                    }
                }
                print("NBA",range,load,refs,basic.hits,basic.n,basic.rate,basic.brier,"70",high.hits,high.n,high.rate,"Gold",gold.hits,gold.n,gold.rate)
            }
        }
    }
    func testReplaySummary(){
        let sum=ReplaySummary(Self.archive.replay([2024,2025,2026]),.all)
        XCTAssertEqual([sum.games,sum.all.n,sum.all.hits],[3690,3690,2461])
        XCTAssertEqual([sum.gold.n,sum.gold.hits],[1390,1107])
        XCTAssertEqual(sum.byChance.reduce(0){$0+$1.n},sum.all.n)
        XCTAssertEqual(sum.byChance.reduce(0){$0+$1.hits},sum.all.hits)
        XCTAssertEqual(sum.byChance[2].n+sum.byChance[3].n,1435)
        XCTAssertEqual(sum.byHistory[.all]?.hits,sum.all.hits)
        print("BANDS",sum.byChance.map{"\($0.hits)/\($0.n) \($0.rate)"})
    }
    func testDayBoundary()throws{
        let row=Self.archive.rows.last!
        let full=Self.archive.prior(row.season,row.date)
        let cut=Archive(Self.archive.rows.filter{$0.date<row.date}).prior(row.season,row.date)
        let a=full.panel(row.away,row.home,row.date,false,row.crew)
        let b=cut.panel(row.away,row.home,row.date,false,row.crew)
        for mode in WindowMode.allCases {XCTAssertEqual(a.pick(mode,true,true).win,b.pick(mode,true,true).win)}
        XCTAssertEqual(full.panel(row.away,row.home,row.date,true,row.crew).ref,0)
    }
    func testOfficials()throws{
        let rows=Whistle.read()
        XCTAssertEqual(Set(rows.map{$0.id}).count,rows.count)
        let capers=rows.filter{$0.year==2027 && $0.names.contains("James Capers")}
        XCTAssertEqual(capers.count,24)
        XCTAssertEqual(capers.filter{$0.homeWin}.count,13)
        XCTAssertEqual(capers.map{$0.fouls}.reduce(0,+)/24,40.8,accuracy:0.05)
    }
    func testOvertime()throws{
        let teams:[[String:Any]]=[["homeAway":"away","score":105],["homeAway":"home","score":105]]
        let st:[String:Any]=["type":["state":"in"],"period":5,"clock":60]
        let g=try XCTUnwrap(Game(J(["status":st,"competitions":[["competitors":teams]]] as [String:Any])))
        let p=Projection(Estimate(a:120,h:120,pace:98),g,J(NSNull()),true)
        XCTAssertEqual(g.interval,5);XCTAssertEqual(p.a,107.5);XCTAssertEqual(p.win,0.5)
    }
}
