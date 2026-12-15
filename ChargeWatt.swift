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
    var externalPower: Bool { data["ExternalConnected"] as? Bool == true }
    var charging: Bool {
        data["IsCharging"] as? Bool == true && externalPower
            && data["BatteryInstalled"] as? Bool != false && data["FullyCharged"] as? Bool != true
    }
    var fullyCharged: Bool { data["FullyCharged"] as? Bool == true }
    func number(_ key: String) -> Int? { (data[key] as? NSNumber).map { Int($0.int32Value) } }
    var batteryWatts: Double? {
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
    var inputWatts: Double? {
        guard externalPower else { return nil }
        if let telemetry = data["PowerTelemetryData"] as? Properties,
           let mw = telemetry["SystemPowerIn"] as? Int, (0...500000).contains(mw) {
            return Double(mw) / 1000
        }
        if let telemetry = data["PowerTelemetryData"] as? Properties,
           let load = telemetry["SystemLoad"] as? Int, (0...500000).contains(load) {
            return Double(load) / 1000 + (charging ? (batteryWatts ?? 0) : 0)
        }
        return nil
    }
    var title: String {
        guard externalPower else { return "" }
        guard let w = inputWatts else { return "— W" }
        if w < 0.05 { return "0W" }
        return w < 1 ? String(format: "%.1fW", w) : String(format: "%.0fW", w)
    }
    static func formatWatts(_ watts: Double?) -> String {
        guard let watts else { return "—" }
        return watts < 0.05 ? "0.0 W" : String(format: "%.1f W", watts)
    }
    func lines(peak: Double? = nil) -> [String] {
        guard externalPower else { return [] }
        var result = [
            "充电器输入  " + Self.formatWatts(inputWatts),
            "本次最高输入  " + Self.formatWatts(peak)
        ]
        if let current = number("CurrentCapacity"), let max = number("MaxCapacity"),
           max > 0, (0...max).contains(current) {
            let state = charging ? "充电中" : (fullyCharged ? "已充满" : "未充电")
            result.append("电量  \(current * 100 / max)% · \(state)")
        }
        if charging {
            if let battery = batteryWatts {
                result.append("电池充入  " + Self.formatWatts(battery))
            }
            if let minutes = number("AvgTimeToFull") ?? number("TimeRemaining"), (1...1440).contains(minutes) {
                result.append("约 \(minutes) 分钟充满")
            }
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

enum Appearance {
    static let showPlugIcon = "ShowPlugIcon"
}

enum Session {
    static let active = "SessionActive"
    static let peakWatts = "SessionPeakWatts"
}

final class Controller: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let defaults: UserDefaults
    var preview: Int?
    var previewCharging = false
    var previewPeak: Int?
    var item: NSStatusItem?
    var timer: Timer?
    var source: CFRunLoopSource?
    var shown: Reading?
    var sessionActive = false
    var sessionPeak: Double?
    var restoredSession = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        super.init()
    }

    var showPlugIcon: Bool { defaults.bool(forKey: Appearance.showPlugIcon) }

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
                data["ExternalConnected"] = true
                data["BatteryInstalled"] = true
                data["IsCharging"] = previewCharging
                data["FullyCharged"] = false
                data["CurrentCapacity"] = 90
                data["MaxCapacity"] = 100
                if previewCharging {
                    data["Voltage"] = 12000
                    data["InstantAmperage"] = 3500
                    data["AvgTimeToFull"] = 60
                }
                data["PowerTelemetryData"] = ["SystemPowerIn": preview * 1000]
            }
        }
        return Reading(data: data)
    }
    func refresh() { update(currentReading()) }
    func plugImage() -> NSImage? {
        guard showPlugIcon else { return nil }
        let configuration = NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        let image = NSImage(systemSymbolName: "powerplug.portrait.fill", accessibilityDescription: "充电器输入")?
            .withSymbolConfiguration(configuration)
            ?? NSImage(systemSymbolName: "powerplug.fill", accessibilityDescription: "充电器输入")?
                .withSymbolConfiguration(configuration)
        image?.isTemplate = true
        return image
    }
    func restoreSessionIfNeeded() {
        guard !restoredSession else { return }
        restoredSession = true
        guard preview == nil else { return }
        sessionActive = defaults.bool(forKey: Session.active)
        sessionPeak = defaults.object(forKey: Session.peakWatts) as? Double
        if !sessionActive { sessionPeak = nil }
    }
    func persistSession() {
        guard preview == nil else { return }
        defaults.set(sessionActive, forKey: Session.active)
        if let sessionPeak {
            defaults.set(sessionPeak, forKey: Session.peakWatts)
        } else {
            defaults.removeObject(forKey: Session.peakWatts)
        }
    }
    func updateSession(_ reading: Reading) {
        restoreSessionIfNeeded()
        guard reading.externalPower else {
            let hadSession = sessionActive || sessionPeak != nil
                || defaults.bool(forKey: Session.active)
                || defaults.object(forKey: Session.peakWatts) != nil
            sessionActive = false
            sessionPeak = nil
            if hadSession { persistSession() }
            return
        }
        if !sessionActive {
            sessionActive = true
            sessionPeak = reading.inputWatts
            persistSession()
        } else if let watts = reading.inputWatts,
                  sessionPeak == nil || watts > sessionPeak! {
            sessionPeak = watts
            persistSession()
        }
        if let previewPeak, preview != nil {
            sessionPeak = max(sessionPeak ?? 0, Double(previewPeak))
        }
    }
    func update(_ reading: Reading, forceAppearance: Bool = false) {
        updateSession(reading)
        shown = reading
        guard reading.externalPower else {
            timer?.invalidate()
            timer = nil
            if let item {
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
            Position.seed(defaults)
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
        guard let item, let button = item.button else { return }
        let title = reading.title
        guard forceAppearance || button.attributedTitle.string != title else { return }
        // Keep the native button rendering path. Custom subviews trigger continuous snapshots.
        let text = NSAttributedString(string: title, attributes: [
            .foregroundColor: NSColor.labelColor,
            .font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        ])
        let image = plugImage()
        // The native status-item cell reserves a square for the symbol and one point of cell inset.
        let imageWidth = image.map { max($0.size.width, $0.size.height) } ?? 0
        let width = ceil(imageWidth + text.size().width) + (image == nil ? 0 : 1)
        if item.length != width { item.length = width }
        button.image = image
        button.imagePosition = .imageLeading
        button.imageHugsTitle = true
        button.attributedTitle = text
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let reading = shown ?? currentReading()
        for line in reading.lines(peak: sessionPeak) {
            menu.addItem(withTitle: line, action: nil, keyEquivalent: "").isEnabled = true
        }
        menu.addItem(.separator())
        let icon = menu.addItem(withTitle: "显示插头图标", action: #selector(togglePlugIcon), keyEquivalent: "")
        icon.isEnabled = preview == nil
        icon.target = self
        icon.state = showPlugIcon ? .on : .off
        let login = menu.addItem(withTitle: "登录时启动（下次登录生效）", action: #selector(toggle), keyEquivalent: "")
        login.isEnabled = preview == nil
        login.target = self
        login.state = Login.enabled ? .on : .off
        menu.addItem(withTitle: "退出 ChargeWatt", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc func togglePlugIcon() {
        guard preview == nil else { return }
        defaults.set(!showPlugIcon, forKey: Appearance.showPlugIcon)
        update(shown ?? currentReading(), forceAppearance: true)
    }

    @objc func toggle() {
        guard preview == nil else { return }
        do { try Login.set(!Login.enabled) }
        catch { NSAlert(error: error).runModal() }
    }
}

let args = CommandLine.arguments
var controller = Controller()
if let index = args.firstIndex(of: "--preview") {
    guard args.indices.contains(index + 1) else { exit(2) }
    let value = args[index + 1]
    guard let watts = value == "live" ? -1 : Int(value), (0...300).contains(watts) || value == "live"
        else { exit(2) }
    controller.preview = watts
    controller.previewCharging = args.contains("--preview-charging")
}
if let peakIndex = args.firstIndex(of: "--preview-peak") {
    guard args.indices.contains(peakIndex + 1),
          let peak = Int(args[peakIndex + 1]), (0...300).contains(peak) else { exit(2) }
    controller.previewPeak = peak
}
if CommandLine.arguments.contains("--login-on") { try Login.set(true); exit(0) }
else if CommandLine.arguments.contains("--login-off") { try Login.set(false); exit(0) }
let app = NSApplication.shared
if CommandLine.arguments.contains("--check") {
    let suite = "ChargeWatt.Check." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    controller = Controller(defaults: defaults)
    Position.seed(defaults)
    precondition(defaults.float(forKey: Position.key) == 180)
    defaults.set(375, forKey: Position.key)
    Position.seed(defaults)
    precondition(defaults.integer(forKey: Position.key) == 375)
    let idle: Properties = [
        "ExternalConnected": true, "BatteryInstalled": true,
        "IsCharging": false, "FullyCharged": false,
        "CurrentCapacity": 90, "MaxCapacity": 100,
        "PowerTelemetryData": ["SystemPowerIn": 13400]
    ]
    controller.update(Reading(data: idle))
    precondition(controller.sessionActive && controller.sessionPeak == 13.4)
    let title = controller.item!.button!.attributedTitle
    precondition(title.string == "13W" && controller.timer?.isValid == true)
    precondition(title.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor == .labelColor)
    let button = controller.item!.button!
    precondition(button.image == nil)
    precondition(controller.item?.length == ceil(title.size().width))
    precondition(controller.item?.autosaveName == Position.name)
    let menu = controller.item!.menu!
    controller.menuNeedsUpdate(menu)
    precondition(menu.items.first?.title == "充电器输入  13.4 W")
    precondition(menu.items.contains { $0.title == "本次最高输入  13.4 W" })
    precondition(menu.items.contains { $0.title == "电量  90% · 未充电" })
    precondition(!menu.items.contains { $0.title.hasPrefix("电池充入") })
    precondition(!menu.autoenablesItems && menu.items.filter { $0.action != nil }.count == 3)
    precondition(menu.items.first?.isEnabled == true && menu.items.first?.action == nil)
    precondition(menu.items.first { $0.title == "显示插头图标" }?.state == .off)

    controller.togglePlugIcon()
    let image = button.image!
    precondition(image.isTemplate)
    precondition(button.imagePosition == .imageLeading)
    precondition(button.imageHugsTitle)
    precondition(button.attributedTitle.string == "13W")
    precondition(controller.item?.length == ceil(max(image.size.width, image.size.height) + title.size().width) + 1)
    controller.menuNeedsUpdate(menu)
    precondition(menu.items.first { $0.title == "显示插头图标" }?.state == .on)

    controller.togglePlugIcon()
    precondition(button.image == nil)
    precondition(controller.item?.length == ceil(title.size().width))
    controller.menuNeedsUpdate(menu)
    precondition(menu.items.first { $0.title == "显示插头图标" }?.state == .off)
    controller.preview = 42
    controller.menuNeedsUpdate(menu)
    precondition(menu.items.first { $0.title == "显示插头图标" }?.isEnabled == false)
    controller.preview = nil

    var charging = idle
    charging["IsCharging"] = true
    charging["Voltage"] = 12000
    charging["InstantAmperage"] = 3500
    charging["AvgTimeToFull"] = 60
    charging["PowerTelemetryData"] = ["SystemPowerIn": 55000]
    precondition(Reading(data: charging).batteryWatts == 42)
    precondition(Reading(data: charging).inputWatts == 55)
    controller.update(Reading(data: charging))
    precondition(controller.item?.button?.attributedTitle.string == "55W")
    precondition(controller.sessionPeak == 55)
    controller.menuNeedsUpdate(menu)
    precondition(menu.items.first?.title == "充电器输入  55.0 W")
    precondition(menu.items.contains { $0.title == "本次最高输入  55.0 W" })
    precondition(menu.items.contains { $0.title == "电池充入  42.0 W" })
    precondition(menu.items.contains { $0.title == "约 60 分钟充满" })

    var full = idle
    full["FullyCharged"] = true
    full["PowerTelemetryData"] = ["SystemPowerIn": 8000]
    controller.update(Reading(data: full))
    precondition(controller.item?.button?.attributedTitle.string == "8W")
    precondition(controller.sessionPeak == 55)
    controller.menuNeedsUpdate(menu)
    precondition(menu.items.first?.title == "充电器输入  8.0 W")
    precondition(menu.items.contains { $0.title == "本次最高输入  55.0 W" })
    precondition(menu.items.contains { $0.title == "电量  90% · 已充满" })
    precondition(!menu.items.contains { $0.title.hasPrefix("电池充入") })

    // Simulate an app restart while external power remains connected.
    controller.timer?.invalidate()
    if let item = controller.item { NSStatusBar.system.removeStatusItem(item) }
    controller = Controller(defaults: defaults)
    controller.update(Reading(data: full))
    precondition(controller.sessionActive && controller.sessionPeak == 55)
    let restartedMenu = controller.item!.menu!
    controller.menuNeedsUpdate(restartedMenu)
    precondition(restartedMenu.items.contains { $0.title == "本次最高输入  55.0 W" })

    let inputFallback: [String: Any] = [
        "ExternalConnected": true, "IsCharging": true, "BatteryInstalled": true,
        "Voltage": 12000, "InstantAmperage": 3500,
        "PowerTelemetryData": ["SystemLoad": 13000]
    ]
    precondition(Reading(data: inputFallback).inputWatts == 55)
    controller.update(Reading(data: inputFallback))
    precondition(controller.sessionPeak == 55)
    var higherFallback = inputFallback
    higherFallback["PowerTelemetryData"] = ["SystemLoad": 18000]
    precondition(Reading(data: higherFallback).inputWatts == 60)
    controller.update(Reading(data: higherFallback))
    precondition(controller.sessionPeak == 60)
    var idleFallback = inputFallback
    idleFallback["IsCharging"] = false
    idleFallback["Voltage"] = 12000
    idleFallback["InstantAmperage"] = 3500
    precondition(Reading(data: idleFallback).inputWatts == 13)
    idleFallback["PowerTelemetryData"] = ["SystemPowerIn": -1, "SystemLoad": 9000]
    precondition(Reading(data: idleFallback).inputWatts == 9)
    precondition(Reading(data: idleFallback).title == "9W")
    var batteryFallback = inputFallback
    batteryFallback["PowerTelemetryData"] = ["BatteryPower": 32500]
    batteryFallback["BatteryData"] = ["BatteryPower": 31000]
    batteryFallback["InstantAmperage"] = 0
    precondition(Reading(data: batteryFallback).batteryWatts == 32.5)
    batteryFallback["PowerTelemetryData"] = ["BatteryPower": 0]
    precondition(Reading(data: batteryFallback).batteryWatts == 31)
    batteryFallback["BatteryData"] = ["BatteryPower": -5]
    precondition(Reading(data: batteryFallback).batteryWatts == nil)
    precondition(Reading(data: ["ExternalConnected": true]).title == "— W")
    precondition(Reading.formatWatts(nil) == "—")
    precondition(Reading.formatWatts(0.02) == "0.0 W")
    var tiny = idle
    tiny["PowerTelemetryData"] = ["SystemPowerIn": 20]
    precondition(Reading(data: tiny).title == "0W")
    var tinyCharging = charging
    tinyCharging["Voltage"] = 1000
    tinyCharging["InstantAmperage"] = 1
    tinyCharging["PowerTelemetryData"] = ["SystemPowerIn": 20]
    let tinyLines = Reading(data: tinyCharging).lines(peak: 0.02)
    precondition(tinyLines.contains { $0 == "充电器输入  0.0 W" })
    precondition(tinyLines.contains { $0 == "本次最高输入  0.0 W" })
    precondition(tinyLines.contains { $0 == "电池充入  0.0 W" })

    controller.update(Reading(data: [:]))
    precondition(!controller.sessionActive && controller.sessionPeak == nil)
    precondition(!defaults.bool(forKey: Session.active))
    precondition(defaults.object(forKey: Session.peakWatts) == nil)
    controller.update(Reading(data: ["ExternalConnected": true]))
    precondition(controller.sessionActive && controller.sessionPeak == nil)
    let noInputMenu = controller.item!.menu!
    controller.menuNeedsUpdate(noInputMenu)
    precondition(noInputMenu.items.contains { $0.title == "本次最高输入  —" })

    controller.update(Reading(data: [:]))
    var nine = idle
    nine["PowerTelemetryData"] = ["SystemPowerIn": 9000]
    controller.update(Reading(data: nine))
    precondition(controller.sessionPeak == 9)
    precondition(defaults.object(forKey: Session.peakWatts) as? Double == 9)

    for state: Properties in [[:], ["ExternalConnected": false],
                              ["ExternalConnected": false, "IsCharging": true]] {
        controller.update(Reading(data: idle))
        precondition(controller.item?.button?.attributedTitle.string == "13W")
        controller.update(Reading(data: state))
        precondition(controller.item == nil && controller.timer == nil)
    }

    let previewSuite = "ChargeWatt.PreviewCheck." + UUID().uuidString
    let previewDefaults = UserDefaults(suiteName: previewSuite)!
    let previewController = Controller(defaults: previewDefaults)
    previewController.preview = 42
    previewController.update(previewController.currentReading())
    precondition(previewController.sessionPeak == 42)
    previewController.previewPeak = 55
    previewController.update(previewController.currentReading())
    precondition(previewController.sessionPeak == 55)
    precondition(previewDefaults.object(forKey: Session.active) == nil)
    precondition(previewDefaults.object(forKey: Session.peakWatts) == nil)
    previewController.timer?.invalidate()
    if let item = previewController.item { NSStatusBar.system.removeStatusItem(item) }
    previewDefaults.removePersistentDomain(forName: previewSuite)

    let live = Reading(data: readBattery())
    controller.refresh()
    print("模拟测试通过", live.title, live.lines(peak: controller.sessionPeak),
          "菜单栏", controller.item?.button?.attributedTitle.string ?? "隐藏")
    defaults.removePersistentDomain(forName: suite)
    exit(0)
}
app.delegate = controller
app.run()
