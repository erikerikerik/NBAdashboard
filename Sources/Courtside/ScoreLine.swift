import SwiftUI

// Games never finish level, so a rounded tie goes to the projected winner.
func wholeScore(_ a:Double,_ h:Double)->(a:Int,h:Int) {
    let x=Int(a.rounded()),y=Int(h.rounded())
    if x != y || a==h {return (x,y)}
    return a>h ? (x+1,y):(x,y+1)
}
// Whole percent. Never shows a certain result.
func chance(_ p:Double)->String {p<0.01 ? "<1%":p>0.99 ? ">99%":"\(Int((100*p).rounded()))%"}
struct ScoreLine:View {
    let a,h:Double
    let final:(a:Int,h:Int)?
    // Position by margin, not share of points, which hardly moves. The middle is a tie and each end is a 30-point win.
    static func place(_ a:Int,_ h:Int)->Double {0.5+Double(min(30,max(-30,a-h)))/60}
    var title:some View {Text("PROJECTED SCORE").tagText().fixedSize()}
    var scale:some View {Text("Middle = tied   •   Ends = 30+ point win").font(.caption).foregroundStyle(dim).fixedSize()}
    var body:some View {
        VStack(alignment:.leading,spacing:6){
            ViewThatFits(in:.horizontal){
                HStack{title;Spacer();scale}
                VStack(alignment:.leading,spacing:3){title;scale}
            }
            GeometryReader{geo in
                let whole=wholeScore(a,h),w=geo.size.width,meet=w*Self.place(whole.a,whole.h)
                ZStack(alignment:.topLeading){
                    Text("\(whole.a) – \(whole.h)").font(.headline).fixedSize().position(x:min(w-60,max(60,meet)),y:10)
                    HStack(spacing:0){sky.frame(width:meet);lime}.frame(height:12).clipShape(Capsule()).offset(y:26)
                    Rectangle().fill(ink.opacity(0.6)).frame(width:2,height:12).offset(x:w/2-1,y:26)
                    Rectangle().fill(.white).frame(width:2,height:18).offset(x:meet-1,y:23)
                    if let final {
                        let landed=min(w-3,max(3,w*Self.place(final.a,final.h)))
                        Capsule().fill(.orange).frame(width:5,height:26).overlay(Capsule().stroke(ink,lineWidth:1)).offset(x:landed-2.5,y:19)
                        Text("Final  \(final.a) – \(final.h)").font(.headline).foregroundStyle(.orange).fixedSize().position(x:min(w-75,max(75,landed)),y:58)
                    }
                }
            }.frame(height:final==nil ? 42:68)
        }.accessibilityElement(children:.ignore)
        .accessibilityLabel("Projected score \(wholeScore(a,h).a) to \(wholeScore(a,h).h)"+(final.map{". Final \($0.a) to \($0.h)"} ?? ""))
    }
}
