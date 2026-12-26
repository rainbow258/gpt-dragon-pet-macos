import Foundation

// Wall time is supplied by the app. Animation clocks run only while visible.
enum Daylight {
    case morning, afternoon, night, daytime
    init(hour:Int) {
        switch hour {
        case 5..<11:self = .morning
        case 12..<18:self = .afternoon
        case 23,0...4:self = .night
        default:self = .daytime
        }
    }
    // Keep every original habit in the bag. Bring two appropriate gestures
    // forward without turning the first three slots into a fixed playlist.
    func habits()->[IdleMotion.Gesture] {
        var bag=IdleMotion.Gesture.habits.shuffled()
        let favorites:[IdleMotion.Gesture]
        switch self {
        case .afternoon:favorites=[.tea,.book,.swing]
        case .night:favorites=[.drowsy,.wish,.book]
        case .morning:favorites=[.stretch,.glance,.butterfly]
        case .daytime:return bag
        }
        for (i,g) in favorites.shuffled().prefix(2).enumerated() {
            bag.removeAll{$0==g}
            bag.insert(g,at:bag.count-Int.random(in:0...2)-i)
        }
        return bag
    }
}

struct DailyRhythm {
    var light=Daylight.daytime
    var morningPending=false
    var working:Float=0
    private var awayStep=0
    private var nextYawn:Float=95
    private var readBeforeBed=true
    private var previousAway:Double=0
    private var greetFor:Float=0
    mutating func idle(_ dt:Float,away:Double,available:Bool,doze:Bool)->IdleMotion.Gesture? {
        if away<previousAway {
            awayStep=0
            if previousAway>=45 && previousAway<168 && away<1 {greetFor=3}
        }
        greetFor=max(0,greetFor-dt)
        defer { previousAway=away }
        if light == .night {nextYawn-=dt}
        guard available else{return nil}
        if morningPending && light == .morning && away<12 {
            morningPending=false
            return .morning
        }
        if greetFor>0 {greetFor=0;return .welcome}
        if doze && away>=168 && away<171 && awayStep<3 {
            awayStep=3
            defer {readBeforeBed.toggle()}
            return readBeforeBed ? .bookNap:.yawn
        }
        if away>=112 && away<150 && awayStep<2 {awayStep=2;return .drowsy}
        if away>=45 && away<90 && awayStep<1 {awayStep=1;return .glance}
        if light == .night && nextYawn<=0 && away<100 {
            nextYawn=Float.random(in:120...220)
            return .yawn
        }
        return nil
    }
    mutating func breakDue(_ dt:Float,working active:Bool,canPause:Bool)->Bool {
        guard active else {working=0;return false}
        working+=dt
        guard working>=1500 && canPause else {return false}
        working=0
        return true
    }
}

// Detect a slow approach, a pause in front of the face, repeated strokes and
// a complete circle. No global mouse hooks, stored paths or extra permissions.
struct PointerMotion {
    private var last=SIMD2<Float>.zero
    private var dwell:Float=0, arc:Float=0, still:Float=0, cooldown:Float=0
    private var strokes:Float=0, strokeGap:Float=0, direction:Float=0
    private var turned=false, noticed=false, ready=false
    var affection:Float=0
    mutating func sample(_ p:SIMD2<Float>,dt:Float,tracking:Bool,petting:Bool)->IdleMotion.Gesture? {
        defer {last=p;ready=true}
        let r=p-SIMD2<Float>(96,87), prev=last-SIMD2<Float>(96,87)
        let d=hypot(r.x,r.y), old=hypot(prev.x,prev.y)
        let dx=p.x-last.x, distance=hypot(dx,p.y-last.y)
        cooldown=max(0,cooldown-dt)
        strokeGap+=dt
        affection=max(0,affection-dt*0.38)
        guard ready && distance<95 else {arc=0;dwell=0;strokes=0;return nil}
        if strokeGap>0.36 || !petting {strokes=0;turned=false;direction=0}
        if petting && p.x>57 && p.x<136 && p.y>34 && p.y<77 && abs(dx)>0.18 {
            if direction*dx<0 && strokes>14 {turned=true}
            direction=dx;strokeGap=0
            strokes+=min(15,abs(dx))
            if turned && strokes>54 {
                strokes=0;turned=false
                affection=min(1,affection+0.72)
                if cooldown<=0 {cooldown=2.2;return .nuzzle}
            }
        }
        guard tracking else {dwell=0;arc=0;return nil}
        if d>98 {noticed=false}
        if d<72 && distance<1.3 {
            dwell+=dt
            if dwell>0.78 && !noticed && cooldown<=0 {
                noticed=true;cooldown=0.32;return .curious
            }
        } else {dwell=0}
        still=distance<0.35 ? still+dt:0
        guard d>46 && d<204 && old>46 && still<0.3 else {arc=0;return nil}
        let delta=atan2(prev.x*r.y-prev.y*r.x,prev.x*r.x+prev.y*r.y)
        if abs(delta)>0.86 {arc=0;return nil}
        arc+=delta
        if abs(arc)>5.82 && cooldown<=0 {arc=0;cooldown=4.2;return .dizzy}
        return nil
    }
}

enum Landing:Equatable {
    case plain, bottom, left, right
    static func at(_ frame:CGRect,in screen:CGRect)->Landing {
        // A corner can match both axes. Prefer a seat if the feet are nearer.
        let left=frame.minX-screen.minX, right=screen.maxX-frame.maxX
        let bottom=frame.minY-screen.minY
        if bottom<=16 && bottom<=min(left,right) {return .bottom}
        if min(left,right)<=14 {return left<right ? .left:.right}
        return .plain
    }
}

extension IdleMotion {
    static func living(_ g:Gesture,_ t:Float,_ side:Float)->Offset {
        var s=Offset()
        func pulse(_ a:Float,_ b:Float,_ c:Float,_ d:Float)->Float {
            smooth((t-a)/(b-a))*(1-smooth((t-c)/(d-c)))
        }
        switch g {
        case .morning:
            let rise=pulse(0.68,1.56,2.04,2.88)
            let sleepy=1-smooth((t-0.36)/0.58)
            s.blink=sleepy+pulse(1.04,1.31,2.06,2.4)
            s.happyEyes=pulse(0.88,1.07,2.65,2.88)
            s.pitch=0.66*sleepy-0.58*rise
            s.tilt=0.097*sleepy-0.066*rise
            s.arms=rise;s.lift=3.9*rise-2*sleepy;s.wings = -1.36*rise
            s.smile=pulse(1.24,1.77,3.11,3.76);s.features.y=s.smile*0.5
            s.tail=0.75*rise
        case .welcome,.curious:
            let h=pulse(0.08,0.52,1.11,1.9)
            s.look=side*0.44*pulse(0,0.17,1.1,1.67)
            s.tilt=side*0.119*h;s.lift=1.94*h;s.pitch = -0.28*h
            s.blink=pulse(0.64,0.76,0.84,1.03)
            s.smile=h*(g == .welcome ? 1:0.47)
            s.happyEyes=g == .welcome ? h:0
            s.features.y=0.33*h
        case .dizzy:
            let h=pulse(0,0.24,1.34,2.3)
            let sway=sin(7.8*t)*exp(-t*1.15)
            s.tilt=0.24*sway*side*h;s.look = -0.86*h*sway
            s.pitch=0.35*h;s.lift = -1.65*h
            s.blink=pulse(0.25,0.38,0.46,0.65)+pulse(0.87,1.01,1.14,1.32)
            s.features.w=0.32*h;s.smile=pulse(1.37,1.67,1.9,2.28)
        case .yawn:
            let yawn=pulse(0.36,1.08,1.6,2.33)
            s.pitch = -0.81*yawn;s.lift=2.3*yawn;s.tilt=0.09*yawn
            s.wings = -0.66*yawn;s.blink=pulse(0.44,0.92,1.74,2.32)
            s.features.w=0.86*yawn;s.smile=pulse(2.32,2.54,2.7,3.18)
        case .edge:
            let hide=pulse(0,0.61,0.87,1.48),peek=pulse(0.87,1.46,2.62,3.38)
            s.slide=side*(136*hide+88*peek)
            s.look = -side*0.84*peek;s.tilt = -side*0.065*peek
            s.pitch=0.35*hide;s.lift = -1.3*hide+2.1*peek
            s.blink=pulse(0.41,0.52,0.79,1.02)+pulse(2.0,2.12,2.2,2.38)
            s.smile=peek;s.features.y=0.43*peek
        case .bookNap:
            // Keep a single painted grip through the nod, sleep and wake.
            // A settled page never flips backwards on the way out.
            if t<5.5 {return leisure(.book,t)}
            let drop=pulse(5.51,6.17,6.29,6.78)*0.56+pulse(6.86,7.78,9.31,10.19)
            let sleep=pulse(6.93,7.57,9.45,10.01)
            let lower=smooth((t-10.53)/1.17)
            s=leisure(.book,5.5+2.3*lower)
            s.look *= 1-smooth((t-5.5)/0.53)
            s.tilt=0.085*drop-0.04*(1-lower)
            s.blink=0.81*pulse(5.59,6.04,6.32,6.65)+sleep
            s.lift-=3.18*drop;s.pitch+=0.18*drop
            s.habit.z-=0.28*drop
            s.wings-=0.63*drop;s.smile=pulse(9.74,10.2,10.58,11.55)
        default:break
        }
        return s
    }
}

// Withdraw a held object in chest space. Preserve the same page, finger
// masks and cup fill level until both arms have settled below the prop.
struct PutAway {
    let start:IdleMotion.Offset
    var elapsed:Float=0
    var duration:Float {start.armTarget == nil ? 0.46:0.78}
    mutating func frame(_ dt:Float)->IdleMotion.Offset {
        elapsed+=dt
        let u=min(1,elapsed/duration)
        var s=start
        let remain=1-smooth(u)
        if let arm=start.armTarget {
            s.reachTo(arm.amount*remain,wrist:arm.wrist,bend:arm.bend,angle:arm.angle)
            s.touch*=remain;s.tail*=remain
        }
        s.habit.y*=1-smooth((u-0.74)/0.24)
        s.habit.z*=1-smooth((u-0.06)/0.81)
        s.prop.y*=1-smooth(u/0.56)
        if s.habit.x==2 && s.prop.x>0 && s.prop.x<1 {
            let finish:Float=s.prop.x<0.5 ? 0:1
            s.prop.x+=(finish-s.prop.x)*smooth(u/0.46)
        }
        if s.habit.x==1 {s.prop.x*=1-smooth(u/0.54)}
        if s.habit.x==4 {
            s.prop.x*=remain;s.prop.z*=remain
            s.prop.w*=1-smooth((u-0.58)/0.14)
        }
        s.look*=remain;s.pitch=s.pitch*remain+0.34*sin(min(1,u)*Float.pi)
        s.lift=s.lift*remain-1.8*sin(min(1,u)*Float.pi)
        s.tilt*=remain;s.blink*=remain;s.features*=remain;s.smile*=remain
        return s
    }
}
