import SwiftUI
struct Outlook:View {
    let p:Projection
    let game:Game
    let actual:Bool
    let live:Bool
    var body:some View {
        let total=p.a+p.h
        let sigma=18*p.sd
        let width=max(1,Int((sigma/3).rounded()))
        let center=Int(total.rounded())
        let threshold=Double(width)*2
        func area(_ i:Int)->Double {
            let lo=Double(center+i*width)-Double(width)/2
            return Projection.chance(lo+Double(width)-total,sigma)-Projection.chance(lo-total,sigma)
        }
        // Late in a game the range narrows, so scale to the tallest bar.
        let peak=max(0.0001,(-8...8).map(area).max() ?? 1)
        let close=Projection.chance(5.5-p.a+p.h,13*p.sd)-Projection.chance(-5.5-p.a+p.h,13*p.sd)
        return VStack(alignment:.leading,spacing:9){
            HStack{
                Text(live ? "LIVE TOTAL RANGE":"PROJECTED TOTAL RANGE").tagText()
                Spacer()
                Text("Within 5 points    "+pct(close)).bold()
            }
            HStack(alignment:.bottom,spacing:4){
                ForEach(-8...8,id:\.self){i in
                    let lo=Double(center+i*width)-Double(width)/2
                    let hit=Double(game.away.score+game.home.score)
                    let mark=actual && game.state=="post" && hit>=lo && hit<lo+Double(width)
                    RoundedRectangle(cornerRadius:3).fill(mark ? Color.orange:(i<0 ? sky:lime)).frame(height:max(2,64*area(i)/peak))
                }
            }.frame(height:66,alignment:.bottom)
            HStack{
                Text(String(center-8*width))
                Spacer()
                Text("About "+pct(Projection.chance(threshold,sigma)-Projection.chance(-threshold,sigma))+" between "+num(total-threshold)+" and "+num(total+threshold))
                Spacer()
                Text(String(center+8*width))
            }.font(.caption).foregroundStyle(dim)
            if actual && game.state=="post" {Text("Actual total    "+String(game.home.score+game.away.score)).foregroundStyle(.orange)}
        }.card()
    }
}
