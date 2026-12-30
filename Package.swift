// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Shadowfax",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "Shadowfax", targets: ["Shadowfax"]),
    ],
    targets: [
        .target(name: "Shadowfax"),
        .testTarget(name: "ShadowfaxTests", dependencies: ["Shadowfax"]),
    ],
)
