import Foundation

// A gesture only supplies offsets to the underlying breathing and gaze springs.
extension IdleMotion {
    enum Gesture:Int,CaseIterable {
        case glance,stretch,nod,tailPlay,fringe,peek,butterfly,drowsy,sneeze
        case tea,book,wish,swing
        case horn,cheek,wing,tailTap,nuzzle,bedtime,waking
        case morning, welcome, curious, dizzy, yawn, edge, bookNap
        static let habits:[Gesture]=[.glance,.stretch,.nod,.tailPlay,.fringe,.peek,.butterfly,.drowsy,.sneeze,.tea,.book,.wish,.swing]
        var title:String {
            ["歪头张望","舒展翅膀","眯眼点头","玩尾巴","整理刘海","偷偷看你","蝴蝶落在角上","打个盹儿","打喷嚏","喝奶茶","看书翻页","闭眼许愿","坐下晃腿","摸龙角","戳脸颊","摸翅膀","戳尾巴","蹭蹭","准备睡觉","睡醒",
             "早安伸懒腰","欢迎回来","好奇歪头","绕晕眨眼","困倦哈欠","探出屏幕边缘","抱书打盹"][rawValue]
        }
        var duration:Float {
            switch self {
            case .morning:return 3.8
            case .bookNap:return 11.75
            case .edge:return 3.45
            case .dizzy:return 2.32
            case .yawn:return 3.2
            case .glance,.stretch,.nod:return 2.5
            case .butterfly:return 5.3
            case .tea:return 5.9
            case .book:return 7.8
            case .wish:return 5.4
            case .swing:return 6.8
            case .drowsy:return 4.35
            case .tailPlay,.fringe,.peek:return 3.25
            case .bedtime:return 3.1
            case .waking:return 2.2
            case .sneeze:return 2.85
            case .wing,.tailTap,.cheek:return 1.45
            default:return 1.95
            }
        }
    }
    struct Offset {
        var look:Float=0, tilt:Float=0, lift:Float=0, smile:Float=0, pitch:Float=0
        var happyEyes:Float=0, blink:Float=0, wings:Float=0, tail:Float=0, arms:Float=0
        var features=V.zero, touch=V.zero, effects=V.zero
        var reach=V.zero, elbow=V.zero
        var armTarget:ArmTarget?
        struct ArmTarget {
            let amount:Float, wrist:SIMD2<Float>, bend:SIMD2<Float>, angle:Float
        }
        var habit=V.zero, prop=V.zero, slide:Float=0
        // The arm bends at the elbow. Never scale the fingertip artwork.
        mutating func reachTo(_ amount:Float, wrist:SIMD2<Float>, bend:SIMD2<Float>, angle:Float) {
            armTarget=ArmTarget(amount:amount,wrist:wrist,bend:bend,angle:angle)
            let rest=SIMD2<Float>(69,139), mid=SIMD2<Float>(77,129)
            let arc=sin(Float.pi*amount)
            let raising=wrist.y<110
            let w=rest+(wrist-rest)*amount+SIMD2<Float>((raising ? -21 : -5)*arc,0)
            var e=mid+(bend-mid)*amount
            if raising {
                // Guide the elbow around the shoulder, keeping the forearm
                // extended as the wrist passes shoulder height.
                let shoulder=SIMD2<Float>(81,117)
                let axis=w-shoulder
                let span=max(1,hypot(axis.x,axis.y))
                let height=sqrt(max(0,17*17-span*span/4))
                let normal=SIMD2<Float>(axis.y,-axis.x)/span
                let bent=shoulder+axis*0.5+normal*height
                e+=(bent-e)*arc
            }
            let direction=atan2(w.x-e.x,e.y-w.y)
            let turn=raising ? limit(-2.4+(angle+2.4)*amount,direction-0.44,direction+0.44):angle
            reach=V(w.x,w.y,smooth(amount/0.068),turn)
            elbow=V(e.x,e.y,0,0)
        }
    }
    static func detail(_ g:Gesture,_ t:Float,_ side:Float,_ cursor:Float)->Offset {
        func pulse(_ start:Float,_ rise:Float,_ hold:Float,_ fall:Float)->Float {
            smooth((t-start)/rise)*smooth((start+rise+hold+fall-t)/fall)
        }
        var s=Offset()
        switch g {
        case .morning,.welcome,.curious,.dizzy,.yawn,.edge,.bookNap:
            return living(g,t,side)
        case .tea,.book,.wish,.swing:
            return leisure(g,t)
        case .tailPlay:
            let look=pulse(0,0.42,1.89,0.64)
            let reach=pulse(0.32,0.67,1.14,0.73)
            let pet=sin((t-1)*9)*pulse(0.92,0.18,0.95,0.21)
            s.look = -look;s.pitch=look*0.75;s.tilt = -0.115*look;s.lift = -2*look
            s.touch.z = -reach;s.tail=0.42*pet
            s.reachTo(reach,wrist:.init(57+pet*1.7,141+pet*1.6),bend:.init(71,130),angle:-2.50)
            s.blink=pulse(1.37,0.11,0.31,0.19);s.happyEyes=look
        case .fringe:
            let brush=pulse(0.16,0.78,1.09,0.86)
            let sweep=pulse(0.87,0.68,0.33,0.79)
            s.tilt=0.064*brush;s.pitch=0.65*brush;s.look = -0.32*brush
            s.touch.w=sweep;s.blink=pulse(0.81,0.13,0.76,0.20)
            s.reachTo(brush,wrist:.init(79-11*sweep,82+3*sweep),bend:.init(68-2*sweep,101),angle:0.44-0.40*sweep)
        case .peek:
            let away=pulse(0,0.41,0.53,0.29), glance=pulse(1.04,0.18,0.96,0.62)
            s.look = -side*away+side*glance;s.tilt = -0.067*side*away+side*0.099*pulse(1.14,0.38,0.71,0.63)
            s.pitch=0.39*away-0.18*glance;s.features.y=0.7*glance
            s.blink=pulse(1.02,0.085,0.035,0.12);s.smile=pulse(1.54,0.22,0.44,0.44)
        case .butterfly:
            let see=pulse(0.27,0.53,3.5,0.65)
            s.look=(0.72+0.18*cos(3*t))*see;s.pitch = -0.97*see
            s.tilt=see*(0.046*sin(2.3*t)-0.104);s.effects.x=min(t/5.3,1)
            s.blink=pulse(2.07,0.11,0.06,0.20);s.smile=pulse(2.44,0.45,0.95,0.65)
            s.tail=sin(4.8*t)*see*0.68
        case .drowsy:
            let dip=pulse(0.06,0.68,0.23,0.38)*0.56+pulse(1.26,0.83,0.51,0.19)
            let startle=pulse(2.64,0.17,0.05,0.49)
            s.lift = -6*dip+3.4*startle;s.pitch=dip-0.91*startle
            s.blink=pulse(0.05,0.52,0.43,0.31)+pulse(1.33,0.39,0.90,0.12)+pulse(3.36,0.08,0.015,0.13)
            s.tilt=dip*0.13-startle*0.063;s.wings = -1.22*startle
            s.look = -0.84*pulse(3.07,0.18,0.37,0.48);s.features.w=0.55*startle
            s.effects.z=startle
        case .sneeze:
            let inhale=pulse(0.06,0.71,0.07,0.15), sneeze=pulse(0.82,0.16,0.035,0.41)
            let surprised=pulse(1.33,0.20,0.54,0.44)
            s.pitch=sneeze-inhale*0.82;s.lift=2.9*inhale-5.8*sneeze
            s.tilt = -0.13*sneeze+0.09*surprised;s.look = -surprised
            s.blink=pulse(0.66,0.15,0.45,0.13)
            s.features.w=0.48*inhale+0.82*sneeze+0.5*surprised
            s.wings = -1.45*sneeze;s.tail=1.6*sneeze
            s.effects.y=limit((t-0.94)/0.97);s.effects.z=surprised
        case .horn:
            let h=pulse(0,0.25,0.69,0.87)
            s.touch.x=h*side;s.features.y=h;s.blink=pulse(0.13,0.12,0.53,0.26)
            s.happyEyes=h;s.tilt=0.1*h*side;s.pitch=0.8*h;s.lift = -2.2*h
        case .cheek:
            let h=pulse(0,0.16,0.51,0.58)
            s.features.x=h*side;s.features.y=h;s.happyEyes=1;s.smile=h
            s.tilt = -0.11*side*h;s.look=0.47*side*h
        case .wing:
            let h=pulse(0,0.15,0.70,0.53)
            s.effects.w=side;s.touch.y=h*sin(t*10.2)*1.6;s.tilt=0.081*h*side;s.look=h*side
        case .tailTap:
            let h=pulse(0,0.155,0.19,0.83)
            s.touch.z=h;s.look = -pulse(0.08,0.16,0.57,0.48)
            s.tilt = -0.144*h;s.pitch=0.65*h;s.features.w=0.47*h;s.wings = -0.58*h
        case .nuzzle:
            let h=pulse(0,0.30,1.0,0.56)
            s.look=h*limit(cursor*1.6+0.39*sin(t*6),-1,1)
            s.tilt=h*(0.069*side+0.085*sin(t*5.6));s.lift=h*(2.67+1.9*sin(t*6.6))
            s.happyEyes=1;s.blink=pulse(0.08,0.32,0.89,0.29);s.smile=h;s.features.y=h
            s.tail=1.42*h*sin(5*t)
        case .bedtime:
            let rub=pulse(0,0.76,0.57,0.76)
            let yawn=pulse(1.26,0.57,0.37,0.50)
            let sag=smooth((t-2.12)/0.95)
            s.reachTo(rub,wrist:.init(72+1.2*sin(13*t),99.3+0.87*cos(12*t)),bend:.init(64,113),angle:0.85)
            s.pitch=0.48*rub-0.74*yawn+0.66*sag;s.lift=1.89*yawn-2.4*sag
            s.blink=pulse(0.26,0.23,0.99,0.39)*0.94+smooth((t-1.85)/0.82)
            s.tilt = -0.08*rub;s.features.w=yawn;s.wings = -0.69*sag
        case .waking:
            let stretch=pulse(0.49,0.52,0.37,0.74)
            s.blink=1-smooth((t-0.14)/0.30)+pulse(0.56,0.14,0.54,0.31)
            s.lift=3.38*stretch;s.arms=stretch;s.wings = -1.64*stretch
            s.tilt=0.083*stretch;s.happyEyes=smooth((t-0.32)/0.25);s.smile=0.69*stretch
        default:break
        }
        return s
    }
}
