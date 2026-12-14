import AppKit
import IOKit.ps

typealias Properties = [String: Any]

func readBattery() -> Properties {
    let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
    guard service != 0 else { return [:] }
    defer { IOObjectRelease(service) }
    var data: Unmanaged<CFMutableDictionary>?
    guard IORegistryEntryCreateCFProperties(service, &data, kCFAllocatorDefault, 0) == KERN_SUCCESS
        else { return [:] }
    return data?.takeRetainedValue() as? Properties ?? [:]
}

struct Reading {
    let data: Properties
    var charging: Bool {
        data["IsCharging"] as? Bool == true && data["ExternalConnected"] as? Bool != false
            && data["BatteryInstalled"] as? Bool != false && data["FullyCharged"] as? Bool != true
    }
    func number(_ key: String) -> Int? { (data[key] as? NSNumber).map { Int($0.int32Value) } }
    var watts: Double? {
        guard charging else { return nil }
        if let mv = number("Voltage"), (1000...30000).contains(mv),
           let ma = number("InstantAmperage"), (1...30000).contains(ma) {
            return Double(mv * ma) / 1e6
        }
        for key in ["PowerTelemetryData", "BatteryData"] {
            if let values = data[key] as? Properties,
               let mw = values["BatteryPower"] as? Int, (1...500000).contains(mw) {
                return Double(mw) / 1000
            }
        }
        return nil
    }
    var title: String {
        guard let w = watts else { return "— W" }
        if w < 0.05 { return "<0.1W" }
        return w < 1 ? String(format: "%.1fW", w) : String(format: "%.0fW", w)
    }
    var lines: [String] {
        var result = ["电池充电  " + (watts.map { $0 < 0.05 ? "<0.1 W" : String(format: "%.1f W", $0) } ?? "—")]
        if let current = number("CurrentCapacity"), let max = number("MaxCapacity"),
           max > 0, (0...max).contains(current) {
            result.append("电量  \(current * 100 / max)%")
        }
        if let minutes = number("AvgTimeToFull") ?? number("TimeRemaining"), (1...1440).contains(minutes) {
            result.append("约 \(minutes) 分钟充满")
        }
        if let telemetry = data["PowerTelemetryData"] as? Properties,
           let mw = telemetry["SystemPowerIn"] as? Int, (1...500000).contains(mw) {
            result.append(String(format: "整机输入  %.1f W", Double(mw) / 1000))
        }
        return result
    }
}

enum Login {
    static let file = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/LaunchAgents/local.ChargeWatt.plist")
    static var enabled: Bool { FileManager.default.fileExists(atPath: file.path) }
    static func set(_ enable: Bool) throws {
        if !enable {
            if enabled { try FileManager.default.removeItem(at: file) }
            return
        }
        let job: Properties = ["Label": "local.ChargeWatt", "RunAtLoad": true,
            "ProgramArguments": ["/usr/bin/open", "-g", Bundle.main.bundlePath]]
        let plist = try PropertyListSerialization.data(fromPropertyList: job, format: .xml, options: 0)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try plist.write(to: file, options: .atomic)
    }
}

enum Position {
    static let name = "ChargeWatt"
    static let key = "NSStatusItem Preferred Position " + name

    static func seed(_ defaults: UserDefaults) {
        if defaults.object(forKey: key) == nil {
            defaults.set(Float(180), forKey: key)
        }
    }
}

final class Controller: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var preview: Int?
    var item: NSStatusItem?
    var timer: Timer?
    var source: CFRunLoopSource?

    func applicationDidFinishLaunching(_ notification: Notification) {
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            Unmanaged<Controller>.fromOpaque(context).takeUnretainedValue().refresh()
        }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(woke),
            name: NSWorkspace.didWakeNotification, object: nil)
        refresh()
        if preview != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 100) { NSApp.terminate(nil) }
            if CommandLine.arguments.contains("--rebuild") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    self.update(Reading(data: [:]))
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.refresh() }
                }
            }
            if CommandLine.arguments.contains("--show-menu") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 7) { self.item?.button?.performClick(nil) }
            }
        }
    }

    @objc func woke() { refresh() }
    func currentReading() -> Reading {
        var data = readBattery()
        if let preview {
            if preview == 0 { return Reading(data: [:]) }
            if preview > 0 {
                data["IsCharging"] = true
                data["BatteryInstalled"] = true
                data["FullyCharged"] = false
                data["ExternalConnected"] = true
                data["Voltage"] = 10000
                data["InstantAmperage"] = preview * 100
            }
        }
        return Reading(data: data)
    }
    func refresh() { update(currentReading()) }
    func update(_ reading: Reading) {
        guard reading.charging else {
            timer?.invalidate()
            timer = nil
            if let item {
                let defaults = UserDefaults.standard
                let saved = defaults.object(forKey: Position.key)
                NSStatusBar.system.removeStatusItem(item)
                if defaults.object(forKey: Position.key) == nil, let saved {
                    defaults.set(saved, forKey: Position.key)
                }
            }
            item = nil
            return
        }
        if item == nil {
            Position.seed(.standard)
            let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            status.autosaveName = Position.name
            let menu = NSMenu()
            menu.autoenablesItems = false
            menu.delegate = self
            status.menu = menu
            item = status
            let ticker = Timer(timeInterval: 4, repeats: true) { [weak self] _ in self?.refresh() }
            ticker.tolerance = 0.8
            RunLoop.main.add(ticker, forMode: .common)
            timer = ticker
        }
        let title = reading.title
        guard let item, let button = item.button, button.attributedTitle.string != title else { return }
        // Keep the native button rendering path. Custom subviews trigger continuous snapshots.
        let text = NSAttributedString(string: title, attributes: [
            .foregroundColor: NSColor.labelColor,
            .font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        ])
        let width = ceil(text.size().width) + 1
        if item.length != width { item.length = width }
        button.attributedTitle = text
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for line in currentReading().lines {
            menu.addItem(withTitle: line, action: nil, keyEquivalent: "").isEnabled = true
        }
        menu.addItem(.separator())
        let login = menu.addItem(withTitle: "登录时启动（下次登录生效）", action: #selector(toggle), keyEquivalent: "")
        login.isEnabled = preview == nil
        login.target = self
        login.state = Login.enabled ? .on : .off
        menu.addItem(withTitle: "退出 ChargeWatt", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc func toggle() {
        guard preview == nil else { return }
        do { try Login.set(!Login.enabled) }
        catch { NSAlert(error: error).runModal() }
    }
}

let args = CommandLine.arguments
let controller = Controller()
if let index = args.firstIndex(of: "--preview") {
    guard args.indices.contains(index + 1) else { exit(2) }
    let value = args[index + 1]
    guard let watts = value == "live" ? -1 : Int(value), (0...300).contains(watts) || value == "live"
        else { exit(2) }
    controller.preview = watts
} else if CommandLine.arguments.contains("--login-on") { try Login.set(true); exit(0) }
else if CommandLine.arguments.contains("--login-off") { try Login.set(false); exit(0) }
let app = NSApplication.shared
if CommandLine.arguments.contains("--check") {
    let suite = "ChargeWatt.Check." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    Position.seed(defaults)
    precondition(defaults.float(forKey: Position.key) == 180)
    defaults.set(375, forKey: Position.key)
    Position.seed(defaults)
    precondition(defaults.integer(forKey: Position.key) == 375)
    defaults.removePersistentDomain(forName: suite)
    let sample: Properties = ["IsCharging": true, "Voltage": 12000, "InstantAmperage": 3500]
    controller.update(Reading(data: sample))
    let title = controller.item!.button!.attributedTitle
    precondition(title.string == "42W" && controller.timer?.isValid == true)
    precondition(title.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor == .labelColor)
    precondition(controller.item?.length == ceil(title.size().width) + 1)
    precondition(controller.item?.autosaveName == Position.name)
    let menu = controller.item!.menu!
    controller.menuNeedsUpdate(menu)
    precondition(!menu.autoenablesItems && menu.items.filter { $0.action != nil }.count == 2)
    precondition(menu.items.first?.isEnabled == true && menu.items.first?.action == nil)
    var fallback = sample
    fallback["PowerTelemetryData"] = ["BatteryPower": 32500]
    fallback["BatteryData"] = ["BatteryPower": 31000]
    precondition(Reading(data: fallback).watts == 42)
    for current: Int? in [0, -10, nil] {
        fallback["InstantAmperage"] = current
        precondition(Reading(data: fallback).watts == 32.5)
    }
    fallback["PowerTelemetryData"] = ["BatteryPower": 0]
    precondition(Reading(data: fallback).watts == 31)
    fallback["BatteryData"] = ["BatteryPower": -5]
    precondition(Reading(data: fallback).title == "— W")
    for state: Properties in [[:], ["IsCharging": false], ["IsCharging": true, "FullyCharged": true]] {
        controller.update(Reading(data: sample))
        precondition(controller.item?.button?.attributedTitle.string == "42W")
        controller.update(Reading(data: state))
        precondition(controller.item == nil && controller.timer == nil)
    }
    let live = Reading(data: readBattery())
    controller.refresh()
    print("模拟测试通过", live.number("Voltage") ?? 0, "mV", live.number("InstantAmperage") ?? 0,
          "mA", live.lines, "菜单栏", controller.item?.button?.attributedTitle.string ?? "隐藏")
    exit(0)
}
app.delegate = controller
app.run()
