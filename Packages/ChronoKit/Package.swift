// swift-tools-version: 6.2
import PackageDescription

let strictSettings: [SwiftSetting] = [
    .treatAllWarnings(as: .error)
]

let package = Package(
    name: "ChronoKit",
    defaultLocalization: "en",
    platforms: [.macOS("27.0")],
    products: [
        .library(name: "ChronoCore", targets: ["ChronoCore"]),
        .library(name: "ChronoData", targets: ["ChronoData"]),
        .library(name: "ChronoSystem", targets: ["ChronoSystem"]),
        .library(name: "ChronoDesign", targets: ["ChronoDesign"]),
        .library(name: "ChronoFeatures", targets: ["ChronoFeatures"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.0.0")
    ],
    targets: [
        // Pure domain: models, repository protocols, rules. No UI, no GRDB.
        .target(name: "ChronoCore", swiftSettings: strictSettings),
        // GRDB-backed implementations of ChronoCore protocols.
        .target(
            name: "ChronoData",
            dependencies: ["ChronoCore", .product(name: "GRDB", package: "GRDB.swift")],
            swiftSettings: strictSettings
        ),
        // macOS adapters (EventKit, notifications, hotkey, idle time) behind ChronoCore protocols.
        .target(name: "ChronoSystem", dependencies: ["ChronoCore"], swiftSettings: strictSettings),
        // Theme tokens, typography, shared components. Fonts are copied as a folder: `.process` would flatten
        // it, and the two families' `OFL.txt` files would clash.
        .target(
            name: "ChronoDesign",
            resources: [
                .copy("Resources/Fonts"), .process("Resources/Localizable.xcstrings"), .process("Resources/Images"),
            ],
            swiftSettings: strictSettings
        ),
        // SwiftUI screens and view models. Must not import GRDB, EventKit or Carbon.
        .target(
            name: "ChronoFeatures", dependencies: ["ChronoCore", "ChronoDesign"],
            resources: [.process("Resources/Localizable.xcstrings")], swiftSettings: strictSettings
        ),

        .testTarget(name: "ChronoCoreTests", dependencies: ["ChronoCore"], swiftSettings: strictSettings),
        .testTarget(
            name: "ChronoDataTests",
            dependencies: ["ChronoData", .product(name: "GRDB", package: "GRDB.swift")],
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "ChronoFeaturesTests", dependencies: ["ChronoFeatures", "ChronoDesign", "ChronoCore"],
            swiftSettings: strictSettings
        ),
        .testTarget(name: "ChronoDesignTests", dependencies: ["ChronoDesign"], swiftSettings: strictSettings),
        // The fixtures are real responses of the holiday API, recorded 2026-12-06.
        .testTarget(
            name: "ChronoSystemTests", dependencies: ["ChronoSystem"], resources: [.copy("Fixtures")],
            swiftSettings: strictSettings
        ),
    ],
    swiftLanguageModes: [.v6]
)
