import CoreGraphics

// Sprite-space hand and key geometry for the seated pose. The two cutouts
// share a 4x atlas, drawn once at launch. Coordinates increase downwards.
enum TypingArt {
    private static func color(_ hex:Int)->CGColor {
        CGColor(srgbRed:CGFloat(hex>>16)/255,green:CGFloat((hex>>8)&255)/255,
                blue:CGFloat(hex&255)/255,alpha:1)
    }
    private static func shape(_ c:CGContext,_ fill:Int?,_ stroke:Int?,_ width:CGFloat,
                              _ p:[CGFloat]) {
        c.beginPath()
        c.move(to:CGPoint(x:p[0],y:p[1]))
        for i in stride(from:2,to:p.count,by:4) {
            c.addQuadCurve(to:CGPoint(x:p[i+2],y:p[i+3]),control:CGPoint(x:p[i],y:p[i+1]))
        }
        if let fill { c.setFillColor(color(fill)) }
        if let stroke { c.setStrokeColor(color(stroke)); c.setLineWidth(width) }
        c.drawPath(using:fill == nil ? .stroke : (stroke == nil ? .fill : .fillStroke))
    }
    static func keyboard(_ c:CGContext) {
        c.translateBy(x:0,y:208); c.scaleBy(x:1,y:-1)
        c.setLineJoin(.round); c.setLineCap(.round)
        // Complete the dress, cuff and laptop under the painted hands.
        shape(c,0xe2daf3,nil,0,[76,123, 81,120,87,123, 89,126,94,123.5,
            98,125,104,124, 108,126,109,133, 93,134,79,131, 78,127,76,123])
        shape(c,0xf8f5fc,0xa096ba,0.9,[76.5,123.6, 79,120.7,84,122,
            86,124,86,128, 82,128,78,127])
        shape(c,0xfaf7ff,0xb6abcc,0.8,[108.5,124, 105,124,101.5,127,
            101,131,106,133.5, 110,134,112.5,132])
        shape(c,0xefe9fa,nil,0,[86,123, 90,126,97,123.6, 99,124,102,125,
            100,128,97,130, 91,128,87,128])
        shape(c,0x484350,0x39303f,1.1,[78.5,126, 89,126.6,104,131,
            93,133.5,81.6,135, 80,131,78.5,126])
        for row in 0..<3 {
            for col in 0..<8 {
                let x=79.4+CGFloat(col)*2.86+CGFloat(row)*0.8
                let y=127.1+CGFloat(col)*0.41+CGFloat(row)*1.94
                if x<80.5 { continue }
                if y>134-(x-82)*0.145 {continue}
                shape(c,0x9691a1,nil,0,[x,y, x+1,y+0.13,x+2.18,y+0.3,
                      x+2.34,y+0.83,x+2.55,y+1.42, x+1.3,y+1.24,x+0.42,y+1.10])
            }
        }
        shape(c,nil,0x4e4856,1.12,[75.9,121.5, 79.4,129.2,82.4,137.1])
    }
    static func hands(_ c:CGContext) {
        c.translateBy(x:0,y:208);c.scaleBy(x:4,y:-4)
        c.translateBy(x:-68,y:-112)
        c.setLineJoin(.round);c.setLineCap(.round)
        // Far fingers curl over the back row, behind the laptop lid.
        shape(c,0xfff2e8,0x795856,0.87,[75.1,124.8, 78.6,121,83.8,122.9,
            85.6,123.4,87.8,125.6, 88.6,127.4,87.3,127.55,
            86.9,127.4,85.8,126.35, 86,128.3,86.3,129.35,
            86.5,131.55,84.5,130.38, 83.8,129.3,83,127.25,
            83.4,128.4,83.96,129.55, 84,131.06,82.6,130.3,
            81.5,129.75,80.65,127.68, 80.4,129.45,79.15,128.3,
            76.8,126.4,75.1,124.8])
        shape(c,0xf5cbbd,nil,0,[77,125.7, 80,123,84,123.55,
            82,122.45,79,122.95, 78,123.1,77,125.7])
        shape(c,nil,0xd39d91,0.52,[85.9,126.7,85.6,125.65,84.85,125])
        shape(c,nil,0xd39d91,0.54,[83,127.25,82.7,126.5,82.2,125.9])
        // Near wrist, palm and individual fingertip silhouettes.
        c.translateBy(x:0,y:24)
        shape(c,0xfff2eb,0x765655,0.96,[109.8,127.2,106.6,126.2,102.2,125.95,
            99.2,124.9,95.4,124.94, 91.45,125.2,88.7,129.92,
            87.8,131.74,89.65,131.52, 90.5,131.47,92.5,129.35,
            90.1,132,91.62,132.48, 92.7,133.0,94.15,131.6,
            95.3,130.48,96.85,129.65, 93.0,132.57,94.55,133.16,
            95.68,133.94,97.56,132.56, 99.34,131.45,101.23,131.89,
            105.2,131.3,109.6,133.2, 111.0,130.45,109.8,127.2])
        shape(c,0xf8cfc3,nil,0,[98.4,131.5,101.8,129.1,108.85,130.55,
            109.1,131.5,109.2,132.44,104,130.65,101.73,131.35,
            99,131.07,98.4,131.5])
        shape(c,nil,0xd29988,0.64,[92,129.85,93.65,128,95.56,127.28])
        shape(c,nil,0xd29988,0.6,[96.3,129.97,97.57,128.97,99.62,128.68])
        shape(c,nil,0xfffdf9,1.36,[94.2,126.5,97.4,125.4,101.82,127.04])
        shape(c,0xf9f6ff,0xa297be,1.0,[111.05,124.75,107.75,124.18,104.45,125.6,
            106.6,127.1,106.2,129.93, 107.7,130.4,108.37,133.92,
            110.9,134.5,113.3,133.8])
        shape(c,0xece5fa,nil,0,[106.4,126.2,108.1,126.8,108.25,129.45,
            110.6,130.96,110.6,133.86,109.68,133.92,108.9,133.45,
            108.55,130.36,106.68,129.62,107.3,127.36,106.4,126.2])
    }
}
