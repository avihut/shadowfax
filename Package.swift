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
        // Not a product yet: the composer's task adds it, and until then no app can link it.
        .target(name: "ShadowfaxReports", dependencies: ["Shadowfax"]),
        .testTarget(name: "ShadowfaxReportsTests", dependencies: ["ShadowfaxReports"]),
    ],
)
