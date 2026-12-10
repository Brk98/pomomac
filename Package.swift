// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "PomoMac",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "PomoMac", path: "Sources/PomoMac")
    ]
)
