// swift-tools-version:6.0

import PackageDescription

let package = Package(
    name: "OpenEmuXPCCommunicator",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        // Dynamic: an app and its frameworks must share one copy, which holds the connection state.
        .library(name: "GoRewindProcessCommunicator", type: .dynamic, targets: ["GoRewindProcessCommunicator"]),
        // The app copies this into Contents/Helpers.
        .executable(name: "OpenEmuXPCCommunicatorAgent", targets: ["OpenEmuXPCCommunicatorAgent"]),
    ],
    targets: [
        .target(name: "GoRewindProcessCommunicator", dependencies: ["OpenEmuXPCCommunicatorCore"]),
        // Takes the agent's protocol by header only. As a dependency of both products, Xcode would make
        // OpenEmuXPCCommunicatorShared a framework that the agent has to load.
        .target(
            name: "OpenEmuXPCCommunicatorCore",
            cSettings: [.headerSearchPath("../OpenEmuXPCCommunicatorShared/include")]
        ),
        .target(name: "OpenEmuXPCCommunicatorShared"),
        .executableTarget(name: "OpenEmuXPCCommunicatorAgent", dependencies: ["OpenEmuXPCCommunicatorShared"]),
        .testTarget(
            name: "OpenEmuXPCCommunicatorTests",
            dependencies: ["OpenEmuXPCCommunicatorCore", "OpenEmuXPCCommunicatorShared"],
            cSettings: [.headerSearchPath("../../Sources/OpenEmuXPCCommunicatorCore")]
        ),
    ],
    swiftLanguageModes: [.v5]
)
