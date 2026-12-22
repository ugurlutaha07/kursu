// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Kursu",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "KursuCore"),
        .executableTarget(name: "Kursu", dependencies: ["KursuCore"]),
        .testTarget(name: "KursuCoreTests", dependencies: ["KursuCore"]),
    ]
)
