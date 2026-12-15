import Foundation
typealias V = SIMD4<Float>
func limit(_ v:Float,_ lo:Float = 0,_ hi:Float = 1)->Float { min(hi,max(lo,v)) }
func smooth(_ x:Float)->Float { let v=limit(x); return v*v*(3-2*v) }
struct Params {
    var clock=V.zero, face=V.zero, follow=V.zero, body=V.zero, mixin=V.zero, greeting=V.zero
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
    var gaze=SIMD2<Float>.zero, drag:Float=0
    var holding=false, idleSeconds:Double=0
    var pose=Pose.idle, previous=Pose.idle, reaction:Pose?
    private var seconds:Float=0, change:Float=1, age:Float=0, duration:Float=0
    private var joints=V.zero
    private var palms=SIMD2<Float>.zero
    private var blinkAt:Float=2.73, blinkCount=0
    private var x=Spring(),y=Spring(),head=Spring(),locks=Spring(),tail=Spring(),picked=Spring(),wing=Spring(),nod=Spring()
    func react(_ to:Pose) {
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
    @discardableResult func frame(_ delta:Float)->Params {
        let dt=limit(delta,0.0001,0.05)
        seconds+=dt;age+=dt;change+=dt
        let t=seconds
        if age>duration {reaction=nil}
        let work=(mode == .auto && busy) || mode == .work
        let nap=mode == .nap || (!work && doze && idleSeconds>180)
        let target=holding ? Pose.smile : (reaction ?? (nap ? .sleep : (work ? .work : .idle)))
        if target != pose {
            previous=pose;pose=target;change=0
            nod.v=4.8
        }
        let focus:Float=pose == .sleep ? 0 : (tracking ? 1 : 0)
        x.step(gaze.x*focus,dt,10); y.step(gaze.y*focus,dt,11)
        picked.step(drag,dt,12,0.56)
        let a=age/max(0.01,duration)
        let joy:Float=pose == .clap || pose == .smile || pose == .wink ? 1 : 0
        let napF:Float=pose == .sleep ? 1 : 0
        let poseTilt:Float=(pose == .shy ? -0.057 : 0)+(pose == .smile ? 0.052 : 0)
        let tilt=0.063*x.x + 0.017*sin(t*1.24) + poseTilt
        head.step(tilt,dt,7.4,0.68)
        locks.step(head.x*8+0.47*sin(t*1.96)-picked.x,dt,5.5,0.56)
        let active:Float=pose == .work ? 1 : 0
        tail.step((1-0.5*napF)*sin(t*1.94+0.36*sin(t*1.3)) + 0.5*joy*sin(t*8),dt,6,0.61)
        wing.step(sin(t*2.35)*0.57 + (joy+abs(picked.x))*sin(t*11)*0.86-0.68*napF,dt,13,0.57)
        nod.step(0,dt,13,0.52)
        let blinkAge=t-blinkAt
        let closed=smooth(blinkAge/0.089)*(1-smooth((blinkAge-0.115)/0.135))
        if blinkAge>0.29 {blinkAt+=([4.4,3.01,0.41,4.76,3.8,5.3,2.99] as [Float])[blinkCount%7];blinkCount+=1}
        let breathing=sin(t*1.88)+0.14*sin(t*3.76+0.9)
        let echo=0.12*sin(t*1.3)
        let bounce=pose == .clap ? 8*abs(sin(min(age,1.12)*5.61))*max(0,1-age*0.72) : 0
        let hop=Float(bounce)+(holding ? 4 : 0)
        let lean=head.x+joy*0.039*sin(age*6.8)+napF*0.058
        var params=Params()
        params.clock=V(t,breathing,hop,nod.x)
        params.face=V(x.x*0.94+echo,y.x*0.91+active*0.17*sin(4.1*t)+napF*0.8,lean,closed)
        params.follow=V(locks.x-head.x*8,locks.x,tail.x,wing.x)
        params.body=V(picked.x,joy*(1+0.59*sin(t*6.9)),napF,holding ? (t*0.7).truncatingRemainder(dividingBy:1) : min(a,1))
        params.mixin=V(Float(pose.rawValue),Float(previous.rawValue),smooth(change/0.112),smooth(1.8+2.1*sin(t*1.66)))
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
