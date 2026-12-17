// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "IdleProbe",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(
            name: "IdleProbe",
            dependencies: [.product(name: "StateObservationKit", package: "StateObservationKit")]
        )
    ]
)
