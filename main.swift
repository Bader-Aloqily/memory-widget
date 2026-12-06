// Memory Widget: a menu bar app that shows how full the Mac's memory is,
// in plain language, and which apps are using it.
import SwiftUI
import AppKit
import Darwin
import ServiceManagement

// MARK: - Reading memory

struct MemStats {
    var total = 0.0, app = 0.0, wired = 0.0, compressed = 0.0, cached = 0.0, free = 0.0
    var swapUsed = 0.0, swapTotal = 0.0
    var pressure: Int32 = 1          // kernel level: 1 normal, 2 warning, 4 critical
    var used: Double { app + wired + compressed }
    var usedPct: Double { total > 0 ? used / total : 0 }
}

enum Status { case ok, tight, out }

func readStats() -> MemStats {
    var s = MemStats()
    s.total = Double(ProcessInfo.processInfo.physicalMemory)
    var vm = vm_statistics64_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
    let kr = withUnsafeMutablePointer(to: &vm) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
        }
    }
    if kr == KERN_SUCCESS {
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        let p = Double(pageSize)
        s.app = max(0, Double(Int64(vm.internal_page_count) - Int64(vm.purgeable_count)) * p)
        s.wired = Double(vm.wire_count) * p
        s.compressed = Double(vm.compressor_page_count) * p
        s.cached = Double(UInt64(vm.external_page_count) + UInt64(vm.purgeable_count)) * p
        s.free = max(0, s.total - s.app - s.wired - s.compressed - s.cached)
    }
    var sw = xsw_usage()
    var swSize = MemoryLayout<xsw_usage>.size
    if sysctlbyname("vm.swapusage", &sw, &swSize, nil, 0) == 0 {
        s.swapUsed = Double(sw.xsu_used)
        s.swapTotal = Double(sw.xsu_total)
    }
    var lvl: Int32 = 1
    var lvlSize = MemoryLayout<Int32>.size
    if sysctlbyname("kern.memorystatus_vm_pressure_level", &lvl, &lvlSize, nil, 0) == 0 { s.pressure = lvl }
    return s
}

func status(_ s: MemStats) -> Status {
    if s.pressure >= 4 { return .out }
    if s.pressure == 2 || s.swapUsed > s.total * 0.25 { return .tight }
    return .ok
}

// Groups every process by the app it belongs to (Brave's 50 helpers count as "Brave Browser").
func appLabel(_ path: String) -> String {
    if path.contains("/claude-code/") || path.contains("/claude/versions/") || path.hasSuffix("/claude") { return "Claude Code sessions" }
    var name = (path as NSString).lastPathComponent
    if let r = path.range(of: ".app/") {
        name = String(path[..<r.lowerBound].split(separator: "/").last ?? Substring(name))
    }
    switch name {
    case "claude": return "Claude Code sessions"
    case "node", "esbuild", "npm", "workerd": return "Dev servers (node)"
    case "Code", "Visual Studio Code": return "VS Code"
    default: return name
    }
}

struct AppUse: Identifiable { let name: String; let bytes: Double; var id: String { name } }

func topApps(limit: Int = 6) -> [AppUse] {
    let n = proc_listallpids(nil, 0)
    guard n > 0 else { return [] }
    var pids = [pid_t](repeating: 0, count: Int(n) + 64)
    let got = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
    var groups: [String: Double] = [:]
    var buf = [CChar](repeating: 0, count: 4096)
    for pid in pids.prefix(Int(max(0, got))) where pid > 0 {
        var ri = rusage_info_v4()
        let r = withUnsafeMutablePointer(to: &ri) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
        }
        guard r == 0, proc_pidpath(pid, &buf, UInt32(buf.count)) > 0 else { continue }
        groups[appLabel(String(cString: buf)), default: 0] += Double(ri.ri_phys_footprint)
    }
    return groups.sorted { $0.value > $1.value }.prefix(limit).map { AppUse(name: $0.key, bytes: $0.value) }
}

func gb(_ b: Double) -> String {
    b >= 1_000_000_000 ? String(format: "%.1f GB", b / 1_073_741_824) : String(format: "%.0f MB", b / 1_048_576)
}

// MARK: - Model

final class Monitor: ObservableObject {
    @Published var s = MemStats()
    @Published var apps: [AppUse] = []
    @Published var history: [Double] = []      // used % over the last 10 minutes
    private var timer: Timer?
    private var tick = 0

    init() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func refresh() {
        s = readStats()
        history.append(s.usedPct)
        if history.count > 200 { history.removeFirst(history.count - 200) }
        if tick % 2 == 0 { apps = topApps() }
        tick += 1
    }

    var menuTitle: String {
        let dot = ["🟢", "🟡", "🔴"][[Status.ok: 0, .tight: 1, .out: 2][status(s)]!]
        return "\(dot) \(Int((s.usedPct * 100).rounded()))%"
    }
}

// MARK: - Colours

extension Color {
    static let appMem = Color(red: 0.25, green: 0.52, blue: 0.96)
    static let wiredMem = Color(red: 0.96, green: 0.62, blue: 0.20)
    static let compMem = Color(red: 0.62, green: 0.40, blue: 0.92)
    static let cacheMem = Color.gray.opacity(0.45)
    static let freeMem = Color.green.opacity(0.35)
    static let okC = Color(red: 0.20, green: 0.72, blue: 0.40)
    static let tightC = Color(red: 0.95, green: 0.68, blue: 0.10)
    static let outC = Color(red: 0.92, green: 0.28, blue: 0.25)
}

// MARK: - Views

struct Panel: View {
    @ObservedObject var m: Monitor
    var snapshot = false   // the screenshot renderer can't draw switches, so hide it there

    var body: some View {
        let s = m.s
        let st = status(s)
        VStack(alignment: .leading, spacing: 14) {
            header(st, s)
            memoryBar(s)
            swapBar(s)
            historyChart
            appsList(s)
            footer
        }
        .padding(16)
        .frame(width: 340)
    }

    func header(_ st: Status, _ s: MemStats) -> some View {
        let (color, title, line): (Color, String, String) = {
            switch st {
            case .ok: return (.okC, "Memory is fine", "Your Mac has room. Slowness right now is not from memory.")
            case .tight: return (.tightC, "Memory is tight",
                                 "Your Mac is using the disk as extra memory (\(gb(s.swapUsed))). That is slower. Close an app below.")
            case .out: return (.outC, "Out of memory",
                               "This is why your Mac is slow. Close the biggest app below, or restart.")
            }
        }()
        return HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle().stroke(Color.secondary.opacity(0.2), lineWidth: 7)
                Circle().trim(from: 0, to: s.usedPct).stroke(color, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int((s.usedPct * 100).rounded()))%").font(.system(size: 14, weight: .bold, design: .rounded))
            }
            .frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(color)
                Text(line).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    func memoryBar(_ s: MemStats) -> some View {
        let parts: [(String, Double, Color, String)] = [
            ("Apps", s.app, .appMem, "open apps and tabs"),
            ("System", s.wired, .wiredMem, "macOS itself, can't be freed"),
            ("Squeezed", s.compressed, .compMem, "packed to fit, slows the Mac"),
            ("Cache", s.cached, .cacheMem, "reusable, freed when needed"),
            ("Free", s.free, .freeMem, "empty"),
        ]
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Memory").font(.system(size: 12, weight: .semibold))
                Spacer()
                Text("\(gb(s.used)) used of \(gb(s.total))").font(.system(size: 12)).foregroundStyle(.secondary)
            }
            GeometryReader { g in
                HStack(spacing: 1) {
                    ForEach(parts, id: \.0) { p in
                        Rectangle().fill(p.2).frame(width: max(0, g.size.width * p.1 / max(s.total, 1) - 1))
                    }
                }
            }
            .frame(height: 16).clipShape(RoundedRectangle(cornerRadius: 4))
            VStack(alignment: .leading, spacing: 3) {
                ForEach(parts, id: \.0) { p in
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2).fill(p.2).frame(width: 9, height: 9)
                        Text(p.0).font(.system(size: 11, weight: .medium)).frame(width: 62, alignment: .leading)
                        Text(gb(p.1)).font(.system(size: 11).monospacedDigit()).frame(width: 52, alignment: .trailing)
                        Text(p.3).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
        }
    }

    func swapBar(_ s: MemStats) -> some View {
        let frac = s.swapUsed / max(s.total, 1)        // compared with real memory size
        let c: Color = frac > 0.5 ? .outC : frac > 0.25 ? .tightC : .okC
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Disk used as memory").font(.system(size: 12, weight: .semibold))
                Spacer()
                Text(gb(s.swapUsed)).font(.system(size: 12).monospacedDigit()).foregroundStyle(c)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4).fill(Color.secondary.opacity(0.15))
                    RoundedRectangle(cornerRadius: 4).fill(c).frame(width: g.size.width * min(1, frac))
                }
            }
            .frame(height: 8)
            Text("The more here, the slower the Mac. A restart empties it.")
                .font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }

    var historyChart: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Last 10 minutes").font(.system(size: 12, weight: .semibold))
            GeometryReader { g in
                let h = m.history
                let step = g.size.width / CGFloat(max(1, 199))
                let x0 = g.size.width - CGFloat(max(0, h.count - 1)) * step
                ZStack {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: g.size.height * 0.2))
                        p.addLine(to: CGPoint(x: g.size.width, y: g.size.height * 0.2))
                    }
                    .stroke(Color.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    Path { p in
                        for (i, v) in h.enumerated() {
                            let pt = CGPoint(x: x0 + CGFloat(i) * step, y: g.size.height * (1 - CGFloat(v)))
                            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                        }
                    }
                    .stroke(Color.appMem, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                }
            }
            .frame(height: 44)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.07)))
        }
    }

    func appsList(_ s: MemStats) -> some View {
        let top = m.apps.first?.bytes ?? 1
        return VStack(alignment: .leading, spacing: 6) {
            Text("Biggest users").font(.system(size: 12, weight: .semibold))
            ForEach(m.apps) { a in
                HStack(spacing: 8) {
                    Text(a.name).font(.system(size: 12)).lineLimit(1).frame(width: 150, alignment: .leading)
                    GeometryReader { g in
                        RoundedRectangle(cornerRadius: 3).fill(Color.appMem.opacity(0.75))
                            .frame(width: max(3, g.size.width * a.bytes / top))
                    }
                    .frame(height: 8)
                    Text(gb(a.bytes)).font(.system(size: 11).monospacedDigit()).foregroundStyle(.secondary)
                        .frame(width: 56, alignment: .trailing)
                }
            }
            Text("macOS background services aren't listed here.")
                .font(.system(size: 10)).foregroundStyle(.tertiary)
        }
    }

    @State private var atLogin = SMAppService.mainApp.status == .enabled

    var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
        if !snapshot { Toggle("Start at login", isOn: Binding(get: { atLogin }, set: { on in
            try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
            atLogin = SMAppService.mainApp.status == .enabled
        }))
        .toggleStyle(.switch).controlSize(.small).font(.system(size: 12)) }
        HStack {
            Button("Open Activity Monitor") {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
            }
            Spacer()
            Button("Close widget") { NSApplication.shared.terminate(nil) }
        }
        .font(.system(size: 12))
        }
    }
}

// MARK: - App

@main
struct MemoryWidgetApp: App {
    @StateObject private var m = Monitor()

    init() {
        // `MemoryWidget --snapshot out.png` renders the panel to a picture (used to check the design).
        let args = CommandLine.arguments
        // `--enable-login` / `--disable-login` turn start-at-login on or off, then exit.
        if args.contains("--enable-login") { try? SMAppService.mainApp.register(); exit(0) }
        if args.contains("--disable-login") { try? SMAppService.mainApp.unregister(); exit(0) }
        if let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
            let mon = Monitor()
            for _ in 0..<40 { mon.history.append(mon.s.usedPct + Double.random(in: -0.03...0.03)) }
            let r = ImageRenderer(content: Panel(m: mon, snapshot: true).background(Color(nsColor: .windowBackgroundColor)))
            r.scale = 2
            if let img = r.nsImage, let tiff = img.tiffRepresentation,
               let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: args[i + 1]))
            }
            exit(0)
        }
    }

    var body: some Scene {
        MenuBarExtra {
            Panel(m: m)
        } label: {
            Text(m.menuTitle)
        }
        .menuBarExtraStyle(.window)
    }
}
