// swift-tools-version: 6.3

import PackageDescription

let package = Package(
    name: "NanoDI",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "nanodi",
            path: "Sources/nanodi",
            exclude: ["Secrets.swift.example"]
        )
    ]
)
