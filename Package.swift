// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Hintcap",
    platforms: [.macOS(.v27)],
    targets: [
        // Pure logic: no UI, no system state. Everything here is unit tested.
        .target(name: "HintcapCore"),
        .executableTarget(
            name: "Hintcap",
            dependencies: ["HintcapCore"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(name: "HintcapCoreTests", dependencies: ["HintcapCore"]),
    ]
)
