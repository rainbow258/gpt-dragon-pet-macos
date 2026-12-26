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
    let history=temp.appendingPathComponent("2001/03/15")
    try FileManager.default.createDirectory(at:history,withIntermediateDirectories:true)
    let oldFile=history.appendingPathComponent("rollout-resumed.jsonl")
    try start.write(to:oldFile)
    a.pause()
    precondition(a.poll())
    try (start+end).write(to:oldFile)
    precondition(!a.poll())
    try start.write(to:oldFile)
    try FileManager.default.setAttributes([.modificationDate:Date.distantPast],ofItemAtPath:oldFile.path)
    a.pause()
    precondition(!a.poll())
    let r=try Renderer()
    // Compare actual Metal output with the same camera, breathing and gaze.
    // Both hands have to reveal keys without disturbing the display.
    func workPixels(_ typing:V)->[UInt8] {
        var p=Params()
        p.mixin=V(1,1,1,0);p.typing=typing
        let b=r.bitmap(p,width:384)
        return Array(UnsafeBufferPointer(start:b.bitmapData!,count:b.bytesPerRow*b.pixelsHigh))
    }
    let resting=workPixels(.zero)
    func changed(_ frame:[UInt8],_ xs:Range<Int>,_ ys:Range<Int>)->Int {
        var count=0
        for y in (2*ys.lowerBound)..<(2*ys.upperBound) {
            for x in (2*xs.lowerBound)..<(2*xs.upperBound) {
                let k=(y*384+x)*4
                if abs(Int(frame[k])-Int(resting[k]))>48 {count+=1}
            }
        }
        return count
    }
    let far=workPixels(V(1,0,0,0)), near=workPixels(V(0,1,0,0))
    precondition(changed(far,79..<88,124..<132)>65 && changed(near,89..<102,126..<134)>120)
    precondition(changed(far,50..<75,115..<133)==0 && changed(near,50..<75,115..<133)==0)
    precondition(r.hit(.init(x:96,y:85),.idle))
    precondition(!r.hit(.init(x:17,y:17),.work))
    let m=Animation()
    m.busy=true
    precondition(m.frame(1/60).mixin.x==0 && m.routine.stage == .sitting)
    for _ in 0..<72 {m.frame(1/60)}
    precondition(m.pose == .work && m.routine.stage == .typing)
    m.react(.clap);precondition(m.frame(1/60).mixin.x==5)
    m.busy=false
    for _ in 0..<140 {m.frame(1/60)}
    precondition(m.pose == .idle)
    m.idleSeconds=181;m.frame(1/60);precondition(m.routine.stage == .bedtime)
    for _ in 0..<200 {m.frame(1/60)}
    precondition(m.pose == .sleep)
    m.idleSeconds=0;m.frame(1/60);precondition(m.routine.stage == .waking)
    m.holding=true;m.drag=1
    for _ in 0..<35 {m.frame(1/60)}
    precondition(m.pose == .smile && m.frame(1/60).body.x>0.95)
    m.holding=false;m.idleSeconds=0;m.mode = .free
    m.gaze=SIMD2<Float>(1,-1)
    for _ in 0..<70 {m.frame(1/60)}
    precondition(m.frame(1/60).face.x>0.7)
    let hit=Animation()
    let zones:[(Int,Int,IdleMotion.Gesture)]=[(60,43,.horn),(112,93,.cheek),(144,127,.wing),(48,166,.tailTap),(94,52,.nuzzle)]
    for (x,y,expected) in zones {
        hit.tap(CGPoint(x:x,y:y),count:1,held:true)
        precondition(hit.idleMotion.current==expected)
    }
    for rate in [30,60] {
        let dt=1/Float(rate)
        livingChecks(r,rate:rate)
        let looking=Animation()
        looking.gaze=SIMD2<Float>(1,0)
        let glance=looking.frame(dt)
        precondition(glance.fabric.x>0 && glance.face.z<0.012)
        for (i,g) in [IdleMotion.Gesture.tea,.book,.wish,.swing].enumerated() {
            let trial=Animation()
            trial.idleGestures=false
            trial.play(g)
            var left=false, right=false, closed=false, contact=false
            var prop=V.zero
            for step in 0..<Int((g.duration+0.2)*Float(rate)) {
                let u=trial.frame(dt)
                if u.habit.y>0 {precondition(u.habit.x==Float(i+1))}
                if u.habit.z>0.98 {
                    if u.face.w>0.99 && u.idle.z>0.95 {closed=true}
                    if g == .book {
                        left = left || u.face.x+u.fabric.x < -0.45
                        right = right || u.face.x+u.fabric.x > 0.45
                        precondition(u.prop.x>=prop.x)
                    }
                    if g == .swing {left = left || u.prop.x>0.9;right = right || u.prop.y>0.9}
                    if g == .tea && u.prop.x>0.99 && u.features.w>0.38 {contact=true}
                }
                if step==rate/2 || step==rate*2 || step==rate*3+rate*3/4 {
                    let painted=r.bitmap(u,width:192)
                    var bare=u;bare.habit = .zero
                    let control=r.bitmap(bare,width:192)
                    var diff=0
                    for y in 105..<186 {for x in 42..<143 {
                        let pixel=y*painted.bytesPerRow+x*4
                        if abs(Int(painted.bitmapData![pixel])-Int(control.bitmapData![pixel]))>24 {diff+=1}
                    }}
                    precondition(diff>60)
                }
                prop=u.prop
            }
            if g == .tea {precondition(contact && closed)}
            if g == .wish {precondition(closed)}
            if g == .swing || g == .book {precondition(left && right)}
            precondition(trial.idleMotion.current==nil && trial.frame(dt).habit == .zero)
            trial.play(g)
            for _ in 0..<rate {trial.frame(dt)}
            trial.react(.wave)
            precondition(trial.frame(dt).habit == .zero && trial.pose == .wave)
        }
        let repeatClick=Animation()
        let point=CGPoint(x:96,y:95)
        repeatClick.tap(point,count:2,held:false)
        for count in 3...6 {
            for _ in 0..<(rate/8) {repeatClick.frame(dt)}
            repeatClick.tap(point,count:count,held:false)
            precondition(repeatClick.reaction == .clap && repeatClick.idleMotion.current == nil)
        }
        for _ in 0..<(rate*2) {repeatClick.frame(dt)}
        precondition(repeatClick.pose == .idle)
        for gesture in [IdleMotion.Gesture.fringe,.bedtime,.tailPlay] {
            var last:V?
            for tick in 0...Int(gesture.duration*Float(rate)) {
                let s=IdleMotion.detail(gesture,Float(tick)*dt,1,0)
                let wrist=s.reach
                if wrist.z>0 {
                    let forearm=hypot(wrist.x-s.elbow.x,wrist.y-s.elbow.y)
                    precondition(forearm>10 && forearm<24)
                    if let last {
                        precondition(abs(wrist.w-last.w)<10*dt)
                        precondition(hypot(wrist.x-last.x,wrist.y-last.y)<220*dt)
                    }
                    last=wrist
                }
            }
        }
        for sequence in [Animation.Preview.work,.sleep] {
            let demo=Animation()
            demo.mode = .free
            demo.demonstrate(sequence)
            var stages=[Routine.Stage](),applauded=false
            for _ in 0..<(10*rate) {
                let state=demo.frame(dt)
                if demo.routine.stage == .asleep ||
                    (demo.routine.stage == .waking && demo.routine.time<0.14) {
                    precondition(state.face.w==1)
                }
                if stages.last != demo.routine.stage {stages.append(demo.routine.stage)}
                if demo.pose == .clap {applauded=true}
            }
            let expected:[Routine.Stage]=sequence == .work
                ? [.sitting,.typing,.reading,.typing,.closing,.rest]
                : [.bedtime,.asleep,.waking,.rest]
            precondition(stages==expected && applauded==(sequence == .work) && demo.mode == .free)
        }
        for mode in [Mood.auto,.work] {
            let work=Animation()
            work.mode=mode; work.busy=mode == .auto
            var folded=false
            for _ in 0..<(2*rate) {
                let p=work.frame(dt)
                if work.routine.stage == .typing {break}
                folded = folded || (work.pose == .work && p.desk.x>0.96)
                precondition(p.typing == .zero)
            }
            precondition(folded && work.routine.stage == .typing)
            var raised=[false,false], strikes=[Int]()
            for _ in 0..<(6*rate) {
                let p=work.frame(dt)
                precondition(work.pose == .work && work.idleMotion.current == nil)
                for hand in 0...1 {
                    if p.typing[hand]>0.7 {raised[hand]=true}
                    if raised[hand] && p.typing[hand]<0.10 {
                        strikes.append(hand);raised[hand]=false
                    }
                }
            }
            precondition(strikes==(0..<26).map{$0%2})
            for _ in 0..<(rate*7) {work.frame(dt)}
            precondition(work.routine.stage == .reading && work.frame(dt).typing.x<0.01)
            for _ in 0..<rate {work.frame(dt)}
            precondition(work.routine.stage == .typing)
            work.finishedWork();work.busy=false;work.mode = .free
            for _ in 0..<Int(0.84*Float(rate)) {work.frame(dt)}
            precondition(work.pose == .work && work.frame(dt).desk.x>0.97)
            for _ in 0..<(rate/2) {work.frame(dt)}
            precondition(work.pose == .clap)
        }
        let free=Animation()
        free.mode = .free
        var seen=Set<IdleMotion.Gesture>()
        var closures=[IdleMotion.Gesture:Int]()
        var shut=false
        for _ in 0..<(320*rate) {
            let p=free.frame(dt)
            if seen.count==IdleMotion.Gesture.habits.count && free.idleMotion.current==nil {break}
            if let g=free.idleMotion.current {
                seen.insert(g)
                if !shut && p.face.w>0.98 {
                    closures[g,default:0]+=1
                    if g == .stretch || g == .nod {
                        precondition(p.idle.z>0.98)
                        // Compare at identical sprite coordinates, without
                        // head tracking or body motion shifting the eyelids.
                        var still=Params()
                        still.mixin=V(0,0,1,0);still.idle.z=p.idle.z;still.face.w=1
                        var reference=still;reference.mixin.x=Float(Pose.smile.rawValue)
                        let actual=r.bitmap(still,width:192)
                        let expected=r.bitmap(reference,width:192)
                        for eye in [75...87,105...116] {
                            for y in 85...92 {for x in eye {
                                let pixel=y*actual.bytesPerRow+x*4
                                precondition(abs(Int(actual.bitmapData![pixel])-Int(expected.bitmapData![pixel]))<=2)
                            }}
                        }
                    }
                }
            }
            shut=p.face.w>0.98
            precondition(free.pose == .idle && p.typing == .zero)
        }
        precondition(seen==Set(IdleMotion.Gesture.habits) && closures[.stretch]==1 && closures[.nod]==1)
        free.idleGestures=false
        for _ in 0..<(20*rate) {free.frame(dt);precondition(free.idleMotion.current == nil)}
        let interrupted=Animation()
        for _ in 0..<(5*rate) {interrupted.frame(dt)}
        precondition(interrupted.idleMotion.current != nil)
        interrupted.busy=true;let handoff=interrupted.frame(dt)
        precondition(interrupted.idleMotion.current == nil)
        precondition(interrupted.routine.stage == (handoff.habit.y>0 || handoff.reach.z>0 ? .rest:.sitting))
        for _ in 0..<Int(1.15*Float(rate)) {interrupted.frame(dt)}
        precondition(interrupted.pose == .work)
        let carry=Animation()
        carry.holding=true
        for _ in 0..<rate {carry.frame(dt)}
        precondition(carry.frame(dt).physics.z>0.99)
        carry.holding=false
        precondition(carry.frame(dt).physics.y>0.1)
        for _ in 0..<rate {carry.frame(dt)}
        precondition(abs(carry.frame(dt).physics.y)<0.01)
        interrupted.busy=false;interrupted.react(.clap);interrupted.frame(dt)
        precondition(interrupted.pose == .clap)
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
    print("OK • daily rhythm, book nap, work breaks, strokes, orbit, edge pixels and prop handoffs, 30/60 fps")
    print("OK • tea, page turn and eye scan, starlight wish, leg swing, visible props and interruptions, 30/60 fps")
    print("OK • thirteen habits, hit zones, repeated clicks, arm motion, closed eyes through sleep, pickup and landing, 30/60 fps")
    print("OK • sessions, both typing modes, hand pixels, opening, reading, closing, interruption, 30/60 fps")
    print("OK • single closure per stretch and nod, original smile lashes at 30/60 fps")
    print("OK • two claps, repeat trigger and interruption, 30/60 fps")
    print("OK • wave and wink, double tap, two sweeps, 30/60 fps")
    print("OK • stream, partial records, task start/end, alpha hit test, pose transitions, sleep, drag, gaze")
}
