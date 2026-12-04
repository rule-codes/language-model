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
            description: "A model served in the Chat Completions wire format, over an HTTP client"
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
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/ordinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/http-client", branch: "main"),
        .package(url: "https://github.com/rule-codes/http-router", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-9110", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-8259", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-3986", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/openai-com-chat-completions",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/whatwg-html", branch: "main"),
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
                .product(name: "Language", package: "language"),
                .target(name: "Language Model"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Byte", package: "byte"),
                .product(name: "HTTP Client", package: "http-client"),
                .product(name: "HTTP", package: "http-router"),
                .product(name: "RFC 9110", package: "ietf-rfc-9110"),
                .product(name: "RFC 8259", package: "ietf-rfc-8259"),
                .product(name: "RFC 3986", package: "ietf-rfc-3986"),
                .product(name: "OpenAI Chat Completions", package: "openai-com-chat-completions"),
                .product(name: "WHATWG HTML Server Sent Events", package: "whatwg-html"),
                .product(name: "WHATWG HTML Shared", package: "whatwg-html"),
            ]
        ),
        .target(
            name: "Language Model Test Support",
            dependencies: [
                .product(name: "Language", package: "language"),
                .target(name: "Language Model")
            ],
            path: "Tests/Support"
        ),
        .testTarget(
            name: "Language Model Tests",
            dependencies: [
                .product(name: "Language", package: "language"),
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
                .product(name: "Language", package: "language"),
                .target(name: "Language Model"),
                .target(name: "Language Model OpenAI Chat Completions"),
                .target(name: "Language Model Test Support"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Byte", package: "byte"),
                .product(name: "HTTP Client", package: "http-client"),
                .product(name: "HTTP", package: "http-router"),
                .product(name: "RFC 9110", package: "ietf-rfc-9110"),
                .product(name: "RFC 8259", package: "ietf-rfc-8259"),
                .product(name: "OpenAI Chat Completions", package: "openai-com-chat-completions"),
                .product(name: "Ordinal", package: "ordinal"),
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
