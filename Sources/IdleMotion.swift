import Foundation

// This timeline never claims a reaction. A click, a new task or a nap
// immediately takes precedence, even halfway through a gesture.
struct IdleMotion {
    private(set) var current:Gesture?
    private var elapsed:Float=0, delay:Float=4.5, direction:Float=1
    private var bag=[Gesture]()
    private(set) var explicit=false
    private var last:Gesture?
    var light=Daylight.daytime
    var holdBook=false
    mutating func schedule(_ g:Gesture,side:Float) {
        current=g;explicit=false;elapsed=0;direction=side
    }
    mutating func play(_ gesture:Gesture, side:Float=1) {
        current=gesture;explicit=true;elapsed=0;direction=side
    }
    mutating func clear() {
        current=nil;explicit=false;elapsed=0;delay=4.5
    }
    mutating func step(_ dt:Float,allowed:Bool,cursor:Float,blinking:Bool=false)->Offset {
        guard allowed || explicit else {clear();return Offset()}
        if current == nil {
            delay-=dt
            if delay>0 || blinking {return Offset()}
            if bag.isEmpty {
                bag=light.habits()
                if bag.last==last {bag.swapAt(0,bag.count-1)}
            }
            current=bag.removeLast();last=current
            direction = (current == .peek && abs(cursor)>0.05) ? (cursor<0 ? -1:1) : (Bool.random() ? -1:1)
            elapsed=0
        }
        guard let gesture=current else {return Offset()}
        if !(gesture == .bookNap && holdBook && elapsed>=8.8) {elapsed+=dt}
        let t=elapsed
        func pulse(_ start:Float,_ rise:Float,_ hold:Float,_ fall:Float)->Float {
            smooth((t-start)/rise)*smooth((start+rise+hold+fall-t)/fall)
        }
        var s=Offset()
        switch gesture {
        case .glance:
            // Look first, pause, then let the head catch up.
            s.look=direction*(pulse(0,0.22,0.69,0.38)-0.72*pulse(1.12,0.24,0.42,0.52))
            s.tilt=direction*(0.13*pulse(0.10,0.43,0.52,0.48)-0.06*pulse(1.31,0.35,0.2,0.55))
            s.tail=1.18*sin(5.2*t)*pulse(0,0.48,0.98,0.86)
            s.blink=pulse(1,0.09,0.02,0.12)
        case .stretch:
            let reach=pulse(0.17,0.6,0.48,0.85)
            s.lift=3.5*reach-0.9*pulse(0,0.15,0,0.25)
            s.arms=reach
            s.wings = -1.48*reach+0.62*sin(t*10.8)*pulse(0.77,0.3,0.55,0.57)
            s.happyEyes=pulse(0.10,0.18,1.41,0.16)
            s.blink=pulse(0.31,0.13,0.71,0.19)
            s.tail = -1.42*pulse(0.19,0.66,0.4,0.93)
        case .nod:
            s.happyEyes=pulse(0,0.12,1.54,0.18)
            s.blink=pulse(0.13,0.13,1.12,0.18)
            s.smile=pulse(0.13,0.19,1.07,0.25)
            s.lift = -3.1*pulse(0.16,0.29,0.04,0.34)-1.88*pulse(0.85,0.23,0.02,0.36)
            s.tilt=0.078*pulse(0.05,0.44,0.68,0.82)
            s.wings=0.82*sin(9.5*t)*pulse(0,0.26,0.85,0.59)
            s.tail=1.1*sin(t*5.8)*pulse(0.07,0.39,0.78,0.87)
        default:s=Self.detail(gesture,t,direction,cursor)
        }
        if t>=gesture.duration {
            clear()
            delay=Float.random(in:7.5...14.5)
        }
        return s
    }
}
