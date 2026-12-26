import MetalKit
import AppKit
let root=Bundle.main.bundleURL.pathExtension=="app" ? Bundle.main.resourceURL! : URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("Resources")
struct Fault:Error, CustomStringConvertible {
    let description:String
    init(_ description:String){self.description=description}
}
final class Renderer {
    let gpu:MTLDevice
    let queue:MTLCommandQueue
    let pipeline:MTLRenderPipelineState, fx:MTLRenderPipelineState
    let art:MTLTexture, triangles:MTLBuffer
    let costume:Costume
    // Each in-flight command owns its painted cuffs and props until the GPU
    // has finished reading them. The idle loop doesn't rasterize anything.
    private var layers=[(MTLTexture,MTLCommandBuffer?)]()
    private var layerIndex=0
    private lazy var paintContext=CGContext(data:nil,width:432,height:372,bitsPerComponent:8,bytesPerRow:432*4,
        space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    private var visibleHabit=V.zero,visibleProp=V.zero
    private var seated=false
    private(set) var edgeShift:Float=0
    private var edgeAngle:Float=0
    // Undo the exact root transform used for the peek before hit testing.
    func spritePoint(_ p:CGPoint)->CGPoint {
        guard abs(edgeShift)>0.001 else {return p}
        let dx=Float(p.x)-96-edgeShift,dy=Float(p.y)-87
        let c=cos(edgeAngle),s=sin(edgeAngle)
        let x:Float=96+dx*c+dy*s, y:Float=87-dx*s+dy*c
        return CGPoint(x:CGFloat(x),y:CGFloat(y))
    }
    var masks=[[UInt8]]()
    init() throws {
        guard let device=MTLCreateSystemDefaultDevice(),let q=device.makeCommandQueue() else { throw Fault("无法启动 Metal") }
        gpu=device;queue=q
        costume=try Costume()
        let library=try device.makeLibrary(source:String(contentsOf:root.appendingPathComponent("Rig.metal"),encoding:.utf8),options:nil)
        func pipelineFor(_ vertex:String,_ fragment:String) throws -> MTLRenderPipelineState {
            let d=MTLRenderPipelineDescriptor()
            d.vertexFunction=library.makeFunction(name:vertex); d.fragmentFunction=library.makeFunction(name:fragment)
            let ca=d.colorAttachments[0]!
            ca.pixelFormat = .bgra8Unorm;ca.isBlendingEnabled=true
            ca.sourceRGBBlendFactor = .one;ca.destinationRGBBlendFactor = .oneMinusSourceAlpha
            ca.sourceAlphaBlendFactor = .one;ca.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try device.makeRenderPipelineState(descriptor:d)
        }
        pipeline=try pipelineFor("rig","drawPet");fx=try pipelineFor("plane","extras")
        var indices=[UInt16]()
        for y in 0..<104 { for x in 0..<96 {
            let i=UInt16(y*97+x)
            indices.append(contentsOf:[i,i+1,i+97,i+1,i+98,i+97])
        }}
        triangles=device.makeBuffer(bytes:indices,length:indices.count*2,options:.storageModeShared)!
        let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:192,height:208,mipmapped:false)
        desc.textureType = .type2DArray;desc.arrayLength=Pose.allCases.count+8;desc.storageMode = .shared
        art=device.makeTexture(descriptor:desc)!
        let overlayDesc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:432,height:372,mipmapped:false)
        overlayDesc.storageMode = .shared;overlayDesc.usage = .shaderRead
        for _ in 0..<3 { layers.append((device.makeTexture(descriptor:overlayDesc)!,nil)) }
        // Isolate the raised hand from the original happy greeting. Both greetings
        // use this exact silhouette, including the gaps between the fingers.
        let hand = CGMutablePath()
        let outline:[CGPoint] = [
            .init(x:68.3,y:124.8), .init(x:69.3,y:117.3), .init(x:70.6,y:109.6),
            .init(x:67.6,y:106.7), .init(x:63.6,y:104.2), .init(x:63.2,y:103.1),
            .init(x:64.2,y:102.1), .init(x:67.1,y:102.6), .init(x:64.0,y:99.1),
            .init(x:64.3,y:97.4), .init(x:65.4,y:97.1), .init(x:68.5,y:99.4),
            .init(x:66.0,y:95.7), .init(x:66.5,y:94.4), .init(x:68.1,y:94.2),
            .init(x:70.4,y:97.7), .init(x:70.1,y:95.1), .init(x:71.1,y:94.0),
            .init(x:72.8,y:94.3), .init(x:75.9,y:100.1), .init(x:77.5,y:98.0),
            .init(x:79.3,y:98.3), .init(x:79.4,y:100.0), .init(x:77.8,y:107.6),
            .init(x:76.8,y:116.7), .init(x:71.3,y:121.5), .init(x:70.1,y:124.8)
        ]
        hand.addLines(between:outline); hand.closeSubpath()
        // Overlay order matches the relative slice indices in Rig.metal.
        @discardableResult func upload(_ slice:Int, _ paint:(CGContext)->Void) -> [UInt8] {
            var pixels=[UInt8](repeating:0,count:192*208*4)
            pixels.withUnsafeMutableBytes { bytes in
                let ctx=CGContext(data:bytes.baseAddress,width:192,height:208,bitsPerComponent:8,bytesPerRow:192*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
                paint(ctx)
                art.replace(region:MTLRegionMake2D(0,0,192,208),mipmapLevel:0,slice:slice,withBytes:bytes.baseAddress!,bytesPerRow:192*4,bytesPerImage:192*208*4)
            }
            return pixels
        }
        let overlay=Pose.allCases.count+5
        upload(12){ $0.draw(costume.folded,in:CGRect(x:0,y:0,width:192,height:208)) }
        upload(Pose.allCases.count+2){LayerArt($0,scale:4).sleeve(costume.rest)}
        upload(overlay,TypingArt.hands)
        upload(overlay+1,ClapArt.palm)
        var resting:CGImage?
        for state in Pose.allCases {
            let file=root.appendingPathComponent("frames/"+state.file+".png")
            guard let src=CGImageSourceCreateWithURL(file as CFURL,nil),let image=CGImageSourceCreateImageAtIndex(src,0,nil), image.width==192,image.height==208 else{throw Fault("缺少原画 "+file.path)}
            let pixels=upload(state.rawValue) { ctx in
                ctx.draw(image,in:CGRect(x:0,y:0,width:192,height:208))
                if state == .clap { ClapArt.collar(ctx) }
                if state == .work { TypingArt.keyboard(ctx) }
            }
            if state == .idle {
                resting=image
                upload(Pose.allCases.count) {ctx in
                    ctx.draw(image,in:CGRect(x:0,y:0,width:192,height:208))
                    LayerArt(ctx).behindSleeve()
                }
                upload(Pose.allCases.count+3) {ctx in
                    ctx.draw(image,in:CGRect(x:0,y:0,width:192,height:208))
                    for mirror in [false,true] {
                        ctx.saveGState()
                        if mirror {ctx.translateBy(x:192,y:0);ctx.scaleBy(x:-1,y:1)}
                        LayerArt(ctx).behindSleeve()
                        ctx.restoreGState()
                    }
                }
            }
            if state == .work,let resting {
                upload(Pose.allCases.count+1) {ctx in
                    ctx.draw(image,in:CGRect(x:0,y:0,width:192,height:208))
                    TypingArt.keyboard(ctx)
                    ctx.translateBy(x:0,y:208);ctx.scaleBy(x:1,y:-1)
                    LayerArt(ctx).behindLaptop(resting)
                }
            }
            if state == .wink {
                upload(overlay+2) { ctx in
                    ctx.translateBy(x:0,y:208);ctx.scaleBy(x:1,y:-1)
                    ctx.addPath(hand);ctx.clip()
                    ctx.translateBy(x:0,y:208);ctx.scaleBy(x:1,y:-1)
                    ctx.draw(image,in:CGRect(x:0,y:0,width:192,height:208))
                }
            }
            masks.append(stride(from:3,to:pixels.count,by:4).map{pixels[$0]})
        }
    }
    func hit(_ pos:CGPoint, _ pose:Pose)->Bool {
        let x=Int(pos.x),y=Int(pos.y)
        guard x>=5,y>=5,x<187,y<203 else {return false}
        // The sleeves and swinging shoes sometimes extend past the idle
        // silhouette. Read the CPU overlay, never a GPU framebuffer.
        if pose == .idle && visibleHabit.y>=0.5 && (25..<167).contains(x) && y>84 {
            let alpha=paintContext.data!.assumingMemoryBound(to:UInt8.self)
            if alpha[3*(y-84)*paintContext.bytesPerRow+(x-24)*12+3]>65 {return true}
            if seated && y>154 {return false}
        }
        let m=masks[pose.rawValue]
        for dy in [-4,0,4] {for dx in [-4,0,4] { if m[(y+dy)*192+x+dx]>70 {return true} }}
        return false
    }
    private func accessories(_ u:Params,_ buf:MTLCommandBuffer)->MTLTexture {
        // During a long nap the page and wrists stay exactly still.
        // Reuse their texture while the Metal rig continues breathing.
        let reuse=u.habit.x==2 && u.habit==visibleHabit && u.prop==visibleProp
        visibleHabit=u.habit;visibleProp=u.prop
        edgeShift=u.natural.x;edgeAngle=u.physics.w
        seated=u.habit.x==4 && u.prop.w>=0.5
        guard u.habit.y>=0.5 else {return layers[0].0}
        if reuse {
            layers[layerIndex].1=buf
            return layers[layerIndex].0
        }
        layerIndex=(layerIndex+1)%layers.count
        let (texture,previous)=layers[layerIndex]
        previous?.waitUntilCompleted()
        let ctx=paintContext
        ctx.clear(CGRect(x:0,y:0,width:432,height:372))
        ctx.saveGState()
        LeisureArt(c:ctx,u:u,costume:costume).render()
        ctx.restoreGState()
        texture.replace(region:MTLRegionMake2D(0,0,432,372),mipmapLevel:0,withBytes:ctx.data!,bytesPerRow:ctx.bytesPerRow)
        layers[layerIndex].1=buf
        return texture
    }
    @discardableResult func draw(_ params:Params,_ target:MTLTexture,_ drawable:CAMetalDrawable?=nil)->MTLCommandBuffer {
        var u=params
        let buf=queue.makeCommandBuffer()!
        let pass=MTLRenderPassDescriptor()
        let a=pass.colorAttachments[0]!
        a.texture=target; a.loadAction = .clear; a.storeAction = .store
        a.clearColor=MTLClearColorMake(0,0,0,0)
        let e=buf.makeRenderCommandEncoder(descriptor:pass)!
        e.setRenderPipelineState(pipeline)
        e.setVertexBytes(&u,length:MemoryLayout<Params>.stride,index:0)
        e.setFragmentBytes(&u,length:MemoryLayout<Params>.stride,index:0)
        e.setFragmentTexture(art,index:0)
        e.setFragmentTexture(accessories(params,buf),index:1)
        e.drawIndexedPrimitives(type:.triangle,indexCount:96*104*6,indexType:.uint16,indexBuffer:triangles,indexBufferOffset:0)
        if u.mixin.x>1.5 || u.effects != .zero || u.touch.x != 0 {
            e.setRenderPipelineState(fx);e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        }
        e.endEncoding()
        if let drawable=drawable{buf.present(drawable)}
        buf.commit()
        return buf
    }
    func bitmap(_ params:Params, width:Int=384,background:Bool=true)->NSBitmapImageRep {
        let h=width*208/192
        let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:width,height:h,mipmapped:false)
        desc.usage=[.renderTarget,.shaderRead];desc.storageMode = .shared
        let texture=gpu.makeTexture(descriptor:desc)!
        let b=draw(params,texture);b.waitUntilCompleted()
        precondition(b.status == .completed,"render failed")
        var pixels=[UInt8](repeating:0,count:width*h*4)
        texture.getBytes(&pixels,bytesPerRow:width*4,from:MTLRegionMake2D(0,0,width,h),mipmapLevel:0)
        let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:width,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:width*4,bitsPerPixel:32)!
        let out=rep.bitmapData!
        for i in stride(from:0,to:pixels.count,by:4) {
            let a = background ? (255-Int(pixels[i+3])) : 0
            out[i]=UInt8(clamping:Int(pixels[i+2])+a*246/255)
            out[i+1]=UInt8(clamping:Int(pixels[i+1])+a*243/255)
            out[i+2]=UInt8(clamping:Int(pixels[i])+a*253/255)
            out[i+3]=background ? 255 : pixels[i+3]
        }
        return rep
    }
}
