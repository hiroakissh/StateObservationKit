// swift-tools-version: 6.2
import PackageDescription

var products: [Product] = [
    .library(name: "StateObservationKit", targets: ["StateObservationKit"]),
    .library(name: "StateObservationKitTesting", targets: ["StateObservationKitTesting"])
]
var targets: [Target] = [
    .target(name: "StateObservationKit"),
    .target(name: "StateObservationKitTesting", dependencies: ["StateObservationKit"]),
    .testTarget(
        name: "StateObservationKitTests",
        dependencies: ["StateObservationKit", "StateObservationKitTesting"]
    )
]

#if os(macOS)
products.append(.executable(name: "StateObservationKitTimerExample", targets: ["StateObservationKitTimerExample"]))
targets.append(
    .executableTarget(
        name: "StateObservationKitTimerExample",
        dependencies: ["StateObservationKit"],
        path: "Examples/TimerApp",
        exclude: ["README.md"]
    )
)
targets.append(
    .testTarget(
        name: "StateObservationKitExampleTests",
        dependencies: ["StateObservationKitTimerExample", "StateObservationKit", "StateObservationKitTesting"]
    )
)
#endif

let package = Package(
    name: "StateObservationKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: products,
    targets: targets
)
