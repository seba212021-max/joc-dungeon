// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "VatraKit",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v14)],
    products: [
        .library(name: "VatraCore", targets: ["VatraCore"]),
        .library(name: "VatraVoxel", targets: ["VatraVoxel"]),
        .library(name: "VatraAudio", targets: ["VatraAudio"]),
    ],
    targets: [
        .target(name: "VatraCore", resources: [.process("Resources")]),
        .target(name: "VatraVoxel", dependencies: ["VatraCore"]),
        .target(name: "VatraAudio", dependencies: ["VatraCore"]),
        .executableTarget(name: "vatra-tool", dependencies: ["VatraCore", "VatraVoxel", "VatraAudio"], exclude: ["Fixtures"]),
        .testTarget(name: "VatraCoreTests", dependencies: ["VatraCore", "VatraVoxel", "VatraAudio"], exclude: ["Fixtures"]),
    ]
)
