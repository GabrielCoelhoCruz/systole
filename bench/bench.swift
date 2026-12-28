// Measures Mac apps from the outside, so the same ruler fits all of them.
//   swiftc -O bench/bench.swift -o /tmp/bench
//   /tmp/bench launch <binary> [arguments]   milliseconds until its first window shows with a page drawn in it, then until any window; ends it.
//                                            Needs Screen Recording for the terminal, to look at the window.
//   /tmp/bench use <pid> <seconds>           memory and CPU of the app and every process it started
import AppKit
import Darwin

func family(_ root: pid_t) -> [pid_t] {
    var ids = [pid_t](repeating: 0, count: 8192)
    let n = Int(proc_listallpids(&ids, Int32(ids.count * 4)))
    var parent = [pid_t: pid_t]()
    for id in ids.prefix(n) {
        var info = proc_bsdinfo()
        if proc_pidinfo(id, PROC_PIDTBSDINFO, 0, &info, Int32(MemoryLayout<proc_bsdinfo>.size)) > 0 { parent[id] = pid_t(info.pbi_ppid) }
    }
    var all = [root], i = 0
    while i < all.count { all += parent.filter { $0.value == all[i] }.map(\.key); i += 1 }
    return all
}
/// The footprint is the number Activity Monitor shows as Memory.
func usage(_ id: pid_t) -> (memory: UInt64, cpu: UInt64)? {
    var r = rusage_info_v4()
    let ok = withUnsafeMutablePointer(to: &r) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(id, RUSAGE_INFO_V4, $0) } }
    return ok == 0 ? (r.ri_phys_footprint, r.ri_user_time + r.ri_system_time) : nil
}

/// The old call still works and is quick, though the headers no longer have it. ScreenCaptureKit takes longer than what is measured.
typealias Shoot = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
let shoot = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage").map { unsafeBitCast($0, to: Shoot.self) }
/// Whether something is drawn in the middle of the window, below its title and above its foot: enough pixels unlike the corner's.
/// An empty window is one colour, or a soft shade of it.
func hasPage(_ window: UInt32) -> Bool {
    // Only this window, without its shadow, one pixel for each point.
    guard let image = shoot?(.null, 8, window, 1 | 16)?.takeRetainedValue(), image.width > 300 else { return false }
    let w = image.width, h = image.height
    var pixels = [UInt8](repeating: 0, count: w * h)
    let paper = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
    paper.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    var unlike = 0
    for y in stride(from: h / 20, to: h * 4 / 5, by: 1) { for x in stride(from: w / 4, to: w * 7 / 10, by: 1) where abs(Int(pixels[y * w + x]) - Int(pixels[(h / 2) * w + w / 2])) > 60 { unlike += 1 } }
    return unlike > 200
}

let a = CommandLine.arguments
if a.count > 2 && a[1] == "launch" {
    guard CGPreflightScreenCaptureAccess(), shoot != nil else { print("needs Screen Recording"); exit(1) }
    let app = Process()
    app.executableURL = URL(fileURLWithPath: a[2])
    app.arguments = Array(a.dropFirst(3))
    app.standardOutput = FileHandle.nullDevice
    app.standardError = FileHandle.nullDevice
    let start = DispatchTime.now().uptimeNanoseconds
    try app.run()
    var ms = -1.0, bare = -1.0
    while ms < 0, DispatchTime.now().uptimeNanoseconds - start < 20_000_000_000 {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]]
        let mine = windows.first { ($0["kCGWindowOwnerPID"] as? Int32) == app.processIdentifier && ($0["kCGWindowLayer"] as? Int) == 0 && (($0["kCGWindowBounds"] as? [String: Double])?["Width"] ?? 0) > 300 }
        let seen = DispatchTime.now().uptimeNanoseconds
        if mine != nil && bare < 0 { bare = Double(seen - start) / 1e6 }
        if let id = mine?["kCGWindowNumber"] as? UInt32, hasPage(id) {
            ms = Double(seen - start) / 1e6
        } else { usleep(2000) }
    }
    print(Int(ms), Int(bare))
    usleep(700_000)
    for id in family(app.processIdentifier).reversed() { kill(id, SIGTERM) }
    usleep(600_000)
    if app.isRunning { kill(app.processIdentifier, SIGKILL) }
} else if a.count > 3 && a[1] == "use" {
    var base = mach_timebase_info()
    mach_timebase_info(&base)
    let ids = family(pid_t(a[2])!), seconds = Double(a[3])!
    let before = ids.compactMap { usage($0)?.cpu }.reduce(0, +)
    Thread.sleep(forTimeInterval: seconds)
    let now = ids.compactMap(usage)
    let cpu = Double(now.map(\.cpu).reduce(0, +) &- before) * Double(base.numer) / Double(base.denom) / 1e9 / seconds * 100
    print(String(format: "%.0f MB, %.1f%% CPU, %d processes", Double(now.map(\.memory).reduce(0, +)) / 1048576, cpu, now.count))
} else { print("bench launch <binary> | bench use <pid> <seconds>") }
