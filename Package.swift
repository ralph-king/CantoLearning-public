// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CantoLearningCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "CantoCore", targets: ["CantoCore"])],
    targets: [
        .target(name: "CantoCore", path: "ios/Core", resources: [.process("Resources")]),
        .testTarget(name: "CantoCoreTests", dependencies: ["CantoCore"], path: "ios/CoreTests")
    ]
)
