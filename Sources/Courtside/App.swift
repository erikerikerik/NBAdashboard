import SwiftUI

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
