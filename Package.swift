// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MessAutoNext",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "MessAutoCore", targets: ["MessAutoCore"]),
        .executable(name: "Mashang", targets: ["MessAutoApp"]),
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.9.1"),
    ],
    targets: [
        .target(
            name: "MessAutoCore",
            path: "Sources/MessAutoCore"
        ),
        .executableTarget(
            name: "MessAutoApp",
            dependencies: ["MessAutoCore", .product(name: "Sparkle", package: "Sparkle")],
            path: "Sources/MessAutoApp"
        ),
    ]
)
