import AppKit
import Carbon
import Combine
import CoreGraphics
import CoreLocation

// MARK: - Gamma control

/// Applies color temperature/brightness by scaling each display's gamma table.
/// Scales the display's *original* (ColorSync-calibrated) table, so profiles are preserved.
final class GammaController {
    private struct Table { var r: [CGGammaValue]; var g: [CGGammaValue]; var b: [CGGammaValue] }
    private var originals: [CGDirectDisplayID: Table] = [:]

    private func activeDisplays() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
        return Array(ids.prefix(Int(count)))
    }

    private func readTable(_ id: CGDirectDisplayID) -> Table {
        let cap = CGDisplayGammaTableCapacity(id)
        if cap > 0 {
            var r = [CGGammaValue](repeating: 0, count: Int(cap))
            var g = r, b = r
            var n: UInt32 = 0
            if CGGetDisplayTransferByTable(id, cap, &r, &g, &b, &n) == .success, n > 1 {
                let k = Int(n)
                return Table(r: Array(r.prefix(k)), g: Array(g.prefix(k)), b: Array(b.prefix(k)))
            }
        }
        let linear = (0..<256).map { CGGammaValue(Double($0) / 255) }
        return Table(r: linear, g: linear, b: linear)
    }

    /// Resets displays to their ColorSync profile and re-reads the untouched tables.
    func recaptureOriginals() {
        CGDisplayRestoreColorSyncSettings()
        originals = [:]
        for id in activeDisplays() { originals[id] = readTable(id) }
    }

    func apply(_ c: ColorConfig) {
        let m = channelMultipliers(forTemperature: c.temperature)
        let br = min(max(c.brightness, 0.1), 1)
        let (mr, mg, mb) = (Float(m.r * br), Float(m.g * br), Float(m.b * br))
        for id in activeDisplays() {
            if originals[id] == nil { originals[id] = readTable(id) }
            guard let o = originals[id] else { continue }
            let r = o.r.map { $0 * mr }, g = o.g.map { $0 * mg }, b = o.b.map { $0 * mb }
            CGSetDisplayTransferByTable(id, UInt32(r.count), r, g, b)
        }
    }

    func restore() { CGDisplayRestoreColorSyncSettings() }
}

// MARK: - Engine

final class Engine: ObservableObject {
    let settings: AppSettings
    private let gamma = GammaController()

    @Published private(set) var applied: ColorConfig = .neutral
    @Published private(set) var schedule: ScheduleState
    @Published private(set) var pausedUntil: Date?
    @Published private(set) var fullscreenPaused = false
    /// Set by the settings window while a slider is being dragged.
    @Published var preview: ColorConfig? { didSet { previewChanged() } }

    private var tickTimer: Timer?
    private var animTimer: Timer?
    private var lastForcedApply = Date.distantPast
    private var bag = Set<AnyCancellable>()
    private var hotKey: HotKey?

    init(settings: AppSettings) {
        self.settings = settings
        self.schedule = Schedule.compute(settings: settings)

        gamma.recaptureOriginals()

        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.tick() }
            .store(in: &bag)

        let nc = NotificationCenter.default
        nc.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            self?.displaysChanged()
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.displaysChanged()
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            self?.tick()
        }
        nc.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            self?.gamma.restore()
        }

        tickTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.tick() }
        hotKey = HotKey { [weak self] in self?.settings.isEnabled.toggle() }

        tick()
    }

    // MARK: State

    var isPaused: Bool { pausedUntil != nil }

    /// True when the screen is currently being tinted.
    var isActive: Bool { settings.isEnabled && !isPaused && !fullscreenPaused }

    var target: ColorConfig {
        if let p = preview { return p }
        return isActive ? schedule.config : .neutral
    }

    func pause(for interval: TimeInterval) {
        pausedUntil = Date().addingTimeInterval(interval)
        tick()
    }

    func resume() {
        pausedUntil = nil
        tick()
    }

    // MARK: Loop

    func tick() {
        if let p = pausedUntil, p <= Date() { pausedUntil = nil }
        schedule = Schedule.compute(settings: settings)
        let fs = settings.isEnabled && settings.pauseWhenFullscreen && frontmostAppIsFullscreen()
        if fs != fullscreenPaused { fullscreenPaused = fs }
        guard preview == nil else { return }
        moveTo(target)
    }

    private func displaysChanged() {
        animTimer?.invalidate()
        gamma.recaptureOriginals()
        gamma.apply(applied)
        tick()
    }

    private func previewChanged() {
        if let p = preview {
            animTimer?.invalidate()
            set(p)
        } else {
            tick()
        }
    }

    /// Moves to the target, animating big jumps (toggle/pause) and stepping small ones (schedule drift).
    private func moveTo(_ t: ColorConfig) {
        let forceDue = Date().timeIntervalSince(lastForcedApply) > 30
        if t.isClose(to: applied) && !forceDue { return }
        if animTimer?.isValid == true, !forceDue { return }
        let bigJump = abs(t.temperature - applied.temperature) > 150 || abs(t.brightness - applied.brightness) > 0.05
        if bigJump { animate(to: t) } else { set(t) }
    }

    private func set(_ c: ColorConfig) {
        gamma.apply(c)
        applied = c
        lastForcedApply = Date()
    }

    private func animate(to t: ColorConfig, duration: TimeInterval = 0.8) {
        animTimer?.invalidate()
        let from = applied
        let start = Date()
        animTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            let p = Date().timeIntervalSince(start) / duration
            self.set(from.interpolated(to: t, smoothstep(p)))
            if p >= 1 {
                timer.invalidate()
                self.tick()   // target may have moved during the animation
            }
        }
    }

    // MARK: Full-screen detection

    private func frontmostAppIsFullscreen() -> Bool {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.bundleIdentifier != Bundle.main.bundleIdentifier,
              app.bundleIdentifier != "com.apple.finder",
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        let screens = NSScreen.screens.map(\.frame.size)
        for w in list {
            guard (w[kCGWindowOwnerPID as String] as? pid_t) == app.processIdentifier,
                  (w[kCGWindowLayer as String] as? Int) == 0,
                  let b = w[kCGWindowBounds as String] as? [String: CGFloat],
                  let width = b["Width"], let height = b["Height"] else { continue }
            if screens.contains(where: { abs($0.width - width) < 1 && abs($0.height - height) < 1 }) { return true }
        }
        return false
    }
}

// MARK: - Global hotkey (⌃⌥⌘B toggles LightBulb)

final class HotKey {
    private static var action: (() -> Void)?
    private var ref: EventHotKeyRef?

    static let display = "⌃⌥⌘B"

    init(_ action: @escaping () -> Void) {
        HotKey.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { HotKey.action?() }
            return noErr
        }, 1, &spec, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x4C42_4C42), id: 1) // "LBLB"
        RegisterEventHotKey(UInt32(kVK_ANSI_B), UInt32(cmdKey | optionKey | controlKey), id,
                            GetApplicationEventTarget(), 0, &ref)
    }
}

// MARK: - Location (one-shot, only when the user clicks "Use my location")

final class LocationFetcher: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var message: String?
    @Published var busy = false
    var onLocation: ((CLLocationCoordinate2D) -> Void)?
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func request() {
        NSApp.activate(ignoringOtherApps: true)
        message = nil
        busy = true
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            busy = false
            message = "Location access is off. Enable it in System Settings › Privacy & Security › Location Services, or enter coordinates manually."
        default: manager.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        guard busy else { return }
        switch m.authorizationStatus {
        case .notDetermined: break
        case .denied, .restricted:
            busy = false
            message = "Location access denied. Enter coordinates manually."
        default: m.requestLocation()
        }
    }

    func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        busy = false
        if let c = locations.last?.coordinate { onLocation?(c) }
    }

    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        busy = false
        message = "Couldn't get location: \(error.localizedDescription)"
    }
}
