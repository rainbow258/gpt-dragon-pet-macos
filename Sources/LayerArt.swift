import CoreGraphics

// Occluded details and a small, articulated sleeve. Draw once, in the
// palette and coordinates of the 192 x 208 source. Do not alter the PNGs.
struct LayerArt {
    let ctx:CGContext
    init(_ c:CGContext,scale:CGFloat=1) {
        ctx=c
        c.translateBy(x:0,y:208);c.scaleBy(x:scale,y:-scale)
        c.setLineCap(.round);c.setLineJoin(.round)
    }
    private func color(_ n:Int)->CGColor {
        CGColor(srgbRed:CGFloat(n>>16)/255,green:CGFloat((n>>8)&255)/255,blue:CGFloat(n&255)/255,alpha:1)
    }
    private func path(_ p:[CGFloat]) {
        ctx.beginPath();ctx.move(to:CGPoint(x:p[0],y:p[1]))
        for i in stride(from:2,to:p.count,by:4) {
            ctx.addQuadCurve(to:CGPoint(x:p[i+2],y:p[i+3]),control:CGPoint(x:p[i],y:p[i+1]))
        }
    }
    private func paint(_ fill:Int?,_ stroke:Int?,_ width:CGFloat,_ p:[CGFloat]) {
        path(p)
        if let fill {ctx.setFillColor(color(fill))}
        if let stroke {ctx.setStrokeColor(color(stroke));ctx.setLineWidth(width)}
        ctx.drawPath(using:fill == nil ? .stroke:(stroke == nil ? .fill:.fillStroke))
    }
    func behindSleeve() {
        // Continue the lock and waistline revealed by lifting her arm.
        path([60,144, 61,137,66,131, 73,124,77,117, 83,117,85,124,
              80,131,78,137, 70,149,64,150, 60,147,60,144])
        ctx.clip()
        ctx.setFillColor(color(0xb8b1d6));ctx.fill(CGRect(x:58,y:115,width:30,height:38))
        paint(0xc7c0e0,0x756a8b,0.9,[59,121,72,121,82,116,82,128,74,134,68,129,62,134,57,132,59,121])
        paint(0xc6bde1,nil,0,[62,136,65,139,66,147,70,145,73,132])
        paint(nil,0x998cb2,0.8,[61,147,66,150,68,144,69,142,70,138])
        paint(0xf6f2fe,0x756a91,1.12,[61,154,75,141,81,119,85,119,88,122,86,145,69,154])
        paint(0xded8f3,0xb3aacc,0.81,[68,151,79,136,80,131,81,139,72,151])
        paint(0x928ba5,0x6c637e,0.94,[76,136,80,129,81,125,85,126,85,137,80,143,76,136])
        paint(nil,0xe0daf1,0.65,[77,135,81,131,83,130,79,135,82,137])
    }
    func behindLaptop(_ idle:CGImage) {
        path([42,109,58,110,74,113,79,126,84,139,66,138,51,135,46,123,42,109])
        ctx.clip()
        ctx.clear(CGRect(x:41,y:107,width:45,height:35))
        ctx.saveGState()
        ctx.translateBy(x:-2,y:209);ctx.scaleBy(x:1,y:-1)
        ctx.draw(idle,in:CGRect(x:0,y:0,width:192,height:208));ctx.restoreGState()
        paint(0xf7f4ff,0x8c819f,1.0,[68,132,71,126,76,119,82,116,85,126,88,131,85,137])
        paint(0xffebdf,0x926d69,0.82,[73,128,76,122,81,123,85,124,86,129,81,132,75,131])
        paint(0x716e7b,0x423e4d,1.08,[52,132,65,129,77,126,91,128,104,131,91,135,82,138,67,136,52,134])
        for j in 0..<3 {
            let y=127.7+CGFloat(j)*1.65
            paint(nil,0x443e53,0.9,[76-CGFloat(j)*5,y,84,y+1,94,y+3])
        }
    }
    // Three separate atlas regions, in 48 x 52 logical points.
    func sleeve(_ original:CGImage) {
        // Align the embroidered sleeve with the long axis of each bone.
        // Keep the palm rigid, overlapping the cuff by one source pixel.
        func piece(_ x:CGFloat,_ y:CGFloat,_ px:CGFloat,_ py:CGFloat,
                   _ angle:CGFloat,_ scale:CGFloat,_ outline:[CGFloat]) {
            ctx.saveGState()
            ctx.translateBy(x:x,y:y)
            ctx.scaleBy(x:y==35 ? 1.03:1.07,y:scale)
            ctx.rotate(by:angle)
            ctx.translateBy(x:-px,y:-py)
            path(outline);ctx.closePath();ctx.clip()
            if y==5 {ctx.setAlpha(0.6)}
            ctx.translateBy(x:0,y:208);ctx.scaleBy(x:1,y:-1)
            ctx.draw(original,in:CGRect(x:0,y:0,width:192,height:208))
            ctx.restoreGState()
        }
        // Rounded overlap hides the cut through the middle of the fabric
        // when the two painted fragments meet at an acute elbow angle.
        paint(0xebe6fa,0x867c97,0.94,[3,7,4,2,10,4,14,6,14,17,
             14,22,8,23,2,23,2,17,2,10,3,7])
        paint(0xf2edfc,0x827892,1,[20,8,20,2,27,2,34,2,34,9,
             35,16,34,20,28,24,20,20,19,14,20,8])
        piece(8,5,81,116.7,-0.43,1.17,
              [78,117,80,115,82,116,85,119,83,125,81,130,78,131,
               74,132,73,128,73,126,75,124,77,120,78,117])
        piece(27,22,70,137.5,-0.57,1.18,
              [74,125,78,123,81,126,83,130,80,134,78,137,74,140,
               70,139,67,137,66,135,62,134,64,130,69,128,72,126,74,125])
        piece(24,35,70,137.5,-0.72,1,
              [66,135,70,134,74,139,73,143,68,145,62,147,61,143,62,139,66,135])
    }
}
