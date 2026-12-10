import Foundation
import UserNotifications

struct FocusSession: Codable, Identifiable, Hashable {
    var id = UUID()
    var start: Date
    var end: Date
    var seconds: Double
    var tag: String
    var completed: Bool
}

enum FocusTag {
    static let all: [(name: String, symbol: String)] = [
        ("Trabajo", "hammer"),
        ("Código", "chevron.left.forwardslash.chevron.right"),
        ("Estudio", "graduationcap"),
        ("Lectura", "book"),
        ("Escritura", "pencil"),
        ("Personal", "person"),
        ("Enfoque", "scope"),
    ]

    static func symbol(for name: String) -> String {
        all.first { $0.name == name }?.symbol ?? "tag"
    }
}

@MainActor
final class SessionStore: ObservableObject {
    @Published private(set) var sessions: [FocusSession] = []
    private let url: URL?

    /// Store en memoria (no lee ni escribe disco), usado para las capturas.
    init(demoSessions: [FocusSession]) {
        url = nil
        sessions = demoSessions
    }

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PomoMac", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("sessions.json")
        load()
    }

    func add(_ session: FocusSession) {
        sessions.append(session)
        save()
    }

    func clearAll() {
        sessions.removeAll()
        save()
    }

    private func load() {
        guard let url, let data = try? Data(contentsOf: url) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        sessions = (try? decoder.decode([FocusSession].self, from: data)) ?? []
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        if let url, let data = try? encoder.encode(sessions) {
            try? data.write(to: url, options: .atomic)
        }
    }
}

// MARK: - Notificaciones

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}

enum Notifier {
    static func setup() {
        let center = UNUserNotificationCenter.current()
        center.delegate = NotificationDelegate.shared
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func notify(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
