// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MessAutoNext",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "MessAutoCore", targets: ["MessAutoCore"]),
        .executable(name: "Mashang", targets: ["MessAutoApp"]),
    ],
    targets: [
        .target(
            name: "MessAutoCore",
            path: "Sources/MessAutoCore"
        ),
        .executableTarget(
            name: "MessAutoApp",
            dependencies: ["MessAutoCore"],
            path: "Sources/MessAutoApp"
        ),
    ]
)
