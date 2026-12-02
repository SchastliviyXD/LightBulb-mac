import Foundation

/// A screen color configuration: color temperature in Kelvin + brightness (0...1).
struct ColorConfig: Equatable {
    var temperature: Double
    var brightness: Double

    static let neutral = ColorConfig(temperature: 6600, brightness: 1.0)

    func interpolated(to other: ColorConfig, _ t: Double) -> ColorConfig {
        let t = min(max(t, 0), 1)
        return ColorConfig(
            temperature: temperature + (other.temperature - temperature) * t,
            brightness: brightness + (other.brightness - brightness) * t
        )
    }

    func isClose(to other: ColorConfig) -> Bool {
        abs(temperature - other.temperature) < 1 && abs(brightness - other.brightness) < 0.001
    }
}

/// Converts a color temperature to per-channel multipliers (0...1).
/// Tanner Helland's approximation — the same one LightBulb (Windows) uses.
func channelMultipliers(forTemperature kelvin: Double) -> (r: Double, g: Double, b: Double) {
    let t = kelvin / 100.0
    func clamp(_ v: Double) -> Double { min(max(v, 0), 1) }

    let r: Double = t <= 66 ? 1 : clamp(329.698727446 * pow(t - 60, -0.1332047592) / 255)
    let g: Double = t <= 66
        ? clamp((99.4708025861 * log(t) - 161.1195681661) / 255)
        : clamp(288.1221695283 * pow(t - 60, -0.0755148492) / 255)
    let b: Double
    if t >= 66 { b = 1 }
    else if t <= 19 { b = 0 }
    else { b = clamp((138.5177312231 * log(t - 10) - 305.0447927307) / 255) }
    return (r, g, b)
}

/// Smooth easing so transitions don't start/stop abruptly.
func smoothstep(_ x: Double) -> Double {
    let x = min(max(x, 0), 1)
    return x * x * (3 - 2 * x)
}
