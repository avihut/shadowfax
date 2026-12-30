// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Shadowfax",
    defaultLocalization: "en",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "Shadowfax", targets: ["Shadowfax"]),
    ],
    targets: [
        .target(name: "Shadowfax", resources: [.process("Localizable.xcstrings")]),
        .testTarget(name: "ShadowfaxTests", dependencies: ["Shadowfax"]),
    ],
)
