import AppKit

MainActor.assumeIsolated {
    // PomoMac --screenshots <carpeta>: genera las capturas del README y sale
    let args = CommandLine.arguments
    if let i = args.firstIndex(of: "--screenshots") {
        Screenshotter.run(outDir: args.count > i + 1 ? args[i + 1] : "docs/screenshots")
        exit(0)
    }

    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory) // sin icono en el Dock, solo barra de menú
    app.run()
}
