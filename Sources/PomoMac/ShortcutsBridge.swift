import Foundation

/// Puente con la app Atajos (Shortcuts) usando el CLI `/usr/bin/shortcuts`.
enum ShortcutsBridge {
    private static let cli = URL(fileURLWithPath: "/usr/bin/shortcuts")

    /// Lista los nombres de todos tus atajos.
    static func list() async -> [String] {
        await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                let p = Process()
                p.executableURL = cli
                p.arguments = ["list"]
                let pipe = Pipe()
                p.standardOutput = pipe
                p.standardError = FileHandle.nullDevice
                do {
                    try p.run()
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    p.waitUntilExit()
                    let names = String(decoding: data, as: UTF8.self)
                        .split(separator: "\n")
                        .map { $0.trimmingCharacters(in: .whitespaces) }
                        .filter { !$0.isEmpty }
                    cont.resume(returning: names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending })
                } catch {
                    cont.resume(returning: [])
                }
            }
        }
    }

    /// Lanza un atajo por nombre. No espera a que termine (el proceso sigue aunque cierres la app).
    static func run(_ name: String) {
        guard !name.isEmpty else { return }
        let p = Process()
        p.executableURL = cli
        p.arguments = ["run", name]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
    }
}
