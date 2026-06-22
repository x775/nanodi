import PackageDescription

let package = Package(
    name: "nanodi",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "nanodi",
            path: "Sources/nanodi"
        )
    ]
)
