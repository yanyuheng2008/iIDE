// swift-tools-version:5.5
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "Runestone",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v14)
    ],
    products: [
        .library(name: "Runestone", targets: ["Runestone"]),
        // Added for PocketIDE.  It exposes the Tree-sitter parsers that
        // Runestone already ships for its tests plus a tiny wrapper that makes
        // them usable as Runestone languages.  Keeping it in this package
        // means the IDE needs only one local SwiftPM dependency.
        .library(name: "PocketIDELanguages", targets: ["PocketIDELanguages"])
    ],
    dependencies: [
        .package(url: "https://github.com/tree-sitter/tree-sitter", .upToNextMinor(from: "0.20.9"))
    ],
    targets: [
        .target(name: "Runestone", dependencies: [
            .product(name: "TreeSitter", package: "tree-sitter")
        ], resources: [
            .copy("PrivacyInfo.xcprivacy"),
            .process("TextView/Appearance/Theme.xcassets")
        ]),
        .target(name: "TestTreeSitterLanguages", cSettings: [
            .unsafeFlags(["-w"])
        ]),
        // PocketIDE's language wrappers.  The queries are copied from the
        // JavaScript example so the default editor has real highlighting out
        // of the box, without adding another package dependency.
        .target(name: "PocketIDELanguages", dependencies: [
            "Runestone",
            "TestTreeSitterLanguages"
        ], resources: [
            .copy("highlights.scm"),
            .copy("injections.scm"),
            .copy("python-highlights.scm"),
            .copy("json-highlights.scm"),
            .copy("yaml-highlights.scm"),
            .copy("html-highlights.scm")
        ]),
        .testTarget(name: "RunestoneTests", dependencies: [
            "Runestone",
            "TestTreeSitterLanguages"
        ])
    ]
)
