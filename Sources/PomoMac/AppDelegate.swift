import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = SessionStore()
    lazy var timer = PomodoroTimer(store: store)

    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        Notifier.setup()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(togglePopover(_:))
        }

        let root = RootView()
            .environmentObject(timer)
            .environmentObject(store)
        let hosting = NSHostingController(rootView: root)
        hosting.sizingOptions = .preferredContentSize
        popover.contentViewController = hosting
        popover.behavior = .transient
        popover.animates = true

        // objectWillChange se emite antes del cambio; receive(on:) lo difiere al siguiente ciclo
        timer.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateStatusItem() }
            .store(in: &cancellables)

        updateStatusItem()
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Si sales a mitad de un enfoque, regresa a tu modo normal
        timer.restoreShortcut()
    }

    private func updateStatusItem() {
        guard let button = statusItem?.button else { return }

        let symbol: String
        switch timer.state {
        case .idle: symbol = "timer"
        case .paused: symbol = "pause.circle"
        case .running: symbol = timer.phase == .focus ? "timer" : timer.phase.symbol
        }
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "PomoMac")
        image?.isTemplate = true
        button.image = image

        if timer.state == .idle {
            button.attributedTitle = NSAttributedString(string: "")
            button.imagePosition = .imageOnly
        } else {
            let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .medium)
            button.attributedTitle = NSAttributedString(string: " " + timer.timeString, attributes: [.font: font])
            button.imagePosition = .imageLeading
        }
    }

    @objc private func togglePopover(_ sender: Any?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
}
