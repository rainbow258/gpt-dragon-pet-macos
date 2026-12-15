import CoreGraphics

// The source has the fingertips painted into the chin. Reconstruct the short
// occluded edge and the collar once, so the two hands can move independently.
enum ClapArt {
    private static func ink(_ rgb:Int)->CGColor {
        CGColor(srgbRed:CGFloat(rgb>>16)/255, green:CGFloat((rgb>>8)&255)/255,
                blue:CGFloat(rgb&255)/255,alpha:1)
    }
    private static func path(_ ctx:CGContext, _ fill:Int?, _ line:Int?, _ width:CGFloat,
                             _ points:[CGFloat]) {
        ctx.beginPath()
        ctx.move(to:CGPoint(x:points[0],y:points[1]))
        for i in stride(from:2,to:points.count,by:4) {
            ctx.addQuadCurve(to:CGPoint(x:points[i+2],y:points[i+3]),
                             control:CGPoint(x:points[i],y:points[i+1]))
        }
        if let fill {ctx.setFillColor(ink(fill))}
        if let line {ctx.setStrokeColor(ink(line)); ctx.setLineWidth(width)}
        ctx.drawPath(using:fill == nil ? .stroke : (line == nil ? .fill : .fillStroke))
    }
    static func collar(_ ctx:CGContext) {
        ctx.saveGState()
        defer {ctx.restoreGState()}
        ctx.translateBy(x:0,y:208);ctx.scaleBy(x:1,y:-1)
        ctx.setLineCap(.round);ctx.setLineJoin(.round)
        path(ctx,0xbcb3da,nil,0,[90,103, 96,100,101,100, 104,104,104,109,
            108,113,105,119, 99,121,91,119, 89,115,90,111, 92,106,90,103])
        // Skin below the jaw and the two overlapping lapels.
        path(ctx,0xffdece,0x816f84,0.86,[93,101, 94,106,92,107,
            95,111,98,113, 100,110,102.7,106, 101,104,101,100])
        path(ctx,0xf5f2fb,0x786e93,0.85,[90,111, 90.2,106,92.5,105,
            95,109,101,113, 100,116,98,118, 94,116,90,111])
        path(ctx,0xfaf7ff,0x796f94,0.95,[93,115, 99,111,103,105,
            105,108,105,112, 101,118,98,119, 95,118,93,115])
        path(ctx,nil,0xb2aaca,0.8,[94,116, 100,112,103.5,107])
        // Extend the existing jaw line across the missing twelve pixels.
        path(ctx,0xfff8f3,nil,0,[92,99.6, 97,99,102.6,99.3,
            102,100,101,101, 97,103.5,90,103.4, 92,101,92,99.6])
        path(ctx,nil,0x534c60,1.32,[89.5,103.5, 97,103.7,102.8,100.45])
    }

    // One hand in profile at 8x, mirrored at runtime. Origin is the inside
    // edge of the joined palms. All fingers travel with the same wrist.
    static func palm(_ ctx:CGContext) {
        ctx.translateBy(x:0,y:208);ctx.scaleBy(x:8,y:-8)
        ctx.translateBy(x:4,y:3)
        ctx.setLineCap(.round);ctx.setLineJoin(.round)
        path(ctx,0xfff3eb,0x795d68,0.87,[
            4.6,13.4, 4.2,12.3,2.4,11.2, 0.5,10.1,0.42,8.1,
            0.25,6.1,0.44,2.1, 0.44,0.05,1.63,0.28,
            2.4,0.32,2.55,1.5, 3.58,0.95,4.0,2.6,
            4.95,2.58,5.26,4.4, 6.22,4.5,6.47,6.7,
            6.9,9.0,8.26,10.35, 6.92,12.5,4.6,13.4])
        path(ctx,0xffdbcd,nil,0,[0.95,7.6, 1.62,10.4,4.55,11.2,
            6.4,11,7.22,9.74, 7.42,10.05,7.73,10.4,
            6.4,12.2,4.75,12.86, 4.52,12,2.65,10.85,
            0.86,9.8,0.95,7.6])
        path(ctx,nil,0xe3ab9b,0.46,[2.58,1.44, 2.6,2.6,2.88,3.8])
        path(ctx,nil,0xe3ab9b,0.44,[4.0,2.6, 4.05,3.7,4.4,4.75])
        path(ctx,nil,0xe3ab9b,0.44,[5.26,4.4, 5.3,5.05,5.6,5.94])
        path(ctx,0xffede4,0xd09485,0.57,[1.08,8.9, 0.1,4.4,1.51,4.66,
            2.33,4.76,2.59,6.38, 3.82,7.16,4.05,8.14])
        // The lower edge blends into the original white bell sleeve.
        path(ctx,0xfbfaff,nil,0,[3.4,13, 6.76,11.84,8.14,9.5,
            9.9,9.75,11,13.8, 9,16,5.2,16.6, 3.6,15,3.4,13])
        path(ctx,0xded9f4,0x84789e,0.74,[4.34,15.26, 2.15,14.56,3.43,12.79,
            6.64,11.36,8.08,9.36, 10.26,9.05,9.81,11.3])
        path(ctx,nil,0xafa4cf,0.67,[4.34,15.26, 5.32,15.28,5.59,14.12,
            7.13,14.33,7.27,12.87, 8.86,13.16,8.93,11.63, 9.52,11.77,9.81,11.3])
    }
}
