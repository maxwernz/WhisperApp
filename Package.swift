// swift-tools-version: 6.0
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "WhisperApp",
    platforms: [
        .macOS(.v13)
    ],
    dependencies: [
        .package(url: "https://github.com/soffes/HotKey", from: "0.2.0"),
        .package(url: "https://github.com/exPHAT/SwiftWhisper", branch: "master")
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .executableTarget(
            name: "WhisperApp",
            dependencies: [
                "HotKey",
                "SwiftWhisper"
            ],
            resources: [
                .process("ggml-small.bin"),
                .process("ggml-small-q5_1.bin")
            ]
        ),
    ]
)
