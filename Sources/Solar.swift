import Foundation

enum DayKind {
    case normal(sunrise: Date, sunset: Date)
    case polarDay
    case polarNight
}

/// Sunrise/sunset calculation (NOAA "Almanac for Computers" algorithm), accurate to ~1–2 minutes.
enum Solar {
    private static func sin(deg: Double) -> Double { Foundation.sin(deg * .pi / 180) }
    private static func cos(deg: Double) -> Double { Foundation.cos(deg * .pi / 180) }
    private static func tan(deg: Double) -> Double { Foundation.tan(deg * .pi / 180) }
    private static func norm(_ v: Double, _ m: Double) -> Double { let r = v.truncatingRemainder(dividingBy: m); return r < 0 ? r + m : r }

    private enum Event { case hoursUTC(Double), neverRises, neverSets }

    private static func event(dayOfYear n: Int, latitude: Double, longitude: Double, rising: Bool) -> Event {
        let zenith = 90.833
        let lngHour = longitude / 15
        let t = Double(n) + ((rising ? 6 : 18) - lngHour) / 24
        let m = 0.9856 * t - 3.289
        let l = norm(m + 1.916 * sin(deg: m) + 0.020 * sin(deg: 2 * m) + 282.634, 360)
        var ra = norm(atan(0.91764 * tan(deg: l)) * 180 / .pi, 360)
        ra += floor(l / 90) * 90 - floor(ra / 90) * 90
        ra /= 15
        let sinDec = 0.39782 * sin(deg: l)
        let cosDec = Foundation.cos(asin(sinDec))
        let cosH = (cos(deg: zenith) - sinDec * sin(deg: latitude)) / (cosDec * cos(deg: latitude))
        if cosH > 1 { return .neverRises }
        if cosH < -1 { return .neverSets }
        let hDeg = acos(cosH) * 180 / .pi
        let h = (rising ? 360 - hDeg : hDeg) / 15
        let localT = h + ra - 0.06571 * t - 6.622
        return .hoursUTC(norm(localT - lngHour, 24))
    }

    static func day(_ day: Date, latitude: Double, longitude: Double) -> DayKind {
        let cal = Calendar.current
        let start = cal.startOfDay(for: day)
        let n = cal.ordinality(of: .day, in: .year, for: start) ?? 1

        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let comps = cal.dateComponents([.year, .month, .day], from: start)
        let utcMidnight = utc.date(from: comps)!

        func toDate(_ hours: Double, anchorHour: Double) -> Date {
            var d = utcMidnight.addingTimeInterval(hours * 3600)
            let anchor = start.addingTimeInterval(anchorHour * 3600)
            while d.timeIntervalSince(anchor) > 12 * 3600 { d.addTimeInterval(-86400) }
            while anchor.timeIntervalSince(d) > 12 * 3600 { d.addTimeInterval(86400) }
            return d
        }

        let rise = event(dayOfYear: n, latitude: latitude, longitude: longitude, rising: true)
        let set = event(dayOfYear: n, latitude: latitude, longitude: longitude, rising: false)
        switch (rise, set) {
        case let (.hoursUTC(r), .hoursUTC(s)):
            let sunrise = toDate(r, anchorHour: 6)
            var sunset = toDate(s, anchorHour: 18)
            if sunset <= sunrise { sunset.addTimeInterval(86400) }
            return .normal(sunrise: sunrise, sunset: sunset)
        case (.neverSets, _), (_, .neverSets):
            return .polarDay
        default:
            return .polarNight
        }
    }
}
