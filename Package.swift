// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NahtVeil", platforms: [.macOS(.v13)],
    products: [.executable(name: "NahtVeil", targets: ["NahtVeil"])],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1")
    ],
    targets: [
        .target(name: "VeilCore"),
        .executableTarget(name: "NahtVeil", dependencies: ["VeilCore", .product(name: "Sparkle", package: "Sparkle")]),
        .testTarget(name: "VeilCoreTests", dependencies: ["VeilCore"]),
        .testTarget(name: "NahtVeilTests", dependencies: ["NahtVeil"])
    ], swiftLanguageModes: [.v5]
)
