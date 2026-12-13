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
    print("OK • stream, partial records, task start/end, alpha hit test, pose transitions, sleep, drag, gaze")
}
