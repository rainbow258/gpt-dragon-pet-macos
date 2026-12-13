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
    var masks=[[UInt8]]()
    init() throws {
        guard let device=MTLCreateSystemDefaultDevice(),let q=device.makeCommandQueue() else { throw Fault("无法启动 Metal") }
        gpu=device;queue=q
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
        desc.textureType = .type2DArray;desc.arrayLength=Pose.allCases.count;desc.storageMode = .shared
        art=device.makeTexture(descriptor:desc)!
        for state in Pose.allCases {
            let file=root.appendingPathComponent("frames/"+state.file+".png")
            guard let src=CGImageSourceCreateWithURL(file as CFURL,nil),let image=CGImageSourceCreateImageAtIndex(src,0,nil), image.width==192,image.height==208 else{throw Fault("缺少原画 "+file.path)}
            var pixels=[UInt8](repeating:0,count:192*208*4)
            pixels.withUnsafeMutableBytes { bytes in
                let ctx=CGContext(data:bytes.baseAddress,width:192,height:208,bitsPerComponent:8,bytesPerRow:192*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
                ctx.draw(image,in:CGRect(x:0,y:0,width:192,height:208))
                art.replace(region:MTLRegionMake2D(0,0,192,208),mipmapLevel:0,slice:state.rawValue,withBytes:bytes.baseAddress!,bytesPerRow:192*4,bytesPerImage:192*208*4)
            }
            masks.append(stride(from:3,to:pixels.count,by:4).map{pixels[$0]})
        }
    }
    func hit(_ pos:CGPoint, _ pose:Pose)->Bool {
        let x=Int(pos.x),y=Int(pos.y)
        guard x>=5,y>=5,x<187,y<203 else {return false}
        let m=masks[pose.rawValue]
        for dy in [-4,0,4] {for dx in [-4,0,4] { if m[(y+dy)*192+x+dx]>70 {return true} }}
        return false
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
        e.drawIndexedPrimitives(type:.triangle,indexCount:96*104*6,indexType:.uint16,indexBuffer:triangles,indexBufferOffset:0)
        if u.mixin.x>1.5 {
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
