// swift-tools-version: 6.4

import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "language-model",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Language Model", targets: ["Language Model"]),
        .library(name: "Language Model FoundationModels", targets: ["Language Model FoundationModels"]),
        .library(name: "Language Model Test Support", targets: ["Language Model Test Support"]),
    ],
    traits: [
        .trait(name: "FoundationModels", description: "A model on the device, over Apple's FoundationModels framework")
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/language", branch: "main"),
        .package(url: "https://github.com/rule-codes/interface", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/time", branch: "main"),
        .package(url: "https://github.com/rule-codes/json-schema", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-8259", branch: "main"),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/calendar",
            branch: "main",
            traits: ["Gregorian"]
        ),
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
    ],
    targets: [
        .target(
            name: "Language Model",
            dependencies: [
                .product(name: "Language", package: "language"),
                .product(name: "Interface", package: "interface"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Time", package: "time"),
                .product(name: "Calendar Gregorian", package: "calendar"),
                .product(name: "JSON Schema", package: "json-schema"),
                .product(name: "IETF RFC 8259", package: "ietf-rfc-8259"),
                .product(name: "Byte", package: "byte"),
            ]
        ),
        .target(
            name: "Language Model FoundationModels",
            dependencies: [
                .target(name: "Language Model"),
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["FoundationModels"])),
                .product(name: "JSON Schema", package: "json-schema", condition: .when(traits: ["FoundationModels"])),
                .product(name: "IETF RFC 8259", package: "ietf-rfc-8259", condition: .when(traits: ["FoundationModels"])),
            ]
        ),
        .target(
            name: "Language Model Test Support",
            dependencies: [
                .target(name: "Language Model")
            ],
            path: "Tests/Support"
        ),
        .testTarget(
            name: "Language Model Tests",
            dependencies: [
                .target(name: "Language Model"),
                .target(name: "Language Model Test Support"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Time", package: "time"),
                .product(name: "Calendar Gregorian", package: "calendar"),
                .product(name: "JSON Schema", package: "json-schema"),
                .product(name: "IETF RFC 8259", package: "ietf-rfc-8259"),
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions"),
            ]
        ),
        .testTarget(
            name: "Language Model FoundationModels Tests",
            dependencies: [
                .target(name: "Language Model"),
                .target(name: "Language Model FoundationModels"),
                .product(name: "JSON Schema", package: "json-schema"),
                .product(name: "IETF RFC 8259", package: "ietf-rfc-8259"),
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
