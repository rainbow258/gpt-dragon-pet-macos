import AppKit
import MetalKit
import QuartzCore

final class CompanionPanel:NSPanel {
    override var canBecomeKey:Bool {false}
    override var canBecomeMain:Bool {false}
}
final class PetSurface:MTKView {
    weak var owner: Companion?
    private var start=CGPoint.zero, origin=CGPoint.zero
    private var moved=false, downAt:TimeInterval=0
    private var speedX:CGFloat=0
    private var petting=false
    func updatePress(_ now:TimeInterval) {
        guard let owner,pressed,!moved,!petting,now-downAt>0.53 else {return}
        let p=owner.local(NSEvent.mouseLocation)
        if PetTarget.at(p,seated:owner.motion.pose == .work) == .head {
            petting=true;owner.motion.play(.nuzzle,side:p.x<96 ? -1:1)
        }
    }
    var pressed=false
    override var isOpaque:Bool {false}
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
    override func mouseDown(with event:NSEvent){
        guard let owner=owner else{return}
        start=NSEvent.mouseLocation;origin=owner.panel.frame.origin; moved=false
        downAt=CACurrentMediaTime();pressed=true;speedX=0;petting=false
        owner.wake()
    }
    override func mouseDragged(with event:NSEvent){
        guard let owner=owner, pressed else{return}
        let pos=NSEvent.mouseLocation
        let dx=pos.x-start.x,dy=pos.y-start.y
        if !moved && hypot(dx,dy)<3.0 {return}
        moved=true; owner.motion.holding=true
        speedX=0.48*speedX+0.52*event.deltaX
        owner.motion.drag=limit(Float(speedX/11),-1,1)
        owner.panel.setFrameOrigin(CGPoint(x:origin.x+dx,y:origin.y+dy))
    }
    override func mouseUp(with event:NSEvent){
        guard let owner=owner,pressed else{return}
        pressed=false;owner.motion.holding=false;owner.motion.drag=0
        owner.wake()
        if moved {owner.finishDrop();return}
        if petting {return}
        let loc=owner.local(NSEvent.mouseLocation)
        owner.motion.tap(loc,count:event.clickCount,held:CACurrentMediaTime()-downAt>0.44)
    }
    override func rightMouseDown(with event:NSEvent){
        guard let owner=owner else{return}
        NSMenu.popUpContextMenu(owner.buildMenu(),with:event,for:self)
    }
}
final class Companion:NSObject,NSApplicationDelegate, MTKViewDelegate, NSMenuDelegate {
    let motion=Animation()
    let monitor=Activity()
    let monitorQ=DispatchQueue(label:"local.dragon.tasks",qos:.utility)
    private var polling=false, nextPoll:TimeInterval=0
    private let prefs=UserDefaults.standard
    private var item:NSStatusItem!
    private var renderer:Renderer!
    var panel:CompanionPanel!
    var view:PetSurface!
    private var frames=0, lastTime:TimeInterval=0
    private var lastMouse=NSEvent.mouseLocation, lastMove=CACurrentMediaTime()
    private var pointer=PointerMotion()
    private var edgeActions=true
    private var nextClock:TimeInterval=0
    private var morningKey=0
    private var currentScale:CGFloat=1.12
    private var locked=false
    private var hidden=false
    private var lowPower=false
    private var generation=0
    private var probe=CommandLine.arguments.contains("--probe")
    private var begin=CACurrentMediaTime()
    private var lastProbe=CACurrentMediaTime()
    private var probeFrames=0
    private var maintenance:Timer?
    func applicationDidFinishLaunching(_ note: Notification){
        do { renderer=try Renderer() }
        catch {let alert=NSAlert();alert.messageText="桌宠无法启动";alert.informativeText=String(describing:error);alert.runModal();NSApp.terminate(nil);return}
        prefs.register(defaults:["scale":1.12,"track":true,"doze":true,"auto":true,"idleGestures":true,"edgeActions":true])
        edgeActions=prefs.bool(forKey:"edgeActions")
        if !probe {
            NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(wokeUp),name:NSWorkspace.didWakeNotification,object:nil)
        }
        motion.idleGestures=prefs.bool(forKey:"idleGestures")
        motion.tracking=prefs.bool(forKey:"track");motion.doze=prefs.bool(forKey:"doze")
        motion.mode=Mood(rawValue:prefs.integer(forKey:"mode")) ?? .auto
        currentScale=CGFloat(prefs.double(forKey:"scale"))
        locked=prefs.bool(forKey:"locked"); lowPower=prefs.bool(forKey:"eco")
        let rect=NSRect(origin:.zero,size:size)
        panel=CompanionPanel(contentRect:rect,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.title="小龙娘";panel.isFloatingPanel=true;panel.hidesOnDeactivate=false
        panel.backgroundColor = .clear;panel.isOpaque=false;panel.hasShadow=false
        panel.level = .floating;panel.isReleasedWhenClosed=false
        panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle,.stationary]
        panel.animationBehavior = .none
        view=PetSurface(frame:rect,device:renderer.gpu)
        view.owner=self;view.delegate=self; view.colorPixelFormat = .bgra8Unorm
        view.clearColor=MTLClearColorMake(0,0,0,0);view.layer?.isOpaque=false
        view.layer?.backgroundColor=NSColor.clear.cgColor
        view.autoresizingMask=[.width,.height]
        view.preferredFramesPerSecond=lowPower ? 30 : 60
        panel.contentView=view
        if let position=prefs.string(forKey:"position") {panel.setFrameOrigin(NSPointFromString(position)); constrain()}
        else {home()}
        panel.ignoresMouseEvents=true
        panel.orderFrontRegardless()
        item=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        let image=NSImage(contentsOf:root.appendingPathComponent("Menu.png"))
        image?.size=NSSize(width:21,height:21)
        item.button?.image=image
        if image == nil { item.button?.title="龙" }
        item.button?.toolTip="小龙娘 · 点击打开菜单"
        item.menu=buildMenu()
        begin=CACurrentMediaTime();lastProbe=begin
        monitorStatus()
        maintenance=Timer.scheduledTimer(withTimeInterval:0.65,repeats:true){[weak self]_ in self?.monitorStatus()}
        if probe {print("launch",panel.frame,view.drawableSize,view.layer?.isOpaque as Any);fflush(stdout)}
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        show();motion.react(.wave);return true
    }
    func applicationDidChangeScreenParameters(_ notification: Notification){if panel != nil {constrain()}}
    func applicationWillTerminate(_ notification: Notification){
        maintenance?.invalidate()
        if panel != nil {savePosition()}
    }
    var size:NSSize {NSSize(width:round(192*currentScale),height:round(208*currentScale))}
    func home(){
        guard let screen=NSScreen.main ?? NSScreen.screens.first else{return}
        let r=screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x:r.maxX-size.width-12,y:r.minY+2));savePosition()
    }
    func savePosition(){if !probe{prefs.set(NSStringFromPoint(panel.frame.origin),forKey:"position")}}
    func constrain(){
        let f=panel.frame
        let screens=NSScreen.screens
        guard let screen=screens.max(by:{ a,b in
            let x=f.intersection(a.visibleFrame),y=f.intersection(b.visibleFrame)
            return x.width*x.height<y.width*y.height
        }),screen.visibleFrame.intersects(f) else{home();return}
        let r=screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x:max(r.minX,min(f.minX,r.maxX-f.width)),y:max(r.minY,min(f.minY,r.maxY-f.height))))
        savePosition()
    }
    @objc private func wokeUp(_ note:Notification) {
        nextClock=0;wake()
    }
    private func refreshClock(_ now:TimeInterval) {
        guard now>=nextClock else {return}
        nextClock=now+30
        let date=Date(), calendar=Calendar.current
        motion.day.light=Daylight(hour:calendar.component(.hour,from:date))
        morningKey=Int(calendar.startOfDay(for:date).timeIntervalSince1970)
        motion.day.morningPending = !probe && motion.day.light == .morning &&
            prefs.integer(forKey:"lastMorning") != morningKey
    }
    func finishDrop() {
        let frame=panel.frame
        let screen=panel.screen?.visibleFrame
        constrain()
        guard edgeActions,let r=screen else {return}
        let drop=Landing.at(frame,in:r)
        var pos=panel.frame.origin
        switch drop {
        case .left:pos.x=r.minX
        case .right:pos.x=r.maxX-panel.frame.width
        case .bottom:pos.y=r.minY
        case .plain:return
        }
        panel.setFrameOrigin(pos);savePosition()
        motion.landingSpot=drop
    }
    func local(_ mouse:NSPoint)->CGPoint {
        let f=panel.frame
        let viewport=CGPoint(x:(mouse.x-f.minX)*192/f.width,y:(f.maxY-mouse.y)*208/f.height)
        return renderer.spritePoint(viewport)
    }
    func wake(){ lastMove=CACurrentMediaTime(); motion.idleSeconds=0 }
    func show(){hidden=false;panel.orderFrontRegardless();view.isPaused=false; wake()}
    func monitorStatus(){
        guard !hidden, motion.mode == .auto, !polling, CACurrentMediaTime()>=nextPoll else {return}
        nextPoll=CACurrentMediaTime()+1.15
        polling=true
        let ticket=generation
        monitorQ.async { [weak self] in
            guard let self=self else{return}
            let working=self.monitor.poll()
            DispatchQueue.main.async {
                self.polling=false
                guard ticket==self.generation,self.motion.mode == .auto,!self.hidden else{return}
                if !self.motion.busy && working {self.motion.cancel();self.wake()}
                if self.motion.busy && !working {self.motion.finishedWork(); self.wake()}
                self.motion.busy=working
                self.item.button?.toolTip=working ? "小龙娘 · 正在敲键盘" : "小龙娘 · 点击打开菜单"
            }
        }
    }
    func draw(in view:MTKView){
        guard !hidden,let target=view.currentDrawable else{return}
        let now=CACurrentMediaTime()
        let dt=min(0.05,now-lastTime); lastTime=now
        let mouse=NSEvent.mouseLocation
        let pt=local(mouse)
        self.view.updatePress(now)
        let movement=hypot(mouse.x-lastMouse.x,mouse.y-lastMouse.y)
        refreshClock(now)
        if movement>0.01 {lastMove=now;lastMouse=mouse}
        let watch = !locked && !self.view.pressed && abs(renderer.edgeShift)<1
        let gesture=pointer.sample(.init(Float(pt.x),Float(pt.y)),dt:Float(dt),
            tracking:watch && motion.tracking && motion.canFollowPointer,
            petting:watch && (motion.canFollowPointer || motion.idleMotion.current == .nuzzle))
        motion.affection=pointer.affection
        if let g=gesture,motion.canFollowPointer,now-lastMove<3 {
            motion.play(g,side:pt.x<96 ? -1:1)
        }
        if !self.view.pressed {
            let ignore=locked || !renderer.hit(pt,motion.pose)
            if panel.ignoresMouseEvents != ignore {panel.ignoresMouseEvents=ignore}
        } else {motion.drag *= exp(-Float(dt)*5.0)}
        motion.idleSeconds=now-lastMove
        let rest=1-smooth(Float(now-lastMove-3.7)/2.7)
        motion.pointerSide=pt.x<96 ? -1:1
        let radius=hypot(pt.x-96,pt.y-87)
        let sensitivity=155-92*(1-smooth(Float(radius-53)/125))
        motion.gaze=SIMD2<Float>(tanh(Float(pt.x-96)/sensitivity),tanh(Float(pt.y-87)/sensitivity))*rest
        let params=motion.frame(Float(dt))
        if motion.idleMotion.current == .morning && !probe && !motion.idleMotion.explicit &&
            prefs.integer(forKey:"lastMorning") != morningKey {
            prefs.set(morningKey,forKey:"lastMorning")
        }
        renderer.draw(params,target.texture,target)
        frames+=1
        if probe {
            probeFrames+=1
            if now-lastProbe>=1 {
                print("fps",Double(probeFrames)/(now-lastProbe),"pose",motion.pose,"busy",motion.busy,"visible",panel.isVisible,"size",view.drawableSize,"bytes",MemoryLayout<Params>.stride)
                fflush(stdout);lastProbe=now;probeFrames=0
            }
            if now-begin>=5.3 {NSApp.terminate(nil)}
        }
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
    func menuNeedsUpdate(_ menu:NSMenu){ fill(menu) }
    func buildMenu()->NSMenu {let m=NSMenu();m.delegate=self;fill(m);return m}
    func fill(_ m:NSMenu){
        m.removeAllItems()
        func add(_ title:String,_ tag:Int,_ on:Bool=false){
            let v=NSMenuItem(title:title,action:#selector(command(_:)),keyEquivalent:"")
            v.target=self;v.tag=tag;v.state=on ? .on : .off;m.addItem(v)
        }
        let caption=motion.mode == .auto ? (motion.busy ? "小龙娘 · 工作中" : "小龙娘 · 陪伴中") : "小龙娘"
        m.addItem(NSMenuItem(title:caption,action:nil,keyEquivalent:""))
        add(hidden ? "显示桌宠" : "暂时隐藏",1)
        add("回到主屏右下角",2)
        add("鼠标穿透",3,locked)
        m.addItem(.separator())
        for (id,label) in ["跟随 Codex 任务","自由活动","一直敲键盘","打瞌睡"].enumerated(){add(label,id+10,motion.mode.rawValue==id)}
        m.addItem(.separator())
        add("视线跟随鼠标",4,motion.tracking)
        add("待机小动作",7,motion.idleGestures)
        add("拖到边缘探头或坐下",8,edgeActions)
        add("鼠标静止三分钟后小憩",5,motion.doze)
        add("省电模式 · 30 帧",6,lowPower)
        let sizes=NSMenuItem(title:"桌宠大小",action:nil,keyEquivalent:"")
        let sm=NSMenu()
        for (i,s) in ["迷你","小巧","标准","大","特大"].enumerated(){
            let v=NSMenuItem(title:s,action:#selector(command(_:)),keyEquivalent:"")
            v.tag=20+i;v.target=self;v.state=abs(scales[i]-currentScale)<0.01 ? .on : .off;sm.addItem(v)
        }
        sizes.submenu=sm;m.addItem(sizes)
        m.addItem(.separator())
        add("打个招呼",31);add("庆祝一下",32)
        let habits=NSMenuItem(title:"动作预览",action:nil,keyEquivalent:"")
        let previews=NSMenu()
        for (tag,name) in [(40,"开电脑、思考与收工"),(41,"入睡与醒来"),(42,"工作间隙舒展翅膀")] {
            let entry=NSMenuItem(title:name,action:#selector(command(_:)),keyEquivalent:"")
            entry.tag=tag;entry.target=self;previews.addItem(entry)
        }
        for g in IdleMotion.Gesture.allCases where g != .bedtime && g != .waking {
            if g == .edge {continue} // Only peek against a real screen edge.
            if g == .morning || g == .glance || g == .tea || g == .horn {previews.addItem(.separator())}
            let entry=NSMenuItem(title:g.title,action:#selector(command(_:)),keyEquivalent:"")
            entry.tag=100+g.rawValue;entry.target=self;previews.addItem(entry)
        }
        habits.submenu=previews;m.addItem(habits)
        add("使用说明",33)
        m.addItem(.separator());add("退出小龙娘",99)
    }
    let scales:[CGFloat]=[0.76,0.93,1.12,1.35,1.6]
    @objc func command(_ sender:NSMenuItem){
        switch sender.tag {
        case 1:
            if hidden{show()}else{
                hidden=true;view.isPaused=true;panel.orderOut(nil)
                generation+=1
                monitorQ.async { [monitor] in monitor.pause() }
            }
        case 2:show();home()
        case 3:locked.toggle();prefs.set(locked,forKey:"locked")
        case 4:motion.tracking.toggle();prefs.set(motion.tracking,forKey:"track")
        case 5:motion.doze.toggle();prefs.set(motion.doze,forKey:"doze")
        case 6:lowPower.toggle();prefs.set(lowPower,forKey:"eco");view.preferredFramesPerSecond=lowPower ? 30 : 60
        case 7:motion.idleGestures.toggle();prefs.set(motion.idleGestures,forKey:"idleGestures")
        case 8:edgeActions.toggle();prefs.set(edgeActions,forKey:"edgeActions")
        case 10...13:
            generation+=1;motion.busy=false;motion.cancel()
            motion.mode=Mood(rawValue:sender.tag-10)!;prefs.set(motion.mode.rawValue,forKey:"mode")
            if motion.mode != .auto { monitorQ.async { [monitor] in monitor.pause() } }
            item.button?.toolTip="小龙娘 · 点击打开菜单"
            show();nextPoll=0;monitorStatus()
        case 20...24:
            currentScale=scales[sender.tag-20];prefs.set(Double(currentScale),forKey:"scale")
            let f=panel.frame
            panel.setFrame(NSRect(x:f.midX-size.width/2,y:f.minY,width:size.width,height:size.height),display:true);constrain();show()
        case 31:show();motion.react(.wink)
        case 32:show();motion.react(.clap)
        case 33:NSWorkspace.shared.open(root.appendingPathComponent("使用说明.txt"))
        case 40,41,42:show();motion.demonstrate(sender.tag==40 ? .work:(sender.tag==41 ? .sleep:.recess))
        case 99:NSApp.terminate(nil)
        case 100...199:
            if let gesture=IdleMotion.Gesture(rawValue:sender.tag-100) {
                show();motion.play(gesture,side:gesture == .peek && motion.tracking ? motion.pointerSide:1)
            }
        default:break
        }
    }
}
