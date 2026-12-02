import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var engine: Engine
    @StateObject private var location = LocationFetcher()

    var body: some View {
        Form {
            Section("Color") {
                PreviewSlider(title: "Day temperature", value: $settings.dayTemperature,
                              range: 2500...6600, step: 50, format: { "\(Int($0)) K" },
                              preview: { ColorConfig(temperature: $0, brightness: settings.dayBrightness) })
                PreviewSlider(title: "Night temperature", value: $settings.nightTemperature,
                              range: 1900...6600, step: 50, format: { "\(Int($0)) K" },
                              preview: { ColorConfig(temperature: $0, brightness: settings.nightBrightness) })
                PreviewSlider(title: "Day brightness", value: $settings.dayBrightness,
                              range: 0.3...1, step: 0.01, format: { "\(Int(($0 * 100).rounded()))%" },
                              preview: { ColorConfig(temperature: settings.dayTemperature, brightness: $0) })
                PreviewSlider(title: "Night brightness", value: $settings.nightBrightness,
                              range: 0.3...1, step: 0.01, format: { "\(Int(($0 * 100).rounded()))%" },
                              preview: { ColorConfig(temperature: settings.nightTemperature, brightness: $0) })
                Text("Drag a slider to preview it on screen.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Schedule") {
                Picker("Sunrise & sunset", selection: $settings.useLocation) {
                    Text("Set manually").tag(false)
                    Text("From location").tag(true)
                }
                .pickerStyle(.segmented)

                if settings.useLocation {
                    HStack {
                        TextField("Latitude", value: $settings.latitude, format: .number.precision(.fractionLength(0...4)))
                        TextField("Longitude", value: $settings.longitude, format: .number.precision(.fractionLength(0...4)))
                        Button(location.busy ? "Locating…" : "Use my location") { location.request() }
                            .disabled(location.busy)
                    }
                    if let msg = location.message {
                        Text(msg).font(.caption).foregroundStyle(.red)
                    }
                    if let rise = engine.schedule.sunrise, let set = engine.schedule.sunset {
                        LabeledContent("Today") {
                            Text("Sunrise \(shortTime.string(from: rise)) · Sunset \(shortTime.string(from: set))")
                                .monospacedDigit()
                        }
                    } else {
                        LabeledContent("Today") { Text(engine.schedule.phase) }
                    }
                } else {
                    DatePicker("Sunrise", selection: timeBinding(\.sunriseMinutes), displayedComponents: .hourAndMinute)
                    DatePicker("Sunset", selection: timeBinding(\.sunsetMinutes), displayedComponents: .hourAndMinute)
                }

                LabeledSlider(title: "Transition duration", value: $settings.transitionMinutes,
                              range: 0...180, step: 5, format: { "\(Int($0)) min" })
                LabeledSlider(title: "Transition offset", value: $settings.transitionOffset,
                              range: 0...1, step: 0.05,
                              format: { $0 == 0 ? "starts at sunset" : $0 == 1 ? "ends at sunset" : "\(Int(($0 * 100).rounded()))% before" })
            }

            Section("General") {
                Toggle("Launch at login", isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.launchAtLogin = $0 }))
                Toggle("Pause while a full-screen app is in front", isOn: $settings.pauseWhenFullscreen)
                LabeledContent("Toggle shortcut") { Text(HotKey.display).monospaced() }
                HStack {
                    Spacer()
                    Button("Reset to defaults") { settings.resetToDefaults() }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            location.onLocation = { c in
                settings.latitude = (c.latitude * 10000).rounded() / 10000
                settings.longitude = (c.longitude * 10000).rounded() / 10000
            }
        }
        .onDisappear { engine.preview = nil }
    }

    private func timeBinding(_ key: ReferenceWritableKeyPath<AppSettings, Int>) -> Binding<Date> {
        Binding(
            get: {
                let m = settings[keyPath: key]
                return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date())!
            },
            set: { d in
                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                settings[keyPath: key] = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            })
    }
}

struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: (Double) -> String
    var onEditing: (Bool) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(verbatim: format(value)).foregroundStyle(.secondary).monospacedDigit()
            }
            Slider(value: $value, in: range, step: step, onEditingChanged: onEditing)
        }
    }
}

/// A slider that previews its value on the screen while being dragged.
struct PreviewSlider: View {
    @EnvironmentObject var engine: Engine
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: (Double) -> String
    let preview: (Double) -> ColorConfig
    @State private var editing = false

    var body: some View {
        LabeledSlider(title: title, value: $value, range: range, step: step, format: format) { e in
            editing = e
            engine.preview = e ? preview(value) : nil
        }
        .onChange(of: value) { _, v in
            if editing { engine.preview = preview(v) }
        }
    }
}
