// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NahtVeil", platforms: [.macOS(.v13)],
    products: [.executable(name: "NahtVeil", targets: ["NahtVeil"])],
    targets: [
        .target(name: "VeilCore"),
        .executableTarget(name: "NahtVeil", dependencies: ["VeilCore"]),
        .testTarget(name: "VeilCoreTests", dependencies: ["VeilCore"]),
        .testTarget(name: "NahtVeilTests", dependencies: ["NahtVeil"])
    ], swiftLanguageModes: [.v5]
)
