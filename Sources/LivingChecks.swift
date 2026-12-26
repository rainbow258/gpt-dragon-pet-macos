import Foundation

func livingChecks(_ r:Renderer,rate:Int) {
    let dt=1/Float(rate)
    let origin=CGRect(x:-1440,y:40,width:1440,height:840)
    for (x,y,edge) in [(-1448,410,Landing.left),(-187,308,.right),(-532,32,.bottom),(-560,91,.plain)] {
        precondition(Landing.at(CGRect(x:x,y:y,width:192,height:208),in:origin)==edge)
    }
    for spot in [Landing.left,.right,.bottom] {
        let drop=Animation()
        drop.holding=true
        for _ in 0..<rate {drop.frame(dt)}
        drop.landingSpot=spot;drop.holding=false
        for _ in 0..<(rate*2) {drop.frame(dt)}
        let p=drop.frame(dt)
        if spot == .bottom {precondition(p.habit.x==4 && p.prop.w==1);continue}
        let sign:Float=spot == .left ? -1:1
        precondition(p.natural.x*sign>80)
        let b=r.bitmap(p,width:192,background:false)
        // Catch a misordered uniform, a stranded panel, or stretched mesh
        // triangles. Visible pixels must stay on the intended side.
        var count=0
        for y in 0..<208 {for x in 0..<192 {
            if b.bitmapData![y*b.bytesPerRow+4*x+3]>128 {
                count+=1
                precondition((Float(x)-96)*sign>4)
            }
        }}
        precondition(count>650)
        let eye=r.spritePoint(CGPoint(x:96+CGFloat(p.natural.x),y:87))
        precondition(abs(eye.x-96)<0.01 && abs(eye.y-87)<0.01)
        for _ in 0..<(rate*2) {drop.frame(dt)}
        precondition(abs(drop.frame(dt).natural.x)<0.05)
    }
    var pointer=PointerMotion(),circles=0,visits=0
    for i in 0...rate*2 {
        let phase=Float(i)*dt*Float.pi
        let p=SIMD2<Float>(96+81*cos(phase),87+81*sin(phase))
        if pointer.sample(p,dt:dt,tracking:true,petting:true) == .dizzy {circles+=1}
    }
    precondition(circles==1)
    pointer=PointerMotion()
    for _ in 0..<(7*rate) {
        if pointer.sample(.init(87,86),dt:dt,tracking:true,petting:true) == .curious {visits+=1}
    }
    precondition(visits==1)
    pointer=PointerMotion()
    var stroked=false
    for i in 0..<rate {
        let p=SIMD2<Float>(96+31*sin(Float(i)*dt*9),53)
        if pointer.sample(p,dt:dt,tracking:true,petting:true) == .nuzzle {stroked=true}
    }
    precondition(stroked && pointer.affection>0.3)
    var day=DailyRhythm()
    day.light=Daylight(hour:8);day.morningPending=true
    precondition(day.idle(dt,away:0,available:true,doze:true) == .morning)
    precondition(day.idle(dt,away:0,available:true,doze:true) == nil)
    precondition(day.idle(dt,away:46,available:true,doze:true) == .glance)
    precondition(day.idle(dt,away:114,available:true,doze:true) == .drowsy)
    precondition(day.idle(dt,away:0,available:true,doze:true) == .welcome)
    day.light=Daylight(hour:23)
    precondition(day.idle(96,away:0,available:true,doze:true) == .yawn)
    let bag=Daylight(hour:14).habits()
    precondition(Set(bag)==Set(IdleMotion.Gesture.habits))
    precondition(bag.suffix(4).filter{[.tea,.swing,.book].contains($0)}.count>=2)
    // Exactly one pair of hands at the prop cut. Freeze physical movement
    // and compare both sides against the full, unblended source poses.
    for gesture in [IdleMotion.Gesture.book,.tea,.wish,.swing] {
        let model=Animation()
        model.play(gesture)
        for _ in 0..<rate {model.frame(dt)}
        var p=model.frame(dt)
        p.fabric.w=0
        func pixels(_ strength:Float)->[UInt8] {
            p.habit.y=strength
            let bitmap=r.bitmap(p,width:192)
            let bytes=bitmap.bitmapData!.advanced(by:116*bitmap.bytesPerRow)
            return Array(UnsafeBufferPointer(start:bytes,count:34*bitmap.bytesPerRow))
        }
        let bare=pixels(0), held=pixels(1)
        precondition(bare != held && pixels(0.49)==bare && pixels(0.51)==held)
    }
    for gesture in [IdleMotion.Gesture.fringe,.tailPlay] {
        let arm=Animation();arm.play(gesture)
        for _ in 0..<rate {arm.frame(dt)}
        arm.cancel();arm.busy=true
        for i in 0..<(2*rate) {
            let u=arm.frame(dt)
            if i==0 {precondition(u.reach.z>0.9)}
            if u.reach.z>0 {precondition(u.desk == .zero && arm.pose == .idle)}
        }
        precondition(arm.pose == .work)
    }
    let longJob=Animation()
    longJob.busy=true
    for _ in 0..<(rate*2) {longJob.frame(dt)}
    longJob.day.working=1499.95
    for _ in 0..<rate {longJob.frame(dt)}
    precondition(longJob.routine.stage == .recess && longJob.frame(dt).typing == .zero)
    for _ in 0..<(4*rate) {longJob.frame(dt)}
    precondition(longJob.routine.stage == .typing)
    let reading=Animation()
    for frame in 0..<(rate*20) {
        reading.idleSeconds=168+Double(frame)/Double(rate)
        let u=reading.frame(dt)
        if frame>=rate*9 {
            precondition(u.habit.x==2 && u.habit.y==1 && u.face.w==1 && u.prop.x==1)
            precondition(u.habit.z>0.7 && u.habit.z<0.76)
        }
    }
    reading.idleSeconds=0
    for _ in 0..<(4*rate) {reading.frame(dt)}
    precondition(reading.idleMotion.current==nil && reading.pose == .idle)
    for (gesture,time) in [(IdleMotion.Gesture.tea,2.7),(.book,3.8),(.bookNap,8.0),(.swing,2.3),(.wish,2.2)] {
        let a=Animation()
        a.play(gesture)
        for _ in 0..<Int(time*Double(rate)) {a.frame(dt)}
        let original=a.frame(dt)
        a.cancel();a.busy=true
        var prior=original.habit.z,cleared=false,opened=false
        for i in 0..<(2*rate) {
            let u=a.frame(dt)
            if i==0 {precondition(u.habit.y>0.9 && u.habit.x==original.habit.x)}
            if u.habit.y>=0.5 {
                precondition(!cleared && a.pose == .idle && u.desk == .zero && u.typing == .zero)
                precondition(u.habit.z<=prior+0.001)
                prior=u.habit.z
            } else {cleared=true}
            if a.pose == .work {precondition(cleared && u.habit == .zero);opened=true}
        }
        precondition(opened && a.routine.stage == .typing)
    }
}
