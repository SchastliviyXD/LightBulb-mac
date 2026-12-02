import Foundation

struct ScheduleState {
    var config: ColorConfig
    /// 1 = full day, 0 = full night.
    var dayFactor: Double
    var phase: String
    var nextLabel: String?
    var sunrise: Date?
    var sunset: Date?
}

enum Schedule {
    static func dayKind(for day: Date, settings s: AppSettings) -> DayKind {
        if s.useLocation {
            return Solar.day(day, latitude: s.latitude, longitude: s.longitude)
        }
        let cal = Calendar.current
        let start = cal.startOfDay(for: day)
        let rise = cal.date(bySettingHour: s.sunriseMinutes / 60, minute: s.sunriseMinutes % 60, second: 0, of: start)!
        var set = cal.date(bySettingHour: s.sunsetMinutes / 60, minute: s.sunsetMinutes % 60, second: 0, of: start)!
        if set <= rise { set = cal.date(byAdding: .day, value: 1, to: set)! }
        return .normal(sunrise: rise, sunset: set)
    }

    static func compute(now: Date = Date(), settings s: AppSettings) -> ScheduleState {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let fmt = DateFormatter()
        fmt.timeStyle = .short
        fmt.dateStyle = .none

        struct Event { let start: Date; let duration: TimeInterval; let toDay: Bool }
        var events: [Event] = []
        var todaySunrise: Date?
        var todaySunset: Date?

        for offset in -1...1 {
            let day = cal.date(byAdding: .day, value: offset, to: today)!
            switch dayKind(for: day, settings: s) {
            case let .normal(rise, set):
                if offset == 0 { todaySunrise = rise; todaySunset = set }
                let dayLen = set.timeIntervalSince(rise)
                let nightLen = max(86400 - dayLen, 0)
                let dur = max(0, min(s.transitionMinutes * 60, dayLen, nightLen))
                let lead = dur * s.transitionOffset
                events.append(Event(start: rise.addingTimeInterval(-lead), duration: dur, toDay: true))
                events.append(Event(start: set.addingTimeInterval(-lead), duration: dur, toDay: false))
            case .polarDay where offset == 0:
                return ScheduleState(config: s.dayConfig, dayFactor: 1, phase: "Polar day", nextLabel: nil)
            case .polarNight where offset == 0:
                return ScheduleState(config: s.nightConfig, dayFactor: 0, phase: "Polar night", nextLabel: nil)
            default:
                break
            }
        }
        events.sort { $0.start < $1.start }

        guard let idx = events.lastIndex(where: { $0.start <= now }) else {
            return ScheduleState(config: s.nightConfig, dayFactor: 0, phase: "Night", nextLabel: nil,
                                 sunrise: todaySunrise, sunset: todaySunset)
        }
        let e = events[idx]
        let end = e.start.addingTimeInterval(e.duration)
        let factor: Double
        let phase: String
        var next: String?

        if now < end, e.duration > 0 {
            let p = smoothstep(now.timeIntervalSince(e.start) / e.duration)
            factor = e.toDay ? p : 1 - p
            let pct = Int((now.timeIntervalSince(e.start) / e.duration * 100).rounded())
            phase = (e.toDay ? "Sunrise transition" : "Sunset transition") + " · \(pct)%"
            next = (e.toDay ? "Full day at " : "Full night at ") + fmt.string(from: end)
        } else {
            factor = e.toDay ? 1 : 0
            phase = e.toDay ? "Day" : "Night"
            if idx + 1 < events.count {
                next = (e.toDay ? "Sunset transition at " : "Sunrise transition at ")
                    + fmt.string(from: events[idx + 1].start)
            }
        }

        return ScheduleState(
            config: s.nightConfig.interpolated(to: s.dayConfig, factor),
            dayFactor: factor, phase: phase, nextLabel: next,
            sunrise: todaySunrise, sunset: todaySunset
        )
    }
}
