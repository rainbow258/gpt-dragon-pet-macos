import Foundation
func checks() throws {
    let temp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer {try? FileManager.default.removeItem(at:temp)}
    let fmt=DateFormatter();fmt.locale=Locale(identifier:"en_US_POSIX");fmt.dateFormat="yyyy/MM/dd"
    let base=temp.appendingPathComponent(fmt.string(from:Date()))
    try FileManager.default.createDirectory(at:base,withIntermediateDirectories:true)
    let a=Activity(root:temp)
    let file=base.appendingPathComponent("rollout-test.jsonl")
    let start=Data("{\"timestamp\":\"2026-10-12T06:10:09.999Z\",\"type\":\"event_msg\",\"payload\":{\"type\":\"task_started\"}}\n".utf8)
    let end=Data("{\"timestamp\":\"2026-10-12T06:11:09.999Z\",\"type\":\"event_msg\",\"payload\":{\"type\":\"task_complete\"}}\n".utf8)
    precondition(!a.poll())
    try start.prefix(45).write(to:file)
    precondition(!a.poll())
    let f=try FileHandle(forWritingTo:file);try f.seekToEnd()
    f.write(start.dropFirst(45))
    precondition(a.poll())
    f.write(Data(repeating:65,count:150000));f.write(Data([10]));f.write(end)
    precondition(!a.poll());try f.close()
    let r=try Renderer()
    precondition(r.hit(.init(x:96,y:85),.idle))
    precondition(!r.hit(.init(x:17,y:17),.work))
    let m=Animation()
    m.busy=true
    precondition(m.frame(1/60).mixin.x==1)
    m.react(.clap);precondition(m.frame(1/60).mixin.x==5)
    m.busy=false
    for _ in 0..<140 {m.frame(1/60)}
    precondition(m.pose == .idle)
    m.idleSeconds=181;m.frame(1/60);precondition(m.pose == .sleep)
    m.holding=true;m.drag=1
    for _ in 0..<35 {m.frame(1/60)}
    precondition(m.pose == .smile && m.frame(1/60).body.x>0.95)
    m.holding=false;m.idleSeconds=0;m.mode = .free
    m.gaze=SIMD2<Float>(1,-1)
    for _ in 0..<70 {m.frame(1/60)}
    precondition(m.frame(1/60).face.x>0.7)
    for rate in [30,60] {
        let dt=1/Float(rate)
        let clap=Animation()
        clap.react(.clap)
        var contacts=0, apart=false, gap:Float=0
        for frame in 0..<(rate*3) {
            if frame == rate/3 { clap.react(.clap) }
            let u=clap.frame(dt)
            let distance=u.greeting.z
            precondition(distance>=0 && distance<=4.11 && abs(distance-gap)<1.2)
            precondition(abs(u.greeting.w)<1)
            if distance>3 && !apart {
                apart=true
                _ = r.bitmap(u,width:384)
            } else if distance==0 && apart {
                apart=false
                contacts+=1
                _ = r.bitmap(u,width:384)
            }
            gap=distance
        }
        precondition(contacts==2 && gap==0 && clap.pose == .idle)
        clap.react(.clap)
        for _ in 0..<(rate/3) { clap.frame(dt) }
        clap.react(.wink)
        let transition=clap.frame(dt)
        precondition(transition.greeting.z>3)
        _ = r.bitmap(transition,width:384)
        for _ in 0..<(rate/5) { clap.frame(dt) }
        precondition(clap.frame(dt).greeting.z==0)
        for pose in [Pose.wave,.wink] {
            let test=Animation()
            test.react(pose)
            var last:Float=0, peaks=0
            var outside=false
            for frame in 0..<(rate*2) {
                if frame == rate/5 { test.react(pose) }
                let u=test.frame(dt)
                let angle=u.greeting.x + u.greeting.y
                precondition(abs(angle-last)<0.14 && abs(angle)<0.46)
                if angle < -0.22 && !outside { outside=true; peaks+=1 }
                if angle > 0 {outside=false}
                if frame == rate/5 || frame == rate/2 {
                    _ = r.bitmap(u,width:192)
                }
                last=angle
            }
            precondition(peaks == 2 && last == 0 && test.pose == .idle)
        }
    }
    print("OK • two claps, repeat trigger and interruption, 30/60 fps")
    print("OK • wave and wink, double tap, two sweeps, 30/60 fps")
    print("OK • stream, partial records, task start/end, alpha hit test, pose transitions, sleep, drag, gaze")
}
