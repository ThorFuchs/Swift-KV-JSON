// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
// Proposed standalone Swift-KV-JSON root; candidate revision only, not a release.
import PackageDescription

let package = Package(
    name: "Swift-KV-JSON",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [.library(name: "KVJSON", targets: ["KVJSON"])],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-KV.git",
                 revision: "468458449d6f92bfd7fec24d10967b7883878571"),
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", exact: "1.13.0")
    ],
    targets: [
        .target(name: "KVJSON", dependencies: [
            .product(name: "KV", package: "Swift-KV"),
            .product(name: "JSON", package: "Swift-JSON")
        ]),
        .testTarget(name: "KVJSONTests", dependencies: [
            "KVJSON", .product(name: "KV", package: "Swift-KV"),
            .product(name: "JSON", package: "Swift-JSON")
        ], resources: [.copy("Fixtures")]),
        .testTarget(name: "KVJSONFoundationTests", dependencies: [
            .product(name: "KV", package: "Swift-KV"),
            .product(name: "JSON", package: "Swift-JSON")
        ])
    ],
    swiftLanguageModes: [.v6]
)
