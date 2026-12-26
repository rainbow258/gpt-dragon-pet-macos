import Foundation
import AppKit
func demo(_ movie:Bool) throws {
    let r=try Renderer()
    let anim=Animation()
    let path=URL(fileURLWithPath:"Preview/实测")
    try FileManager.default.createDirectory(at:path,withIntermediateDirectories:true)
    func save(_ p:Params,_ name:String,_ width:Int=384) {
        let rep=r.bitmap(p,width:width)
        try! rep.representation(using:.png,properties:[:])!.write(to:path.appendingPathComponent(name+".png"))
    }
    let fixed=["neutral","eyes","blink","work","typing","clap","wave","happy","nap"]
    for (index,pose) in [Pose.idle,.idle,.idle,.work,.work,.clap,.wave,.smile,.sleep].enumerated() {
        var p=Params()
        p.mixin=V(Float(pose.rawValue),0,1,0)
        p.face = index == 1 ? V(1,-1,0.06,0) : .zero
        if index == 2 {p.face.w=1}
        if index == 4 {p.typing=Animation.keystrokes(0.29)}
        p.body.w=0.47
        save(p,fixed[index])
    }
    if !movie {return}
    let file=path.appendingPathComponent("frames.rgba")
    FileManager.default.createFile(atPath:file.path,contents:nil)
    let f=try FileHandle(forWritingTo:file)
    defer {try? f.close()}
    for i in 0..<720 {
        if i==60 {anim.react(.wave)}
        if i==173 {anim.busy=true}
        if i==373 {anim.busy=false;anim.react(.clap)}
        if i==512 {anim.react(.shy)}
        if i==631 {anim.mode = .nap;anim.reaction=nil}
        let t=Float(i)/60
        anim.gaze=SIMD2<Float>(sin(t*1.7),-0.67*cos(t*1.93))
        let p=anim.frame(1/60)
        autoreleasepool {
            let rep=r.bitmap(p,width:288)
            f.write(Data(bytes:rep.bitmapData!,count:rep.bytesPerRow*rep.pixelsHigh))
        }
    }
}
