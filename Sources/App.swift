import AppKit
import SwiftUI

@main
struct LightBulbApp: App {
    @StateObject private var settings: AppSettings
    @StateObject private var engine: Engine

    init() {
        let s = AppSettings()
        _settings = StateObject(wrappedValue: s)
        _engine = StateObject(wrappedValue: Engine(settings: s))
    }

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .environmentObject(settings)
                .environmentObject(engine)
        } label: {
            Image(systemName: engine.isActive ? "lightbulb.fill" : "lightbulb")
        }
        .menuBarExtraStyle(.window)

        Window("LightBulb Settings", id: "settings") {
            SettingsView()
                .environmentObject(settings)
                .environmentObject(engine)
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)
    }
}

// MARK: - Helpers

func swatchColor(for c: ColorConfig) -> Color {
    let m = channelMultipliers(forTemperature: c.temperature)
    return Color(red: m.r * c.brightness, green: m.g * c.brightness, blue: m.b * c.brightness)
}

let shortTime: DateFormatter = {
    let f = DateFormatter()
    f.timeStyle = .short
    f.dateStyle = .none
    return f
}()

// MARK: - Menu bar popover

struct MenuView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var engine: Engine
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Circle()
                    .fill(swatchColor(for: engine.applied))
                    .overlay(Circle().stroke(.secondary.opacity(0.4), lineWidth: 1))
                    .frame(width: 26, height: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text("LightBulb").font(.headline)
                    Text(statusLine).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: $settings.isEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .help("Toggle LightBulb (\(HotKey.display))")
            }

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                GridRow {
                    Text("Temperature").foregroundStyle(.secondary)
                    Text(verbatim: "\(Int(engine.applied.temperature.rounded())) K").monospacedDigit()
                }
                GridRow {
                    Text("Brightness").foregroundStyle(.secondary)
                    Text("\(Int((engine.applied.brightness * 100).rounded()))%").monospacedDigit()
                }
                if let rise = engine.schedule.sunrise, let set = engine.schedule.sunset {
                    GridRow {
                        Text("Sunrise · Sunset").foregroundStyle(.secondary)
                        Text("\(shortTime.string(from: rise)) · \(shortTime.string(from: set))").monospacedDigit()
                    }
                }
            }
            .font(.callout)

            if let next = engine.schedule.nextLabel, engine.isActive {
                Text(next).font(.caption).foregroundStyle(.secondary)
            }

            if let until = engine.pausedUntil {
                HStack {
                    Label("Paused until \(shortTime.string(from: until))", systemImage: "pause.circle")
                        .font(.callout)
                    Spacer()
                    Button("Resume") { engine.resume() }
                }
            } else if settings.isEnabled {
                Menu("Disable temporarily") {
                    Button("For 15 minutes") { engine.pause(for: 15 * 60) }
                    Button("For 1 hour") { engine.pause(for: 3600) }
                    Button("For 3 hours") { engine.pause(for: 3 * 3600) }
                    Button("Until tomorrow morning") { engine.pause(for: untilMorning()) }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            Divider()

            HStack {
                Button("Settings…") {
                    openWindow(id: "settings")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 300)
    }

    private var statusLine: String {
        if !settings.isEnabled { return "Disabled" }
        if engine.isPaused { return "Paused" }
        if engine.fullscreenPaused { return "Paused — full-screen app" }
        return engine.schedule.phase
    }

    private func untilMorning() -> TimeInterval {
        let cal = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date()))!
        let target: Date
        if case let .normal(rise, _) = Schedule.dayKind(for: tomorrow, settings: settings) {
            target = rise
        } else {
            target = tomorrow.addingTimeInterval(7 * 3600)
        }
        return max(target.timeIntervalSinceNow, 60)
    }
}
