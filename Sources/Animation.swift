import Foundation
typealias V = SIMD4<Float>
func limit(_ v:Float,_ lo:Float = 0,_ hi:Float = 1)->Float { min(hi,max(lo,v)) }
func smooth(_ x:Float)->Float { let v=limit(x); return v*v*(3-2*v) }
struct Params {
    var clock=V.zero, face=V.zero, follow=V.zero, body=V.zero, mixin=V.zero, greeting=V.zero
    var typing=V.zero, idle=V.zero
    var features=V.zero,touch=V.zero,effects=V.zero,reach=V.zero,elbow=V.zero
    var desk=V.zero,physics=V.zero,natural=V.zero
    var habit=V.zero,prop=V.zero,secondary=V.zero,fabric=V.zero
}
struct Spring {
    var x:Float=0, v:Float=0
    mutating func step(_ target:Float,_ dt:Float,_ freq:Float,_ damp:Float=0.83) {
        let n=Int(dt*120)+1, h=dt/Float(n)
        for _ in 0..<n {
            v += (freq*freq*(target-x)-2*damp*freq*v)*h
            x += v*h
        }
    }
}
enum Pose:Int,CaseIterable {
    case idle, work, smile, wave, wink, clap, shy, sleep
    var isGreeting:Bool { self == .wave || self == .wink }
    var file:String { ["idle/00","running/00","idle/03","jumping/00","jumping/02","review/01","waiting/03","failed/03"][rawValue] }
}
enum Mood: Int {
    case auto,free,work,nap
}
final class Animation {
    var mode=Mood.auto, busy=false, tracking=true, doze=true
    var idleGestures=true
    private(set) var idleMotion=IdleMotion()
    var gaze=SIMD2<Float>.zero, drag:Float=0
    var pointerSide:Float=0
    var holding=false, idleSeconds:Double=0
    private(set) var routine=Routine()
    private var pickup=Spring(), legs=Spring(), landing=Spring(), wasHeld=false
    private var pupilX=Spring(),pupilY=Spring(),ear=Spring(),tuft=Spring()
    private var plume=Spring(),farWing=Spring(),hem=Spring(),sleeves=Spring()
    private var earAt:Float=5.7
    private var heldTime:Float=0
    var day=DailyRhythm()
    var affection:Float=0
    var landingSpot=Landing.plain
    private var lastIdle=IdleMotion.Offset()
    private var retiring:PutAway?
    private var curl=Spring(),slide=Spring(),pet=Spring()
    private var flickAt:Float=1.35, drift=SIMD2<Float>.zero
    private var blinkLength:Float=1
    private var wasReturning=false
    var canNotice:Bool {
        !holding && reaction==nil && preview==nil && routine.stage == .rest &&
            idleMotion.current==nil && retiring==nil && pose == .idle
    }
    var canFollowPointer:Bool {canNotice || idleMotion.current == .curious}
    enum Preview {case work, sleep, recess}
    private var preview:Preview?
    private var previewTime:Float=0
    func demonstrate(_ sequence:Preview) {
        cancel()
        routine.start(.rest)
        preview=sequence;previewTime=0
    }
    func play(_ gesture:IdleMotion.Gesture,side:Float=1) {
        retiring=nil;preview=nil;reaction=nil;idleMotion.play(gesture,side:side)
    }
    func cancel() {
        preview=nil;reaction=nil;idleMotion.clear()
    }
    func finishedWork() {
        if pose == .work { routine.finish() }
        else if !holding { react(.clap) }
    }
    var pose=Pose.idle, previous=Pose.idle, reaction:Pose?
    private var seconds:Float=0, change:Float=1, age:Float=0, duration:Float=0
    private var joints=V.zero
    private var palms=SIMD2<Float>.zero
    private var typing=V.zero, typingTime:Float=0
    private var blinkAt:Float=2.73, blinkCount=0
    private var x=Spring(),y=Spring(),head=Spring(),locks=Spring(),tail=Spring(),picked=Spring(),wing=Spring(),nod=Spring()
    func react(_ to:Pose) {
        retiring=nil;preview=nil
        idleMotion.clear()
        // Ignore repeat triggers while the same hand motion is in progress.
        if (to.isGreeting || to == .clap) && reaction == to && pose == to { return }
        reaction=to; age=0
        switch to {
        case .smile:duration=1.78
        case .wave:duration=1.64
        case .clap:duration=2.10
        case .shy:duration=2.24
        case .wink:duration=1.52
        case .sleep:duration=6
        default:duration=4.5
        }
    }
    // Two small passes, phased from the click. The forearm leads the hand.
    static func greeting(_ progress:Float) -> V {
        let a=limit(progress)
        let envelope=smooth((a-0.045)/0.16)*smooth((0.98-a)/0.20)*(1-0.18*a)
        let phase=Float.pi * 4.0 * (a-0.08)/0.90
        let forearm = (-0.054 - 0.093 * sin(phase)) * envelope
        let wrist = (-0.048 - 0.255 * sin(phase-0.47)) * envelope
        return V(forearm,wrist,0,0)
    }
    // Wrist separation and lift in sprite pixels. Hands close as the feet
    // land, briefly touch, then rebound with less energy on the second clap.
    static func applause(_ t:Float) -> SIMD2<Float> {
        func beat(_ start:Float,_ peak:Float,_ end:Float) -> Float {
            smooth((t-start)/(peak-start))*smooth((end-t)/(end-peak))
        }
        let open=beat(0.06,0.34,0.54) + 0.82*beat(0.61,0.90,1.09)
        let settle=beat(1.17,1.35,1.68)
        let lift=beat(0.35,0.54,0.77) + 0.8*beat(0.90,1.09,1.34)
        return SIMD2(4.1*open+0.8*settle,0.96*lift-0.55*open)
    }
    // Contact times alternate between the two hands. Short clusters are
    // separated by reading pauses with both sets of fingers near the keys.
    private static let taps:[Float] = [
        0.22,0.39,0.55,0.71,0.93,1.10,1.29,1.51,
        1.95,2.09,2.26,2.42,2.64,2.83,3.04,3.22,3.41,3.61,
        4.19,4.40,4.56,4.71,4.89,5.10,5.37,5.58
    ]
    static func keystrokes(_ t:Float)->V {
        var result=V.zero
        for (index,contact) in taps.enumerated() {
            let phase=t-contact
            if phase < -0.24 { break }
            if phase > 0.20 { continue }
            let hand=index%2
            let reach=Float((index*3)%7-3)/3
            let up=smooth((phase+0.227)/0.127)*smooth(-phase/0.100)
            let rebound=smooth((phase-0.018)/0.084)*smooth((0.196-phase)/0.094)
            result[hand]=max(result[hand],up*(0.91+0.09*reach)+0.36*rebound)
            result[2+hand]+=reach*smooth((phase+0.21)/0.14)*smooth((0.15-phase)/0.12)
        }
        return result
    }
    @discardableResult func frame(_ delta:Float)->Params {
        let dt=limit(delta,0.0001,0.05)
        seconds+=dt;age+=dt;change+=dt
        let t=seconds
        if age>duration {reaction=nil}
        if holding {cancel();retiring=nil;slide=Spring()}
        if wasHeld && !holding {
            landing.v=15
            switch landingSpot {
            case .plain:react(.smile)
            case .bottom:play(.swing)
            case .left,.right:play(.edge,side:landingSpot == .left ? -1:1)
            }
            landingSpot = .plain
        }
        var work=(mode == .auto && busy) || mode == .work
        let bookBed=idleMotion.current == .bookNap && !idleMotion.explicit && idleGestures && doze && idleSeconds>=168
        idleMotion.holdBook=bookBed
        var nap=mode == .nap || (!work && doze && idleSeconds>180 && !bookBed)
        // A preview borrows the normal timelines without changing saved settings.
        if let sequence=preview {
            let before=previewTime
            previewTime+=dt
            work=sequence != .sleep && previewTime<6.2
            nap=sequence == .sleep && previewTime<4.5
            if sequence == .recess {
                if before<1.85 && previewTime>=1.85 {routine.start(.recess)}
                if previewTime>=6.2 {preview=nil}
            } else if sequence == .work {
                if before<3.4 && previewTime>=3.4 {routine.start(.reading)}
                if before<6.2 && previewTime>=6.2 {routine.finish()}
                if previewTime>7.5 {preview=nil}
            } else if previewTime>6.85 {preview=nil}
        }
        wasHeld=holding
        heldTime=holding ? heldTime+dt:0
        pickup.step(holding ? 1:0,dt,17,0.86)
        legs.step(holding ? 0.63*sin(heldTime*7.8)+drag:0,dt,12,0.41)
        landing.step(0,dt,15,0.43)
        // A job may begin during a sip or page turn. Delay the laptop,
        // never a drag, until the last hand has cleared the prop.
        if (work || nap) && !holding && reaction==nil && pose == .idle && !idleMotion.explicit &&
            retiring==nil && (lastIdle.habit.y>0.12 || lastIdle.reach.z>0.05) {
            retiring=PutAway(start:lastIdle)
            idleMotion.clear()
        }
        if retiring != nil {work=false;nap=false}
        if day.breakDue(dt,working:work && preview==nil,canPause:routine.stage == .typing && reaction==nil && !holding) {
            routine.start(.recess)
        }
        let clapDue=routine.waitingForClap && !work && !holding && !idleMotion.explicit && reaction==nil
        let normal=routine.update(dt,work:work,nap:nap,interrupted:holding || reaction != nil || idleMotion.explicit)
        if clapDue && routine.stage != .closing {react(.clap)}
        let target=holding ? Pose.smile : (reaction ?? normal)
        if target != pose {
            previous=pose;pose=target;change=0
            nod.v=(pose == .work || previous == .work || pose == .sleep || previous == .sleep) ? 0.6:4.8
        }
        // Ambient gaze eases back to centre when the mouse rests. Keep its
        // direction separately for the occasional peek, and let a blink finish.
        let cursor=abs(gaze.x)>0.05 ? gaze.x:pointerSide
        let inBlink=t>=blinkAt && t<blinkAt+0.29*blinkLength
        let allowed=idleGestures && pose == .idle && routine.stage == .rest && retiring==nil && preview==nil
        idleMotion.light=day.light
        if let g=day.idle(dt,away:idleSeconds,available:allowed && canNotice && !inBlink,doze:doze) {
            idleMotion.schedule(g,side:cursor<0 ? -1:1)
        }
        // Leave time for the last reading scene before the three-minute nap.
        let windingDown=doze && idleSeconds>=159 && idleSeconds<180 && idleMotion.current==nil
        var idle=idleMotion.step(dt,allowed:allowed && !windingDown,cursor:tracking ? cursor:0,blinking:inBlink)
        if var exit=retiring {
            idle=exit.frame(dt)
            retiring=exit.elapsed>=exit.duration ? nil:exit
        }
        lastIdle=idle
        var desk=V.zero
        routine.poseOffsets(&idle,desk:&desk)
        let returning=routine.stage == .waking || idleMotion.current == .welcome ||
            (idleMotion.current == .bookNap && idle.habit.w>5.5 && idle.blink<0.75)
        let nuzzling=idleMotion.current == .nuzzle
        pet.step(nuzzling ? affection:0,dt,10)
        if nuzzling {
            let toward=tracking ? limit(gaze.x*4,-1,1):0
            idle.tilt+=pet.x*toward*0.066
            idle.lift+=1.4*pet.x;idle.features.y=min(1,idle.features.y+pet.x*0.26)
        }
        slide.step(idle.slide,dt,22,0.98)
        if t>=flickAt {
            flickAt=t+Float.random(in:1.4...3.9)
            drift=SIMD2(Float.random(in:-0.13...0.13),Float.random(in:-0.082...0.082))
        }
        let subtle:Float=canNotice && !inBlink && abs(gaze.x)<0.3 ? 1:0
        let focus:Float=pose == .sleep || !tracking ? 0 : (1-idle.habit.y)
        let desiredX=gaze.x*focus*(1-abs(idle.look))+idle.look
        let desiredY=gaze.y*focus*(1-abs(idle.pitch))+idle.pitch
        // Eyes lead a turn. Ease the cheeks and head in after them.
        pupilX.step(desiredX+drift.x*subtle,dt,26,0.86);pupilY.step(desiredY+drift.y*subtle,dt,23,0.89)
        let reading=idle.habit.x==2 ? idle.habit.z:0
        x.step(desiredX*(1-0.65*reading),dt,8.1); y.step(desiredY,dt,8.6)
        picked.step(drag,dt,12,0.56)
        let a=age/max(0.01,duration)
        let joy:Float=pose == .clap || pose == .smile || pose == .wink ? 1 : 0
        let changingPosture=(pose == .idle && (previous == .sleep || previous == .work))
            || (previous == .idle && (pose == .sleep || pose == .work))
        let blend=smooth(change/(changingPosture ? 0.232:0.112))
        let napF:Float=pose == .sleep ? blend:(previous == .sleep ? 1-blend:0)
        let poseTilt:Float=(pose == .shy ? -0.057 : 0)+(pose == .smile ? 0.052 : 0)
        let tilt=0.063*x.x + 0.017*sin(t*1.24) + poseTilt + idle.tilt
        head.step(tilt,dt,7.4,0.68)
        locks.step(head.x*8+0.47*sin(t*1.96)-picked.x*1.26,dt,5.1,0.61)
        let active:Float=pose == .work ? 1 : 0
        let tailTarget=(1-0.5*napF)*sin(t*1.94+0.36*sin(t*1.3)) + 0.5*joy*sin(t*8)
        tail.step(tailTarget+idle.tail,dt,6,0.61)
        let wingTarget=sin(t*2.35)*0.57 + (joy+abs(picked.x))*sin(t*11)*0.86-0.68*napF
        wing.step(wingTarget+idle.wings+pickup.x*0.94*sin(heldTime*14),dt,13,0.57)
        if t>=earAt {
            earAt=t+Float.random(in:6.8...14.7)
            if pose == .idle && routine.stage == .rest {ear.v+=18}
        }
        let sleepy:Float=(idleMotion.current == .drowsy || idleMotion.current == .yawn || idleMotion.current == .bookNap || routine.stage == .bedtime) ? idle.blink:0
        let perk=abs(idle.touch.x)+idle.effects.z+idle.features.y*0.55
        if returning && !wasReturning {ear.v+=14}
        wasReturning=returning
        if idleMotion.current == .horn {ear.v+=dt*116*idle.touch.x.magnitude*sin(t*26)}
        ear.step(perk*0.73+abs(head.v)*0.48-napF*0.32,dt,21,0.38)
        let mood=joy*0.53+idle.smile*0.38+perk*0.78-0.88*napF-0.72*sleepy
        tuft.step(mood-0.47*y.x+0.15*sin(t*2.3)-0.43*landing.x,dt,11,0.49)
        plume.step(tail.x,dt,6.4,0.67)
        let coil=canNotice ? pow(max(0,sin(t*0.46)),8):0
        curl.step(coil+0.46*joy,dt,6.4,0.66)
        farWing.step(wing.x+0.17*sin(t*1.57),dt,16,0.73)
        let skirt=picked.x*1.53+head.v*0.56+landing.x*0.74+0.26*sin(t*1.83)
        hem.step(skirt+desk.y*0.66+idle.prop.w*0.24,dt,7.6,0.56)
        sleeves.step(idle.arms+0.21*idle.lift+0.93*landing.x+0.31*sin(t*1.88),dt,12,0.54)
        nod.step(0,dt,13,0.52)
        // Each idle gesture already has a blink. Keep spontaneous blinks
        // outside that window so the lids don't flick open and shut twice.
        if (idleMotion.current != nil || retiring != nil || routine.paused || routine.stage == .bedtime || routine.stage == .waking) && blinkAt >= t-dt && blinkAt < t+0.6 {
            blinkAt=t+0.6
        }
        let blinkAge=(t-blinkAt)/blinkLength
        let closed=smooth(blinkAge/0.089)*(1-smooth((blinkAge-0.115)/0.135))
        if blinkAge>0.29 {
            blinkCount+=1
            blinkLength=Float.random(in:0.87...1.17)
            blinkAt=t+(blinkCount%9==3 ? 0.17:Float.random(in:2.58...4.88))
        }
        let breathing=sin(t*1.88)+0.14*sin(t*3.76+0.9)
        let echo=0.065*sin(t*1.3)
        let bounce=pose == .clap ? 8*abs(sin(min(age,1.12)*5.61))*max(0,1-age*0.72) : 0
        let hop=Float(bounce)+pickup.x*7
        let lean=head.x+joy*0.039*sin(age*6.8)+napF*0.058
        var params=Params()
        params.clock=V(t,breathing,hop,nod.x)
        params.natural=V(slide.x,0.22+0.14*sin(t*1.9)+0.26*abs(pupilX.x),
                         limit(locks.x-head.x*8,-1.6,1.6),curl.x)
        params.face=V(x.x*0.94+echo,y.x*0.91+active*0.17*sin(4.1*t)+napF*0.8,lean,max(closed,idle.blink))
        params.follow=V(locks.x-head.x*8,locks.x,tail.x,wing.x)
        params.body=V(picked.x,joy*(1+0.59*sin(t*6.9)),napF,holding ? (t*0.7).truncatingRemainder(dividingBy:1) : min(a,1))
        params.idle=V(idle.lift,idle.arms,idle.happyEyes,0)
        params.effects=idle.effects;params.features=idle.features;params.touch=idle.touch
        params.reach=idle.reach;params.elbow=idle.elbow;params.desk=desk
        params.physics=V(legs.x,landing.x,pickup.x,-0.42*limit(slide.x/88,-1,1))
        params.habit=idle.habit;params.prop=idle.prop
        params.secondary=V(ear.x,tuft.x,plume.x,farWing.x)
        params.fabric=V(pupilX.x-x.x,pupilY.x-y.x,hem.x,sleeves.x)
        params.mixin=V(Float(pose.rawValue),Float(previous.rawValue),blend,idle.smile)
        if routine.stage == .sitting {typingTime=0;typing = .zero}
        else if pose == .work && routine.stage == .typing {
            typingTime=(typingTime+dt).truncatingRemainder(dividingBy:6.0)
            typing=Self.keystrokes(typingTime)
        } else if pose == .work {
            if routine.time>=0.28 {typing = .zero} else {typing *= max(0,1-dt*21)}
            if routine.stage == .reading || routine.stage == .recess {typingTime=0}
        } else if previous != .work || params.mixin.z >= 1 { typing = .zero }
        params.typing=typing
        if pose.isGreeting {
            let target=Self.greeting(a)
            joints += (target-joints)*min(1,dt*24)
        } else if !previous.isGreeting || params.mixin.z >= 1 {
            joints = .zero
        }
        params.greeting=joints
        if pose == .clap { palms=Self.applause(age) }
        else if previous != .clap || params.mixin.z >= 1 { palms = .zero }
        params.greeting.z=palms.x
        params.greeting.w=palms.y
        return params
    }
}
