import Foundation

// Read only the discriminator at the start of each JSONL line. Never parse or store message bodies.
final class Activity {
    struct Cursor {
        var offset: UInt64 = 0
        var prefix = Data()
        var working = false
        mutating func feed(_ data: Data) {
            var i = data.startIndex
            while i < data.endIndex {
                let end = data[i...].firstIndex(of: 10) ?? data.endIndex
                if prefix.count < 215 { prefix.append(data[i..<min(i+215-prefix.count,end)]) }
                if end == data.endIndex { break }
                let line = String(decoding: prefix, as: UTF8.self)
                if let pos = line.range(of: #""type":"event_msg","payload":{"type":""#), pos.lowerBound.utf16Offset(in: line) < 65 {
                    let state = line[pos.upperBound...].prefix(while: {$0 != "\""})
                    switch state {
                    case "task_started","turn_started": working = true
                    case "task_complete","turn_complete","turn_aborted","task_aborted": working = false
                    default: break
                    }
                }
                prefix.removeAll(keepingCapacity:true)
                i=end+1
            }
        }
    }
    private var cursors = [URL:Cursor]()
    private var changes:SessionChanges?
    func pause() {
        changes=nil
        cursors.removeAll()
    }
    private let root: URL
    init(root: URL? = nil) {
        let home=ProcessInfo.processInfo.environment["CODEX_HOME"].map{URL(fileURLWithPath:$0)} ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
        self.root=(root ?? home.appendingPathComponent("sessions")).resolvingSymlinksInPath()
    }
    func poll() -> Bool {
        let now=Date(), fm=FileManager.default
        let fmt=DateFormatter()
        fmt.locale=Locale(identifier:"en_US_POSIX")
        fmt.dateFormat="yyyy/MM/dd"
        if changes == nil { changes=SessionChanges(root:root) }
        var dirs=changes!.additionalDays(now:now)
        for zone in [TimeZone.current,TimeZone(secondsFromGMT:0)!] {
            fmt.timeZone=zone
            for d in [0.0, -86400.0] {
                dirs.insert(root.appendingPathComponent(fmt.string(from:now.addingTimeInterval(d)),isDirectory:true))
            }
        }
        // Refresh metadata for tracked files even if the directory is quiet.
        var files=Set(cursors.keys.map{URL(fileURLWithPath:$0.path,isDirectory:false)})
        for dir in dirs {
            if let children=try? fm.contentsOfDirectory(at:dir,includingPropertiesForKeys:[.contentModificationDateKey,.fileSizeKey,.isRegularFileKey,.isSymbolicLinkKey]) {
                files.formUnion(children.filter{$0.pathExtension=="jsonl" && $0.lastPathComponent.hasPrefix("rollout-")})
            }
        }
        var active=false
        for file in files {
            guard let info=try? file.resourceValues(forKeys:[.contentModificationDateKey,.fileSizeKey,.isRegularFileKey,.isSymbolicLinkKey]), info.isRegularFile==true, info.isSymbolicLink != true,
                  let modified=info.contentModificationDate, now.timeIntervalSince(modified)<900, let bytes=info.fileSize else {cursors[file]=nil; continue}
            var cur=cursors[file] ?? Cursor()
            if cur.offset>bytes {cur=Cursor()}
            if bytes>cur.offset {
                guard let f=try? FileHandle(forReadingFrom:file) else {continue}
                defer {try? f.close()}
                if cur.offset==0 && bytes>16_777_216 {cur.offset=UInt64(bytes-16_777_216)}
                do {
                    try f.seek(toOffset:cur.offset)
                    while cur.offset < bytes {
                        guard let data=try f.read(upToCount:131072),!data.isEmpty else{break}
                        cur.feed(data)
                        cur.offset += UInt64(data.count)
                    }
                } catch { continue }
                cursors[file]=cur
            }
            if cur.working {active=true}
        }
        return active
    }
}
