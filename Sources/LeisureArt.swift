import CoreGraphics
import Foundation
import ImageIO

// Keep the original painter's outlines, lace and fabric shading on all
// the moving pieces. These originals are already in the app bundle.
struct Costume {
    let folded:CGImage, lap:CGImage, rest:CGImage
    init() throws {
        func load(_ name:String)throws->CGImage {
            let url=root.appendingPathComponent("frames/"+name+".png")
            guard let source=CGImageSourceCreateWithURL(url as CFURL,nil),
                  let image=CGImageSourceCreateImageAtIndex(source,0,nil),
                  image.width==192,image.height==208 else {throw Fault("缺少原画 "+name)}
            return image
        }
        folded=try load("waiting/00")
        lap=try load("running/00")
        rest=try load("idle/00")
    }
}

// Local coordinates in the unrotated chest frame. Hands are drawn in wrist
// space; only the two sleeve segments change length with foreshortening.
struct LeisureArt {
    let c:CGContext
    let u:Params
    let costume:Costume
    typealias F=CGFloat
    typealias P=CGPoint
    let ink=0x655b78
    var lift:F {F(u.habit.z)}
    var t:F {F(u.habit.w)}
    var control:F {F(u.prop.x)}
    var sway:F {F(u.prop.y)}
    func interp(_ a:F,_ b:F,_ v:F)->F {a+(b-a)*v}
    func color(_ n:Int)->CGColor {
        CGColor(srgbRed:F(n>>16)/255,green:F((n>>8)&255)/255,blue:F(n&255)/255,alpha:1)
    }
    func group(_ x:F,_ y:F,_ angle:F=0,_ flip:F=1,_ body:()->Void) {
        c.saveGState(); c.translateBy(x:x,y:y); c.rotate(by:angle); c.scaleBy(x:flip,y:1)
        body(); c.restoreGState()
    }
    func path(_ points:[F]) {
        precondition(points.count%4==2)
        c.beginPath();c.move(to:P(x:points[0],y:points[1]))
        for i in stride(from:2,to:points.count,by:4) {
            c.addQuadCurve(to:P(x:points[i+2],y:points[i+3]),control:P(x:points[i],y:points[i+1]))
        }
    }
    func finish(_ fill:Int?,_ stroke:Int?,_ w:F) {
        if let fill {c.setFillColor(color(fill))}
        if let stroke {c.setStrokeColor(color(stroke));c.setLineWidth(w)}
        c.drawPath(using:fill==nil ? .stroke : (stroke==nil ? .fill:.fillStroke))
    }
    func draw(_ fill:Int?,_ stroke:Int?,_ w:F,_ points:[F]) {
        path(points);finish(fill,stroke,w)
    }
    func curve(_ color:Int,_ w:F,_ points:[F]) {draw(nil,color,w,points)}
    func oval(_ x:F,_ y:F,_ rx:F,_ ry:F,_ fill:Int,_ stroke:Int?=nil,_ w:F=0.8) {
        c.beginPath()
        c.addEllipse(in:CGRect(x:x-rx,y:y-ry,width:rx*2,height:ry*2))
        finish(fill,stroke,w)
    }
    func star(_ x:F,_ y:F,_ r:F,_ fill:Int) {
        group(x,y) {
            c.scaleBy(x:r,y:r)
            draw(fill,nil,0,[0,-1, 0.15,-0.15,1,0, 0.15,0.15,0,1, -0.15,0.15,-1,0, -0.15,-0.15,0,-1])
        }
    }
    func render() {
        c.translateBy(x:0,y:372);c.scaleBy(x:3,y:-3);c.translateBy(x:-24,y:-84)
        c.setLineCap(.round);c.setLineJoin(.round)
        switch Int(u.habit.x) {
        case 1:tea()
        case 2:readBook()
        case 3:wish()
        case 4:seated()
        default:break
        }
    }
    // Align the two wrists to the prop. The back half of each sleeve is
    // behind the object. The hand and its embroidered edge stay together
    // in the foreground. Reuse the closed fingers from the waiting pose.
    func hold(_ left:P,_ right:P,_ turn:F=0,_ object:()->Void) {
        for side:F in [-1,1] {
            let wrist=side<0 ? left:right
            let shoulder=P(x:96+side*14.8,y:116.7)
            let dx=(wrist.x-shoulder.x)*side
            let dy=wrist.y-shoulder.y
            let a=atan2(max(5,dx+5),max(7,dy+3))
            group(shoulder.x,shoulder.y,side*(0.43-a),-side) {
                c.scaleBy(x:1,y:max(0.82,min(1.28,hypot(dx+5,dy+3)/17)))
                c.translateBy(x:-81,y:-116.5)
                stamp(costume.rest,[77,117,80,116,82,114.7,86,119,84,125,83,133,80,138,
                    74,135,70,131,67,130,69,128,74,123,77,117])
            }
            group(wrist.x,wrist.y,side*0.16,side) {
                c.scaleBy(x:0.74,y:0.93)
                c.translateBy(x:-106,y:-129.6)
                stamp(costume.folded,[105,126,108,120,113,118,116,124,122,129,
                    124,132,122,134,125,140,119,139,114,143,110,137,105,135,105,132,105,129,105,126])
                curve(0x857896,1.22,[113,118,116,124,122,129,124,132,122,134,
                    125,140,119,139,114,143,110,137,107,136,105,135])
                curve(0xada3c2,0.92,[113,118,109,121,109,124])
            }
        }
        c.saveGState();object();c.restoreGState()
        for side:F in [-1,1] {
            let wrist=side<0 ? left:right
            group(wrist.x,wrist.y,side*(0.12+(side>0 ? turn:0)),side) {
                c.translateBy(x:-106,y:-129.6)
                stamp(costume.folded,[96.8,129,96.8,124,103,124.7,105,122,108,123,
                    111,125,111,130,110,135,107,136,104,134,102,134.6,96,134,96.8,129])
            }
        }
    }
    func tea() {
        let x:F=96.1+0.46*sin(t*2.1)*lift
        let y=interp(137,130,lift)-7.4*control-0.57*sway
        let left=P(x:x-14.6,y:y+1),right=P(x:x+14.6,y:y+2.3)
        hold(left,right) {
            c.translateBy(x:x,y:y)
            let outline:[F]=[-11.2,-10,0,-8,11.2,-10,10.4,3,8.7,12,0,15,-8.7,12,-10.4,3,-11.2,-10]
            draw(0xfffbf4,ink,1.14,outline)
            c.saveGState();path(outline);c.clip()
            let level:F = -6.2+F(u.prop.z)*4.4
            draw(0xdeb594,nil,0,[-12,level,0,level+2,12,level,12,10,10,15,0,16,-10,15,-12,10,-12,level])
            draw(0xfad2a9,nil,0,[-10,level,0,level-2,10,level,1,level+3,-10,level])
            for (a,b) in [(-7,9),(-3,10),(1,9),(5,10),(7,7),(-5,6),(0,6)] {
                oval(F(a),F(b),1.63,1.55,0x76505a);oval(F(a)-0.46,F(b)-0.5,0.53,0.43,0xffdfc6)
            }
            curve(0xfff5dd,1.43,[-7,-8,-7,0,-6,4])
            c.restoreGState()
            oval(0,-10,12.1,3.0,0xd3bde9,ink,1.04)
            oval(0,-11.6,11.7,2.56,0xfff9fb,0x8f7eaa)
            // Move the straw end with the lower lip while drinking.
            let tipX=interp(2.6,95.65-x+2.8*F(u.face.x)+5.7*F(u.face.z),control)
            let tipY=interp(-21,99-y+1.9*F(u.face.y),control)
            curve(ink,2.55,[-2,-11.6,-1,-17,tipX,tipY])
            curve(0xdbbee9,1.32,[-2,-11.6,-1,-17,tipX,tipY])
            oval(0,1.2,4.1,4.0,0xfff5ec,0xca907d,0.6)
            star(0,1.2,3.3,0xc18774)
        }
    }
    func readBook() {
        let y=interp(135,126,lift)+0.47*sin(t*1.9)
        let span:F=0.72+0.20*lift
        let left=P(x:92-25*span,y:y+4)
        let right=P(x:100+25*span-0.72*sway,y:y+4-4.6*sway)
        hold(left,right,0.18*sway) {
            c.translateBy(x:96,y:y)
            c.scaleBy(x:span,y:1)
            // Two page blocks, a curved spine and gold corners.
            for side:F in [-1,1] {
                group(0,0,0,side) {
                    draw(0x9687bd,0x574b72,1.12,[0,-6,10,-12,25,-12,26,-1,25,11,9,12,0,16,0,5,0,-6])
                    draw(0xffecd3,0x8b7895,0.79,[0,-6,10,-16,23.8,-15,24,1,23.6,9,8,10,0,14,0,4,0,-6])
                    draw(0xfff9ef,0xab92a3,0.76,[0,-6,9,-19,22.1,-17,23,-4,22,9,6,10,0,14,0,3,0,-6])
                    for row in 0..<3 {
                        let h=F(row)*1.77
                        curve(0xd2bcb4,0.55,[6,-10+h,12,-14+h,19,-14+h])
                    }
                }
            }
            // A sheet revolves around the spine. Its outer corner leads
            // the middle of the page, then settles behind the front cover.
            if control>0 && control<1 {
                let turn=control*F.pi
                let a=22*cos(turn),b=19*cos(turn*0.92)
                let h=sin(turn)
                draw(0xfffcf2,0xb8a5b5,0.84,[0,-6,a*0.4+9*h,-17-6*h,a,-17-4*h,
                    b,0,b,6,5,6,0,11,0,0,0,-6])
                curve(0xe8d2be,0.8,[0,-6,a*0.55+4*h,-15-8*h,a,-15-5*h])
            }
            for side:F in [-1,1] {
                group(0,0,0,side) {
                    draw(0x8478a4,0x524663,1.08,[0,-5,8,-10,25,-10,25,0,24.5,11,8,12,0,16,0,8,0,-5])
                    draw(0xaca1c8,nil,0,[2,-4,13,-9,24,-9,22,0,19,8,6,10,2,14,2,4,2,-4])
                    curve(0xffefcf,0.77,[3.5,12.5,9,10,22.5,9,23,0,23,-8,11,-7,3.5,-3])
                    star(13,1.2,4.4,0xffefb8)
                    oval(8.7,-2.5,0.92,0.92,0xffefd0)
                    star(17,4.3,1.6,0xfff0bd)
                }
            }
            curve(0x675585,3.4,[0,-5,0,4,0,15])
            curve(0xffe4ac,0.94,[-1,12,0,13,1,12])
            draw(0xd58499,0x855c78,0.63,[5,13,5,16,5,19,6,18,7,17,8,18,9,18.6,9,16,8,12])
        }
    }
    // All masks below are measured on the original 192 by 208 frames.
    func stamp(_ art:CGImage,_ mask:[F]) {
        c.saveGState()
        path(mask);c.closePath();c.clip()
        c.interpolationQuality = .medium
        c.translateBy(x:0,y:208);c.scaleBy(x:1,y:-1)
        c.draw(art,in:CGRect(x:0,y:0,width:192,height:208))
        c.restoreGState()
    }
    func wish() {
        // Sparks fan out beside the sleeves, clear of the hands and eyes.
        for i in 0..<7 {
            let side:F=i%2==0 ? 1:-1
            let progress=(t-0.82-F(i)*0.35)/2.03
            guard progress>0 && progress<1 else {continue}
            let light=sin(progress*F.pi)
            let x=96+side*(13+43*progress+5*sin(progress*6+F(i)))
            let y=129-39*progress+3*sin(progress*4+F(i))
            let r=(i%3==0 ? 5.6:3.6)*light
            group(x,y,0.2*cos(t*3+F(i))) {
                c.setAlpha(light*0.16)
                oval(0,0,1.28*r,1.28*r,0xffdfab)
                c.setAlpha(light)
                star(0,0,1.18*r,0xfffdf0)
                star(0,0,0.9*r,0xf2b563)
                star(0,0,0.49*r,0xffedba)
            }
        }
    }
    func seated() {
        let settle=F(u.prop.w)
        guard settle>0 else{return}
        c.saveGState()
        c.setAlpha(settle);c.beginTransparencyLayer(auxiliaryInfo:nil)
        c.translateBy(x:4,y:-1+3*(1-lift))
        // Use the complete seated skirt and tail below the hinge line.
        stamp(costume.lap,[32,149,59,145,82,140,96,137,108,139,132,146,155,149,
              167,185,151,202,90,204,29,201,29,160,32,149])
        // Reconstruct the narrow shadow inside the skirt behind the shoes.
        draw(0xa59dbd,nil,0,[70,155,79,150,88,156,96,173,95,188,
             79,192,66,189,68,169,70,155])
        draw(0xc1b9d7,nil,0,[68,177,74,152,84,155,75,167,71,184])
        c.clear(CGRect(x:67,y:189,width:26,height:13))
        curve(0x635b73,1.25,[67,188.5,80,189.6,94,188.5])
        // Both pivots stay at the knees. Ease each toe forwards in turn.
        let drift=F(u.prop.z)
        func leg(_ x:F,_ y:F,_ angle:F,_ shortening:F,_ mask:[F]) {
            group(x,y,angle) {
                c.scaleBy(x:1,y:1-shortening)
                c.translateBy(x:-x,y:-y)
                stamp(costume.lap,mask)
            }
        }
        leg(75,156,0.116*drift+0.052*control,0.127*max(0,control),
            [73,152,77,151,81,162,81,173,83,178,84,186,83,193,77,198,72,194,
             70,191,71,185,73,179,71,175,68,166,70,159,71,154,73,152])
        leg(80,147,0.123*drift+0.059*sway,0.129*max(0,sway),
            [74,145,79,137,86,143,92,150,91,171,93,181,93,189,92,198,83,196,
             78,195,80,184,81,179,79,172,75,161,73,155,72,147,74,145])
        c.endTransparencyLayer();c.restoreGState()
    }
}
