import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ReportSection<Content:View>:View {
    let title:String
    @Binding var expanded:Bool
    let printing:Bool
    @ViewBuilder var content:()->Content
    var body:some View {
        if printing {
            Text(title).bold()
            if expanded {content()}
        } else {DisclosureGroup(title,isExpanded:$expanded,content:content)}
    }
}

@MainActor enum DashboardJPEG {
    static func encode<V:View>(_ view:V)throws -> Data {
        let renderer = ImageRenderer(content:view.environment(\.colorScheme,.dark))
        renderer.scale = 2
        renderer.isOpaque = true
        guard let image = renderer.cgImage,
              let bytes = NSBitmapImageRep(cgImage:image).representation(using:.jpeg,properties:[.compressionFactor:0.94]) else {
            throw PlayError.bad("Could not render the full dashboard.")
        }
        return bytes
    }
    static var picker:NSSharingServicePicker?
    static func present(_ data:Data,filename:String,share:Bool,window:NSWindow,store:Store)throws {
        if share {
            guard let view = window.contentView else {throw PlayError.bad("Dashboard unavailable.")}
            let fm = FileManager.default
            let base = fm.temporaryDirectory.appendingPathComponent("Courtside-JPEG",isDirectory:true)
            let dir = base.appendingPathComponent(UUID().uuidString,isDirectory:true)
            try fm.createDirectory(at:dir,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            for old in (try? fm.contentsOfDirectory(at:base,includingPropertiesForKeys:[.creationDateKey])) ?? [] {
                if UUID(uuidString:old.lastPathComponent) != nil,let created = try? old.resourceValues(forKeys:[.creationDateKey]).creationDate,created.timeIntervalSinceNow < -86400 {try? fm.removeItem(at:old)}
            }
            let file = dir.appendingPathComponent(filename)
            try data.write(to:file,options:.atomic)
            let menu = NSSharingServicePicker(items:[file])
            picker = menu
            let anchor = NSRect(x:view.bounds.maxX-80,y:view.isFlipped ? 105 : view.bounds.maxY-105,width:1,height:1)
            menu.show(relativeTo:anchor,of:view,preferredEdge:.minY)
        } else {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.jpeg]
            panel.canCreateDirectories = true
            panel.nameFieldStringValue = filename
            panel.title = "Save full matchup dashboard"
            panel.beginSheetModal(for:window){result in
                guard result == .OK,let url = panel.url else{return}
                do {try data.write(to:url,options:.atomic)}
                catch {store.error=error.localizedDescription}
            }
        }
    }
}

