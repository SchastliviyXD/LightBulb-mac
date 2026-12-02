import Foundation
import ServiceManagement

/// All user settings, persisted in UserDefaults.
final class AppSettings: ObservableObject {
    private let d = UserDefaults.standard

    @Published var isEnabled: Bool { didSet { d.set(isEnabled, forKey: "isEnabled") } }
    @Published var dayTemperature: Double { didSet { d.set(dayTemperature, forKey: "dayTemperature") } }
    @Published var nightTemperature: Double { didSet { d.set(nightTemperature, forKey: "nightTemperature") } }
    @Published var dayBrightness: Double { didSet { d.set(dayBrightness, forKey: "dayBrightness") } }
    @Published var nightBrightness: Double { didSet { d.set(nightBrightness, forKey: "nightBrightness") } }
    /// Transition length in minutes.
    @Published var transitionMinutes: Double { didSet { d.set(transitionMinutes, forKey: "transitionMinutes") } }
    /// 0 = transition starts at sunrise/sunset, 1 = transition ends at sunrise/sunset.
    @Published var transitionOffset: Double { didSet { d.set(transitionOffset, forKey: "transitionOffset") } }
    @Published var useLocation: Bool { didSet { d.set(useLocation, forKey: "useLocation") } }
    @Published var latitude: Double { didSet { d.set(latitude, forKey: "latitude") } }
    @Published var longitude: Double { didSet { d.set(longitude, forKey: "longitude") } }
    /// Minutes since midnight.
    @Published var sunriseMinutes: Int { didSet { d.set(sunriseMinutes, forKey: "sunriseMinutes") } }
    @Published var sunsetMinutes: Int { didSet { d.set(sunsetMinutes, forKey: "sunsetMinutes") } }
    @Published var pauseWhenFullscreen: Bool { didSet { d.set(pauseWhenFullscreen, forKey: "pauseWhenFullscreen") } }

    static let defaults: [String: Any] = [
        "isEnabled": true,
        "dayTemperature": 6600.0,
        "nightTemperature": 3900.0,
        "dayBrightness": 1.0,
        "nightBrightness": 1.0,
        "transitionMinutes": 90.0,
        "transitionOffset": 0.0,
        "useLocation": false,
        "latitude": 0.0,
        "longitude": 0.0,
        "sunriseMinutes": 7 * 60,
        "sunsetMinutes": 18 * 60,
        "pauseWhenFullscreen": false,
    ]

    init() {
        d.register(defaults: Self.defaults)
        isEnabled = d.bool(forKey: "isEnabled")
        dayTemperature = d.double(forKey: "dayTemperature")
        nightTemperature = d.double(forKey: "nightTemperature")
        dayBrightness = d.double(forKey: "dayBrightness")
        nightBrightness = d.double(forKey: "nightBrightness")
        transitionMinutes = d.double(forKey: "transitionMinutes")
        transitionOffset = d.double(forKey: "transitionOffset")
        useLocation = d.bool(forKey: "useLocation")
        latitude = d.double(forKey: "latitude")
        longitude = d.double(forKey: "longitude")
        sunriseMinutes = d.integer(forKey: "sunriseMinutes")
        sunsetMinutes = d.integer(forKey: "sunsetMinutes")
        pauseWhenFullscreen = d.bool(forKey: "pauseWhenFullscreen")
    }

    var dayConfig: ColorConfig { ColorConfig(temperature: dayTemperature, brightness: dayBrightness) }
    var nightConfig: ColorConfig { ColorConfig(temperature: nightTemperature, brightness: nightBrightness) }

    func resetToDefaults() {
        let s = Self.defaults
        dayTemperature = s["dayTemperature"] as! Double
        nightTemperature = s["nightTemperature"] as! Double
        dayBrightness = s["dayBrightness"] as! Double
        nightBrightness = s["nightBrightness"] as! Double
        transitionMinutes = s["transitionMinutes"] as! Double
        transitionOffset = s["transitionOffset"] as! Double
        pauseWhenFullscreen = s["pauseWhenFullscreen"] as! Bool
    }

    // MARK: Launch at login (macOS 13+ SMAppService)

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send()
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                NSLog("LightBulb: launch-at-login change failed: \(error)")
            }
        }
    }
}
