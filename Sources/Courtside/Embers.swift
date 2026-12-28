import SwiftUI

let gold = Color(red:1,green:0.79,blue:0.31)

struct EmberBorder:View {
    let id:String
    let printing:Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var start:Date?
    var body:some View {
        ZStack {
            let shape=RoundedRectangle(cornerRadius:16,style:.continuous)
            shape.stroke(gold.opacity(0.45),lineWidth:4).blur(radius:4)
            shape.stroke(LinearGradient(colors:[gold,.yellow.opacity(0.74),Color(red:0.97,green:0.53,blue:0.09),gold],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1.6)
            if !printing && !reduced {
                TimelineView(.animation(minimumInterval:1/30)){clock in
                    let elapsed=start.map{clock.date.timeIntervalSince($0)} ?? 5
                    Canvas {ctx,size in
                        let path=shape.path(in:CGRect(origin:.zero,size:size))
                        func dot(_ t:Double,_ radius:Double,_ strength:Double,_ dx:Double=0,_ dy:Double=0){
                            let fraction=t-floor(t)
                            guard let pt=path.trimmedPath(from:0,to:max(0.0001,fraction)).currentPoint else{return}
                            let x=pt.x+dx,y=pt.y+dy
                            let light=Path(ellipseIn:CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius))
                            ctx.fill(light,with:.color(gold.opacity(strength)))
                            if radius>1.4 {
                                let core=Path(ellipseIn:CGRect(x:x-radius/2,y:y-radius/2,width:radius,height:radius))
                                ctx.fill(core,with:.color(.white.opacity(strength)))
                            }
                        }
                        let t=clock.date.timeIntervalSinceReferenceDate
                        for i in 0..<14 {
                            let n=Double(i), pulse=pow((1+sin(t*2.4+n*4.3))/2,4)
                            dot(n/14+0.008*sin(t*0.7+n),1+1.4*pulse,0.19+0.8*pulse)
                        }
                        if elapsed>=0 && elapsed<2.45 {
                            let head=elapsed/1.9
                            for i in 0...85 {
                                let n=Double(i),age=n/85,p=head-age*0.285
                                if p<0 || p>1 {continue}
                                dot(p,3.6*(1-age)+0.5,1-age)
                                dot(p,1.8*(1-age)+0.4,1-age,age*11*sin(n*47),age*11*cos(n*71))
                            }
                        }
                    }
                }
                .onAppear {
                    let key="goldSeen."+id
                    if !UserDefaults.standard.bool(forKey:key) {
                        start=Date()
                        UserDefaults.standard.set(true,forKey:key)
                    }
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
