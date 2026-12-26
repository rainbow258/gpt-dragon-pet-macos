import Foundation

extension IdleMotion {
    // The artist's eyes, smile and blink timing remain independent of the
    // hands. The two wrists and each prop use one shared progress value.
    static func leisure(_ g:Gesture,_ t:Float)->Offset {
        let end=g.duration
        func ramp(_ a:Float,_ b:Float)->Float {smooth((t-a)/(b-a))}
        func hold(_ a:Float,_ b:Float,_ c:Float,_ d:Float)->Float {ramp(a,b)*(1-ramp(c,d))}
        let active=hold(0,0.44,end-0.55,end)
        let hands=hold(0.11,0.27,end-0.32,end-0.12)
        let lift=hold(0.19,1.09,end-1.16,end-0.22)
        let prep=active*(1-lift)
        var s=Offset()
        s.habit=V(0,hands,lift,t)
        s.pitch=0.85*prep
        s.lift = -2.5*prep
        s.wings = -0.42*prep
        switch g {
        case .tea:
            let sip=hold(1.0,1.77,3.45,4.12)
            let swallow=hold(1.96,2.21,2.26,2.53)+hold(2.8,3.01,3.08,3.39)
            s.habit.x=1
            s.prop=V(sip,swallow,ramp(1.81,3.42),0)
            s.pitch+=lift*(0.67-0.61*sip)
            s.tilt=lift*(0.05-0.077*sip)
            s.look = -0.18*lift
            s.lift+=0.9*sip+0.59*swallow
            s.features.w=0.59*hold(1.43,1.69,3.56,3.84)
            s.features.y=0.57*hold(2.02,2.42,4.24,4.9)
            s.blink=hold(0.44,0.54,0.59,0.73)+hold(2.39,2.61,3.87,4.26)
            s.happyEyes=hold(2.19,2.39,4.18,4.43)
            s.smile=hold(3.72,4.03,4.54,5.08)
            s.tail=sin(4.3*t)*sip
        case .book:
            let page=ramp(3.28,4.50)
            let scan = -0.74+1.36*ramp(1.06,1.96)-1.33*ramp(1.96,2.11)+1.32*ramp(2.11,3.15)
                - 1.29*ramp(3.68,4.31)+1.28*ramp(4.55,5.40)-1.27*ramp(5.4,5.58)+1.23*ramp(5.58,6.49)
            s.habit.x=2
            s.prop=V(page,hold(3.02,3.56,3.98,4.69),0,0)
            s.pitch+=lift*(0.88-0.24*sin(page*Float.pi))
            s.look=scan*lift
            s.tilt=lift*(0.021*scan-0.027)
            let blink=hold(0.46,0.55,0.59,0.74)+hold(4.21,4.31,4.36,4.52)+hold(6.51,6.61,6.66,6.82)
            s.blink=blink
            s.smile=hold(5.6,6.18,6.57,7.12)*0.7
        case .wish:
            let bow=hold(0.64,1.48,3.21,4.04)
            let follow=hold(3.38,4.12,4.45,5.17)
            s.habit.x=3
            s.prop=V(bow,follow,0,0)
            s.look=0.58*follow
            s.pitch+=0.76*bow-0.74*follow
            s.tilt=0.037*bow-0.062*follow
            s.lift+=1.04*follow-1.66*bow
            s.happyEyes=lift
            s.blink=hold(1.04,1.33,3.37,3.73)
            s.smile=hold(1.15,1.71,4.18,4.84)
            s.features.y=bow*0.68
            s.wings = -0.52*bow+0.41*follow
        case .swing:
            let swing=hold(0.92,1.52,5.37,6.04)
            let theta=(t-0.94)*5.6+0.44*sin(t*2.47)
            s.habit.x=4
            let seat=hold(0.51,0.56,6.19,6.24)
            s.prop=V(swing*sin(theta),swing*sin(theta+3.43),swing*cos(theta-0.38),seat)
            s.pitch+=lift*0.27
            s.lift+=lift*(-3.2+0.57*s.prop.z)
            s.tilt=lift*0.046*sin(t*2.7)
            s.look=lift*(0.61-1.24*ramp(2.37,2.74)+0.64*ramp(4.87,5.4))
            s.arms=0
            s.blink=hold(0.45,0.55,0.64,0.79)+hold(2.26,2.37,2.41,2.55)+hold(4.34,4.5,5.03,5.26)
            s.happyEyes=hold(4.1,4.27,5.3,5.54)
            s.smile=hold(3.68,4.26,5.25,5.72)*0.8
            s.tail = -s.prop.z*0.65
        default:break
        }
        return s
    }
}
