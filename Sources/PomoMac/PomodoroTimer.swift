import AppKit
import Combine
import SwiftUI

enum Phase: String, CaseIterable, Codable, Identifiable {
    case focus, shortBreak, longBreak
    var id: String { rawValue }

    var title: String {
        switch self {
        case .focus: return "Enfoque"
        case .shortBreak: return "Descanso"
        case .longBreak: return "Largo"
        }
    }

    var symbol: String {
        switch self {
        case .focus: return "timer"
        case .shortBreak: return "cup.and.saucer"
        case .longBreak: return "leaf"
        }
    }

    var accent: Color {
        switch self {
        case .focus: return Color(red: 0.93, green: 0.33, blue: 0.27)
        case .shortBreak: return Color(red: 0.20, green: 0.66, blue: 0.56)
        case .longBreak: return Color(red: 0.30, green: 0.52, blue: 0.85)
        }
    }
}

enum RunState { case idle, running, paused }

@MainActor
final class PomodoroTimer: ObservableObject {
    @Published private(set) var phase: Phase = .focus
    @Published private(set) var state: RunState = .idle
    @Published private(set) var remaining: TimeInterval = 25 * 60
    @Published private(set) var totalDuration: TimeInterval = 25 * 60
    @Published private(set) var completedInCycle = 0

    // Ajustes (persisten en UserDefaults)
    @Published var tag: String { didSet { defaults.set(tag, forKey: "tag") } }
    @Published var focusMinutes: Int { didSet { settingChanged("focusMinutes", focusMinutes) } }
    @Published var shortBreakMinutes: Int { didSet { settingChanged("shortBreakMinutes", shortBreakMinutes) } }
    @Published var longBreakMinutes: Int { didSet { settingChanged("longBreakMinutes", longBreakMinutes) } }
    @Published var longBreakEvery: Int { didSet { settingChanged("longBreakEvery", longBreakEvery) } }
    @Published var autoStartBreaks: Bool { didSet { defaults.set(autoStartBreaks, forKey: "autoStartBreaks") } }
    @Published var autoStartFocus: Bool { didSet { defaults.set(autoStartFocus, forKey: "autoStartFocus") } }
    @Published var playSound: Bool { didSet { defaults.set(playSound, forKey: "playSound") } }

    // Atajos: uno al iniciar el enfoque (ej. "Modo Caminadora") y otro al terminar/cancelar (ej. "Modo normal")
    @Published var startShortcut: String { didSet { defaults.set(startShortcut, forKey: "startShortcut") } }
    @Published var endShortcut: String {
        didSet {
            defaults.set(endShortcut, forKey: "endShortcut")
            defaults.set(true, forKey: "endShortcutChosen")
        }
    }
    @Published var availableShortcuts: [String] = []
    @Published private(set) var shortcutActive = false

    private let store: SessionStore
    private let defaults: UserDefaults
    /// false en el modo de capturas: nunca ejecuta ni lista atajos reales
    private let shortcutsEnabled: Bool
    private var endDate: Date?
    private var sessionStart: Date?
    private var ticker: Timer?

    init(store: SessionStore, defaults: UserDefaults = .standard, shortcutsEnabled: Bool = true) {
        self.store = store
        self.defaults = defaults
        self.shortcutsEnabled = shortcutsEnabled
        defaults.register(defaults: [
            "tag": "Trabajo",
            "focusMinutes": 25, "shortBreakMinutes": 5, "longBreakMinutes": 15, "longBreakEvery": 4,
            "autoStartBreaks": true, "autoStartFocus": false, "playSound": true,
            "startShortcut": "", "endShortcut": "",
        ])
        tag = defaults.string(forKey: "tag") ?? "Trabajo"
        focusMinutes = defaults.integer(forKey: "focusMinutes")
        shortBreakMinutes = defaults.integer(forKey: "shortBreakMinutes")
        longBreakMinutes = defaults.integer(forKey: "longBreakMinutes")
        longBreakEvery = defaults.integer(forKey: "longBreakEvery")
        autoStartBreaks = defaults.bool(forKey: "autoStartBreaks")
        autoStartFocus = defaults.bool(forKey: "autoStartFocus")
        playSound = defaults.bool(forKey: "playSound")
        startShortcut = defaults.string(forKey: "startShortcut") ?? ""
        endShortcut = defaults.string(forKey: "endShortcut") ?? ""
        resetDuration()
        refreshShortcuts()
    }

    // MARK: - Derivados

    var progress: Double { totalDuration > 0 ? min(1, max(0, 1 - remaining / totalDuration)) : 0 }
    var timeString: String { Self.clock(remaining) }

    static func clock(_ t: TimeInterval) -> String {
        let s = Int(t.rounded(.up))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%02d:%02d", m, sec)
    }

    func duration(for p: Phase) -> TimeInterval {
        switch p {
        case .focus: return TimeInterval(focusMinutes * 60)
        case .shortBreak: return TimeInterval(shortBreakMinutes * 60)
        case .longBreak: return TimeInterval(longBreakMinutes * 60)
        }
    }

    // MARK: - Controles

    func toggle() { state == .running ? pause() : start() }

    func start() {
        switch state {
        case .running: return
        case .idle:
            resetDuration()
            sessionStart = Date()
            if shortcutsEnabled, phase == .focus, !startShortcut.isEmpty {
                ShortcutsBridge.run(startShortcut)
                shortcutActive = true
            }
        case .paused: break
        }
        endDate = Date().addingTimeInterval(remaining)
        state = .running
        startTicker()
    }

    func pause() {
        guard state == .running else { return }
        refreshRemaining()
        endDate = nil
        state = .paused
        stopTicker()
    }

    /// Cancela la sesión actual. Si era de enfoque y llevabas ≥1 min, cuenta como "abandono".
    func cancel() {
        guard state != .idle else { return }
        refreshRemaining()
        if phase == .focus { record(completed: false) }
        restoreShortcut()
        stopTicker()
        state = .idle
        endDate = nil
        sessionStart = nil
        resetDuration()
    }

    /// Termina la fase ya y pasa a la siguiente.
    func skip() {
        refreshRemaining()
        stopTicker()
        let finished = phase
        if finished == .focus, state != .idle, record(completed: true) {
            completedInCycle += 1
        }
        if finished == .focus { restoreShortcut() }
        advance(after: finished, autoStart: false)
    }

    func addMinute() {
        remaining += 60
        totalDuration += 60
        if let end = endDate { endDate = end.addingTimeInterval(60) }
    }

    func select(_ p: Phase) {
        guard state == .idle else { return }
        phase = p
        resetDuration()
    }

    func resetCycle() { completedInCycle = 0 }

    /// Solo para generar capturas: fija un estado estático sin arrancar el reloj ni atajos.
    func applyDemoState(phase: Phase, state: RunState, remaining: TimeInterval, completedInCycle: Int, shortcutActive: Bool) {
        self.phase = phase
        resetDuration()
        self.state = state
        self.remaining = remaining
        self.completedInCycle = completedInCycle
        self.shortcutActive = shortcutActive
    }

    /// Vuelve al estado normal: ejecuta el atajo de fin si se había activado el de inicio.
    func restoreShortcut() {
        guard shortcutActive else { return }
        shortcutActive = false
        guard shortcutsEnabled else { return }
        ShortcutsBridge.run(endShortcut)
    }

    func refreshShortcuts() {
        guard shortcutsEnabled else { return }
        Task { @MainActor in
            let names = await ShortcutsBridge.list()
            availableShortcuts = names
            // Primer uso: si existe "Modo normal", úsalo como atajo de fin
            if endShortcut.isEmpty, defaults.object(forKey: "endShortcutChosen") == nil,
               let normal = names.first(where: { $0.localizedCaseInsensitiveCompare("Modo normal") == .orderedSame }) {
                endShortcut = normal
            }
        }
    }

    // MARK: - Internos

    private func settingChanged(_ key: String, _ value: Int) {
        defaults.set(value, forKey: key)
        if state == .idle { resetDuration() }
    }

    private func resetDuration() {
        totalDuration = duration(for: phase)
        remaining = totalDuration
    }

    private func refreshRemaining() {
        if state == .running, let end = endDate { remaining = max(0, end.timeIntervalSinceNow) }
    }

    private func startTicker() {
        stopTicker()
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    private func stopTicker() {
        ticker?.invalidate()
        ticker = nil
    }

    private func tick() {
        guard state == .running, let end = endDate else { return }
        let r = max(0, end.timeIntervalSinceNow)
        if Int(r.rounded(.up)) != Int(remaining.rounded(.up)) || r == 0 { remaining = r }
        if r <= 0 { complete() }
    }

    private func complete() {
        stopTicker()
        let finished = phase
        if finished == .focus {
            record(completed: true)
            completedInCycle += 1
            restoreShortcut()
        }
        if playSound { NSSound(named: finished == .focus ? "Glass" : "Hero")?.play() }

        let next = nextPhase(after: finished)
        switch finished {
        case .focus:
            Notifier.notify(title: "¡Sesión completada! 🎯", body: "Tiempo de \(next == .longBreak ? "un descanso largo" : "descansar") (\(Int(duration(for: next) / 60)) min).")
        case .shortBreak, .longBreak:
            Notifier.notify(title: "Fin del descanso", body: "¿Listo para otra sesión de \(focusMinutes) min?")
        }
        advance(after: finished, autoStart: finished == .focus ? autoStartBreaks : autoStartFocus)
    }

    private func nextPhase(after finished: Phase) -> Phase {
        if finished == .focus {
            return completedInCycle >= longBreakEvery ? .longBreak : .shortBreak
        }
        return .focus
    }

    private func advance(after finished: Phase, autoStart: Bool) {
        let next = nextPhase(after: finished)
        if finished == .longBreak { completedInCycle = 0 }
        phase = next
        state = .idle
        endDate = nil
        sessionStart = nil
        resetDuration()
        if autoStart { start() }
    }

    @discardableResult
    private func record(completed: Bool) -> Bool {
        let elapsed = totalDuration - remaining
        guard elapsed >= 60 else { return false }
        let now = Date()
        store.add(FocusSession(
            start: sessionStart ?? now.addingTimeInterval(-elapsed),
            end: now,
            seconds: elapsed,
            tag: tag,
            completed: completed
        ))
        return true
    }
}
