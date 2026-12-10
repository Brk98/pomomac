import AppKit
import SwiftUI

/// Renderiza las vistas reales de la app a PNG con datos de ejemplo (para el README).
/// No toca tus datos: usa un store en memoria, un UserDefaults aparte y no ejecuta atajos.
@MainActor
enum Screenshotter {
    static func run(outDir: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        let dir = URL(fileURLWithPath: outDir, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let suite = "app.pomomac.screenshots"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = SessionStore(demoSessions: demoSessions())
        let timer = PomodoroTimer(store: store, defaults: defaults, shortcutsEnabled: false)
        timer.availableShortcuts = ["Modo Caminadora", "Modo normal", "Tomar un descanso"]
        timer.startShortcut = "Modo Caminadora"
        timer.endShortcut = "Modo normal"
        timer.tag = "Código"
        timer.applyDemoState(phase: .focus, state: .running, remaining: 18 * 60 + 42,
                             completedInCycle: 2, shortcutActive: true)

        let shots: [(String, AppTab, NSAppearance.Name)] = [
            ("timer-dark", .timer, .darkAqua),
            ("stats-dark", .stats, .darkAqua),
            ("settings-dark", .settings, .darkAqua),
            ("timer-light", .timer, .aqua),
            ("stats-light", .stats, .aqua),
        ]
        for (name, tab, appearance) in shots {
            let view = RootView(initialTab: tab)
                .environmentObject(timer)
                .environmentObject(store)
            let url = dir.appendingPathComponent("\(name).png")
            render(view, appearance: appearance, to: url)
            print("✓ \(url.path)")
        }
    }

    private static func render<V: View>(_ view: V, appearance: NSAppearance.Name, to url: URL) {
        let size = NSSize(width: 340, height: 560)
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: size)

        let window = NSWindow(contentRect: hosting.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.contentView = hosting

        // Deja que SwiftUI y Charts terminen de dibujar
        for _ in 0..<15 {
            hosting.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }

        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)

        // Esquinas redondeadas como el popover
        let w = rep.pixelsWide, h = rep.pixelsHigh
        let scale = CGFloat(w) / size.width
        guard let out = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: out)
        let rect = NSRect(x: 0, y: 0, width: w, height: h)
        NSBezierPath(roundedRect: rect, xRadius: 14 * scale, yRadius: 14 * scale).addClip()
        rep.draw(in: rect)
        NSGraphicsContext.restoreGraphicsState()

        try? out.representation(using: .png, properties: [:])?.write(to: url)
    }

    /// ~4 semanas de sesiones inventadas, deterministas.
    private static func demoSessions() -> [FocusSession] {
        var seed: UInt64 = 42
        func rand(_ n: Int) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int((seed >> 33) % UInt64(n))
        }
        let tags = ["Código", "Código", "Código", "Trabajo", "Trabajo", "Estudio", "Lectura", "Escritura", "Personal"]
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var sessions: [FocusSession] = []

        for offset in 0..<28 {
            let day = cal.date(byAdding: .day, value: -offset, to: today)!
            let count = offset == 0 ? 2 : (rand(10) < 2 ? 0 : 2 + rand(5))
            var cursor = cal.date(byAdding: .hour, value: 9, to: day)!
            for _ in 0..<count {
                let quit = rand(10) == 0
                let seconds = Double(quit ? (8 + rand(12)) * 60 : 25 * 60)
                let start = cursor
                sessions.append(FocusSession(start: start, end: start.addingTimeInterval(seconds),
                                             seconds: seconds, tag: tags[rand(tags.count)], completed: !quit))
                cursor = start.addingTimeInterval(seconds + Double(5 + rand(40)) * 60)
            }
        }
        return sessions
    }
}
