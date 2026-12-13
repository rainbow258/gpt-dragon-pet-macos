import AppKit
@main
struct Icon {
    static func main() throws {
        let dir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let res = dir.appendingPathComponent("Resources")
        let sheet = try XMLDocument(contentsOf: URL(fileURLWithPath:"Art/poses.svg"), options: [.nodeLoadExternalEntitiesNever])
        let tiles = try sheet.nodes(forXPath: "//*[local-name()='image']")
        guard tiles.count == 8 else { throw CocoaError(.fileReadCorruptFile) }
        for case let tile as XMLElement in tiles {
            guard let key = tile.attribute(forName: "id")?.stringValue,
                  key.range(of: "^[a-z]+-[0-9]{2}$", options: .regularExpression) != nil,
                  let src = tile.attributes?.first(where: { $0.localName == "href" })?.stringValue,
                  src.hasPrefix("data:image/png;base64,"),
                  let data = Data(base64Encoded: String(src.dropFirst(22))) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let path = key.replacingOccurrences(of: "-", with: "/")
            let out = res.appendingPathComponent("frames/"+path+".png")
            try FileManager.default.createDirectory(at:out.deletingLastPathComponent(), withIntermediateDirectories:true)
            try data.write(to:out)
        }
        let url=res.appendingPathComponent("frames/idle/00.png")
        let img=NSImage(contentsOf:url)!
        img.size=NSSize(width:192,height:208)
        func write(_ path:String,_ n:Int,menu:Bool=false)throws{
            let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:n*4,bitsPerPixel:32)!
            let ctx=NSGraphicsContext(bitmapImageRep:rep)!
            NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current=ctx
            let g=ctx.cgContext
            g.scaleBy(x:CGFloat(n)/100,y:CGFloat(n)/100)
            g.interpolationQuality = .high
            if !menu {
                let box=NSBezierPath(roundedRect:NSRect(x:6,y:6,width:88,height:88),xRadius:21,yRadius:21)
                NSGradient(starting:NSColor(srgbRed:0.32,green:0.25,blue:0.60,alpha:1),ending:NSColor(srgbRed:0.84,green:0.80,blue:1,alpha:1))!.draw(in:box,angle:90)
                box.addClip()
            }
            img.draw(in:menu ? NSRect(x:0,y:2,width:100,height:94) : NSRect(x:4,y:-3,width:92,height:93),from:menu ? NSRect(x:42,y:100,width:108,height:101) : NSRect(x:36,y:79,width:120,height:121),operation:.sourceOver,fraction:1)
            NSGraphicsContext.restoreGraphicsState()
            try rep.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent(path))
        }
        try write("Resources/Menu.png",64,menu:true)
        for d in [16,32,128,256,512] {
            for m in [1,2] {
                let label="AppIcon.iconset/icon_\(d)x\(d)"+(m==2 ? "@2x":"")+".png"
                try write(label,d*m)
            }
        }
    }
}
