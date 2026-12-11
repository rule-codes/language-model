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
        .library(
            name: "Language Model OpenAI Chat Completions",
            targets: ["Language Model OpenAI Chat Completions"]
        ),
        .library(name: "Language Model Test Support", targets: ["Language Model Test Support"]),
    ],
    traits: [
        .trait(
            name: "OpenAIChatCompletions",
            description: "A model served in the Chat Completions wire format, over the interface of openai"
        )
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/language", branch: "main"),
        .package(url: "https://github.com/rule-codes/interface", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/time", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/calendar",
            branch: "main",
            traits: ["Gregorian"]
        ),
        .package(url: "https://github.com/rule-codes/openai", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-8259", branch: "main"),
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
            ]
        ),
        .target(
            name: "Language Model OpenAI Chat Completions",
            dependencies: [
                .target(name: "Language Model"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "IETF RFC 8259", package: "ietf-rfc-8259"),
                .product(name: "OpenAI", package: "openai"),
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
            ]
        ),
        .testTarget(
            name: "Language Model OpenAI Chat Completions Tests",
            dependencies: [
                .target(name: "Language Model"),
                .target(name: "Language Model OpenAI Chat Completions"),
                .target(name: "Language Model Test Support"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "OpenAI", package: "openai"),
                .product(name: "Time", package: "time"),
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
