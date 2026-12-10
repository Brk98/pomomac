import ServiceManagement
import SwiftUI

// MARK: - Raíz

enum AppTab: String, CaseIterable {
    case timer, stats, settings
    var symbol: String {
        switch self {
        case .timer: return "timer"
        case .stats: return "chart.bar.fill"
        case .settings: return "gearshape"
        }
    }
}

struct RootView: View {
    @State private var tab: AppTab

    init(initialTab: AppTab = .timer) {
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                HStack(spacing: 5) {
                    Text("PomoMac").font(.system(size: 14, weight: .semibold))
                    Text("GRATIS")
                        .font(.system(size: 8, weight: .bold))
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(Capsule().fill(Phase.focus.accent.opacity(0.18)))
                        .foregroundStyle(Phase.focus.accent)
                }
                Spacer()
                HStack(spacing: 2) {
                    ForEach(AppTab.allCases, id: \.self) { t in
                        Button { tab = t } label: {
                            Image(systemName: t.symbol)
                                .font(.system(size: 12, weight: .medium))
                                .frame(width: 30, height: 22)
                                .background(
                                    RoundedRectangle(cornerRadius: 7)
                                        .fill(tab == t ? Color.primary.opacity(0.12) : .clear)
                                )
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(Capsule().fill(Color.primary.opacity(0.05)))
                Spacer()
                Button { NSApp.terminate(nil) } label: {
                    Image(systemName: "power").font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Salir de PomoMac")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            Group {
                switch tab {
                case .timer: TimerView()
                case .stats: StatsView()
                case .settings: SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(width: 340, height: 560)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// MARK: - Timer

struct TimerView: View {
    @EnvironmentObject var timer: PomodoroTimer
    @EnvironmentObject var store: SessionStore

    private var accent: Color { timer.phase.accent }

    var body: some View {
        VStack(spacing: 14) {
            Picker("", selection: Binding(get: { timer.phase }, set: { timer.select($0) })) {
                ForEach(Phase.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .disabled(timer.state != .idle)
            .padding(.top, 14)

            ZStack {
                Circle().stroke(Color.primary.opacity(0.07), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: timer.progress)
                    .stroke(accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.3), value: timer.progress)
                VStack(spacing: 4) {
                    Text(timer.timeString)
                        .font(.system(size: 46, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(statusText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                }
            }
            .frame(width: 184, height: 184)

            // Progreso del ciclo hasta el descanso largo
            HStack(spacing: 6) {
                ForEach(0..<max(1, timer.longBreakEvery), id: \.self) { i in
                    Circle()
                        .fill(i < timer.completedInCycle ? accent : Color.primary.opacity(0.12))
                        .frame(width: 7, height: 7)
                }
            }

            HStack(spacing: 8) {
                Menu {
                    ForEach(FocusTag.all, id: \.name) { t in
                        Button { timer.tag = t.name } label: { Label(t.name, systemImage: t.symbol) }
                    }
                } label: {
                    Label(timer.tag, systemImage: FocusTag.symbol(for: timer.tag))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .pillStyle()

                Text("+").foregroundStyle(.tertiary)

                Menu {
                    Button("Sin atajo") { timer.startShortcut = "" }
                    Divider()
                    ForEach(timer.availableShortcuts, id: \.self) { name in
                        Button {
                            timer.startShortcut = name
                        } label: {
                            if name == timer.startShortcut { Label(name, systemImage: "checkmark") } else { Text(name) }
                        }
                    }
                    Divider()
                    Button("Actualizar lista") { timer.refreshShortcuts() }
                } label: {
                    Label(timer.startShortcut.isEmpty ? "Sin atajo" : timer.startShortcut,
                          systemImage: timer.shortcutActive ? "bolt.fill" : "bolt")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .pillStyle()
                .help("Atajo que se ejecuta al iniciar el enfoque. Al terminar o cancelar se ejecuta \"\(timer.endShortcut.isEmpty ? "—" : timer.endShortcut)\".")
            }
            .font(.system(size: 12, weight: .medium))
            .disabled(timer.state != .idle && timer.phase == .focus)

            HStack(spacing: 22) {
                CircleButton(symbol: "xmark", help: "Cancelar") { timer.cancel() }
                    .disabled(timer.state == .idle)

                Button { timer.toggle() } label: {
                    Image(systemName: timer.state == .running ? "pause.fill" : "play.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(Circle().fill(accent))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.space, modifiers: [])
                .help(timer.state == .running ? "Pausar (espacio)" : "Iniciar (espacio)")

                CircleButton(symbol: "forward.end.fill", help: "Saltar a la siguiente fase") { timer.skip() }
            }

            Button("+1 min") { timer.addMinute() }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.primary.opacity(0.06)))

            Spacer(minLength: 0)

            Divider()
            HStack {
                Label("Hoy", systemImage: "sun.max").foregroundStyle(.secondary)
                Spacer()
                Text("\(Fmt.hm(todaySeconds)) · \(todayCount) sesiones")
                    .monospacedDigit()
            }
            .font(.system(size: 12))
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 16)
    }

    private var statusText: String {
        switch timer.state {
        case .idle: return timer.phase == .focus ? "Listo para enfocarte" : "Listo para descansar"
        case .running: return timer.phase == .focus ? "Enfocado · \(timer.tag)" : "Descansando"
        case .paused: return "En pausa"
        }
    }

    private var today: [FocusSession] {
        store.sessions.filter { Calendar.current.isDateInToday($0.start) }
    }
    private var todaySeconds: Double { today.reduce(0) { $0 + $1.seconds } }
    private var todayCount: Int { today.filter(\.completed).count }
}

struct CircleButton: View {
    let symbol: String
    let help: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color.primary.opacity(0.07)))
                .contentShape(Circle())
                .opacity(isEnabled ? 1 : 0.35)
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

// MARK: - Ajustes

struct SettingsView: View {
    @EnvironmentObject var timer: PomodoroTimer
    @EnvironmentObject var store: SessionStore
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var confirmClear = false

    var body: some View {
        Form {
            Section("Duraciones") {
                Stepper("Enfoque: \(timer.focusMinutes) min", value: $timer.focusMinutes, in: 1...180)
                Stepper("Descanso: \(timer.shortBreakMinutes) min", value: $timer.shortBreakMinutes, in: 1...60)
                Stepper("Descanso largo: \(timer.longBreakMinutes) min", value: $timer.longBreakMinutes, in: 1...90)
                Stepper("Largo cada \(timer.longBreakEvery) sesiones", value: $timer.longBreakEvery, in: 2...10)
            }
            Section("Comportamiento") {
                Toggle("Iniciar descansos automáticamente", isOn: $timer.autoStartBreaks)
                Toggle("Iniciar enfoque tras descanso", isOn: $timer.autoStartFocus)
                Toggle("Sonido al terminar", isOn: $timer.playSound)
                Toggle("Abrir al iniciar sesión", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        do {
                            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
            }
            Section {
                Picker("Al iniciar enfoque", selection: $timer.startShortcut) {
                    Text("Ninguno").tag("")
                    ForEach(timer.availableShortcuts, id: \.self) { Text($0).tag($0) }
                }
                Picker("Al terminar / cancelar", selection: $timer.endShortcut) {
                    Text("Ninguno").tag("")
                    ForEach(timer.availableShortcuts, id: \.self) { Text($0).tag($0) }
                }
                Button("Actualizar lista de atajos") { timer.refreshShortcuts() }
            } header: {
                Text("Atajos (Shortcuts)")
            } footer: {
                Text("Ej.: inicia con \"Modo Caminadora\" y al acabar, cancelar o saltar el enfoque vuelve a \"Modo normal\".")
            }
            Section("Datos") {
                LabeledContent("Sesiones guardadas", value: "\(store.sessions.count)")
                Button("Reiniciar ciclo actual") { timer.resetCycle() }
                Button("Borrar historial…", role: .destructive) { confirmClear = true }
            }
            Section {
                LabeledContent("Versión", value: "\(AppInfo.version) · Gratis")
                Button("Salir de PomoMac") { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("¿Borrar todo el historial de sesiones?", isPresented: $confirmClear) {
            Button("Borrar", role: .destructive) { store.clearAll() }
        } message: {
            Text("No se puede deshacer.")
        }
    }
}

// MARK: - Utilidades

enum AppInfo {
    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
    }
}

extension View {
    func pillStyle() -> some View {
        padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(Color.primary.opacity(0.06)))
    }
}

// MARK: - Formato

enum Fmt {
    static func hm(_ seconds: Double) -> String {
        let m = Int(seconds) / 60
        let h = m / 60
        return h > 0 ? "\(h)h \(m % 60)m" : "\(m)m"
    }
}
