// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "RestStop",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "RestStopCore", targets: ["RestStopCore"])],
    targets: [
        .target(name: "RestStopCore"),
        .testTarget(name: "RestStopCoreTests", dependencies: ["RestStopCore"]),
    ]
)
