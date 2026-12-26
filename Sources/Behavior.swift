import Foundation

enum PetTarget:Equatable {
    case horn,cheek,wing,tail,head,face,clothes
    static func at(_ p:CGPoint, seated:Bool)->PetTarget {
        let x=Float(p.x),y=Float(p.y), mid:Float=seated ? 89:96
        func near(_ cx:Float,_ cy:Float,_ w:Float,_ h:Float)->Bool {
            let a=(x-cx)/w,b=(y-cy)/h
            return a*a+b*b<=1
        }
        if near(seated ? 56:61,46,11,20) || near(seated ? 124:131,41,11,19) {return .horn}
        if near(47,163,18,19) || (seated && near(133,163,13,18)) {return .tail}
        if y>108 && y<142 && (x>128 || (x<64 && !seated)) {return .wing}
        if near(mid-16,94,11,8) || near(mid+16,93,11,8) {return .cheek}
        if y<79 {return .head}
        return y<108 ? .face:.clothes
    }
}

extension Animation {
    func tap(_ p:CGPoint,count:Int,held:Bool) {
        let side:Float=p.x<96 ? -1:1
        if count>2 {return}
        if count==2 {react(.clap);return}
        switch PetTarget.at(p,seated:pose == .work) {
        case .horn:play(.horn,side:side)
        case .cheek:play(.cheek,side:side)
        case .wing:play(.wing,side:side)
        case .tail:play(.tailTap,side:-1)
        case .head:if held {play(.nuzzle,side:side)} else {react(.smile)}
        case .face:react(.shy)
        case .clothes:react(.wave)
        }
    }
}

// Timelines use bounded pose-local seconds, independent of the global clock.
struct Routine {
    enum Stage {case rest, sitting, typing, reading, recess, closing, bedtime, asleep, waking}
    private(set) var stage=Stage.rest
    private(set) var time:Float=0
    private var celebrate=false
    private var nextRead:Float=11.8
    var waitingForClap:Bool { stage == .closing && celebrate }
    var paused:Bool {stage == .reading || stage == .recess || stage == .closing || stage == .sitting}
    mutating func start(_ target:Stage) {
        stage=target;time=0
        if target != .closing {celebrate=false}
    }
    mutating func finish() {
        if stage != .closing { start(.closing) }
        celebrate=true
    }
    mutating func update(_ dt:Float, work:Bool,nap:Bool,interrupted:Bool)->Pose {
        time+=dt
        if interrupted {start(.rest);return .idle}
        if work {
            switch stage {
            case .sitting:if time>=1.10 {start(.typing)}
            case .reading:if time>=1.64 {start(.typing);nextRead=Float.random(in:9...19)}
            case .recess:if time>=3.6 {start(.typing)}
            case .typing:if time>=nextRead {start(.reading)}
            case .closing:start(.sitting)
            default:start(.sitting)
            }
            return stage == .sitting && time<0.26 ? .idle:.work
        }
        if stage == .typing || stage == .reading || stage == .recess || (stage == .sitting && time>=0.26) {start(.closing)}
        if stage == .closing {
            if time<0.89 {return .work}
            if time<1.15 {return .idle}
            start(.rest)
        }
        if nap {
            if stage != .asleep && stage != .bedtime {start(.bedtime)}
            if stage == .bedtime && time>=3.1 {start(.asleep)}
            return stage == .asleep ? .sleep:.idle
        }
        if stage == .asleep || stage == .bedtime {start(.waking)}
        if stage != .waking || time>=2.2 {start(.rest)}
        return .idle
    }
    func poseOffsets(_ s:inout IdleMotion.Offset,desk:inout V) {
        let t=time
        func ramp(_ a:Float,_ b:Float)->Float {smooth((t-a)/(b-a))}
        switch stage {
        case .sitting:
            let dip=ramp(0,0.38)*(1-ramp(0.4,0.85))
            s.pitch=0.82*dip;s.lift = -4*dip;s.tilt = -0.065*dip
            s.blink=ramp(0.19,0.30)*(1-ramp(0.44,0.60))
            desk.x=1-ramp(0.52,1.07);desk.y=dip
            desk.w=ramp(0.06,0.41)*(1-ramp(0.41,0.56))
        case .closing:
            let up=ramp(0,0.29)*(1-ramp(0.92,1.15))
            s.pitch = -0.96*up;s.tilt=0.068*up;s.lift=2.7*up
            s.blink=ramp(0.19,0.28)*(1-ramp(0.98,1.15))
            s.smile=up;s.happyEyes=up
            desk.x=ramp(0.33,0.83);desk.y=ramp(0.71,0.95)*(1-ramp(0.95,1.15))
            desk.w=ramp(0.80,1.0)*(1-ramp(1.0,1.15))
            desk.z=up
        case .recess:
            let lift=ramp(0.18,1.21)*(1-ramp(2.08,3.47))
            s.wings = -1.52*lift+0.21*lift*sin(6*t)
            s.lift=2.13*lift;s.pitch = -0.88*lift;s.tilt=0.082*lift
            s.blink=ramp(0.63,0.88)*(1-ramp(1.85,2.21))
            s.tail=0.55*lift;desk.z=0.71*lift
            // Let the working sprite keep both hands on the keyboard.
        case .reading:
            let h=ramp(0,0.41)*(1-ramp(1.08,1.64))
            s.look = -0.92*h;s.pitch=0.52*h;s.tilt = -0.119*h;s.lift=1.7*h
            s.blink=ramp(0.42,0.52)*(1-ramp(0.55,0.73))
        case .bedtime:s=IdleMotion.detail(.bedtime,t,1,0)
        case .asleep:
            // The standing artwork is still visible while her hands settle.
            s.blink=1
            s.lift = -2.4*(1-ramp(0,0.23))
        case .waking:s=IdleMotion.detail(.waking,t,1,0)
        default:break
        }
    }
}
