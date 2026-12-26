import Foundation
import CoreServices

// Codex continues appending to the original date folder when an old chat
// resumes. Use directory notifications so we needn't walk history each poll.
final class SessionChanges {
    private final class Queue {
        private let lock=NSLock()
        private var changed=Set<String>()
        private var rescan=false
        func record(_ path:String, lost:Bool) {
            lock.lock();defer{lock.unlock()}
            rescan = rescan || lost
            changed.insert(path)
        }
        func drain()->(Set<String>,Bool) {
            lock.lock();defer{lock.unlock()}
            let result=(changed,rescan)
            changed=[];rescan=false
            return result
        }
    }
    private let pending=Queue()
    private var stream:FSEventStreamRef?
    private var lastScan=Date.distantPast
    private let root:URL
    init(root:URL) {
        self.root=root
        var context=FSEventStreamContext(version:0,info:Unmanaged.passUnretained(pending).toOpaque(),
            retain:{ info in _ = Unmanaged<Queue>.fromOpaque(info!).retain(); return info },
            release:{ info in Unmanaged<Queue>.fromOpaque(info!).release() },copyDescription:nil)
        let flags=FSEventStreamCreateFlags(kFSEventStreamCreateFlagNoDefer | kFSEventStreamCreateFlagFileEvents)
        guard let s=FSEventStreamCreate(nil,{ _,info,count,paths,events,_ in
            let queue=Unmanaged<Queue>.fromOpaque(info!).takeUnretainedValue()
            let dirs=paths.assumingMemoryBound(to:UnsafePointer<CChar>.self)
            for i in 0..<count {
                queue.record(String(cString:dirs[i]),lost:(events[i] & UInt32(kFSEventStreamEventFlagMustScanSubDirs)) != 0)
            }
        },&context,[root.path] as CFArray,FSEventStreamEventId(kFSEventStreamEventIdSinceNow),0.34,flags) else{return}
        FSEventStreamSetDispatchQueue(s,DispatchQueue(label:"local.dragon.session-changes",qos:.utility))
        if FSEventStreamStart(s) {stream=s}
        else {FSEventStreamInvalidate(s);FSEventStreamRelease(s)}
    }
    deinit {
        if let s=stream {FSEventStreamStop(s);FSEventStreamInvalidate(s);FSEventStreamRelease(s)}
    }
    func additionalDays(now:Date)->Set<URL> {
        let (paths,lost)=pending.drain()
        var days=Set<URL>()
        // Rebuild from numeric year/month/day folders on startup or event loss.
        // Read only directory metadata here. Activity filters files by mtime.
        if lost || now.timeIntervalSince(lastScan) > (stream == nil ? 8 : 900) {
            lastScan=now
            var dirs=[root]
            for width in [4,2,2] {
                dirs=dirs.flatMap { dir -> [URL] in
                    let children=(try? FileManager.default.contentsOfDirectory(at:dir,includingPropertiesForKeys:[.isDirectoryKey,.isSymbolicLinkKey],options:.skipsHiddenFiles)) ?? []
                    return children.filter { url in
                        let name=url.lastPathComponent
                        guard name.count==width,Int(name) != nil,
                              let info=try? url.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey]) else {return false}
                        return info.isDirectory==true && info.isSymbolicLink != true
                    }
                }
            }
            days.formUnion(dirs)
        }
        for path in paths {
            let file=URL(fileURLWithPath:path,isDirectory:false)
            guard file.lastPathComponent.hasPrefix("rollout-"),file.pathExtension=="jsonl" else{continue}
            // Rebuild the relative path under the configured root. macOS can
            // report the same directory as /private/var/... or /var/....
            let parts=file.deletingLastPathComponent().pathComponents.suffix(3)
            guard parts.map({$0.count}) == [4,2,2],parts.allSatisfy({Int($0) != nil}) else{continue}
            let day=parts.reduce(root){$0.appendingPathComponent($1,isDirectory:true)}
            if day.resolvingSymlinksInPath().path == day.path {days.insert(day)}
        }
        return days
    }
}
