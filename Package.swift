// swift-tools-version: 5.9
import PackageDescription

var targets: [Target] = [
    .target(name: "PadCore"),
    .testTarget(name: "PadCoreTests", dependencies: ["PadCore"]),
]

#if os(macOS)
targets.append(.executableTarget(name: "TrackpadPad", dependencies: ["PadCore"]))
#endif

let package = Package(
    name: "TrackpadPad",
    platforms: [.macOS(.v13)],
    targets: targets
)
