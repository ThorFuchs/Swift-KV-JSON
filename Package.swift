// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

let package = Package(
    name: "Swift-KV-JSON",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [.library(name: "KVJSON", targets: ["KVJSON"])],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-KV.git", from: "0.1.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", from: "2.0.0")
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
