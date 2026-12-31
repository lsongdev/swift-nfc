// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "CoreExtendedNFC",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v15),
    ],
    products: [
        .library(
            name: "CoreExtendedNFC",
            targets: ["CoreExtendedNFC"]
        ),
        .library(name: "CoreExtendedNFCIdentity", targets: ["CoreExtendedNFCIdentity"]),
    ],
    dependencies: [
        .package(url: "https://github.com/Lakr233/openssl-spm.git", from: "4.1.1"),
    ],
    targets: [
        .target(
            name: "CoreExtendedNFC",
            resources: [.process("Resources")]
        ),
        .target(
            name: "CoreExtendedNFCIdentity",
            dependencies: ["CoreExtendedNFC", .product(name: "OpenSSL", package: "openssl-spm")]
        ),
        .testTarget(
            name: "CoreExtendedNFCTests",
            dependencies: [
                "CoreExtendedNFC",
                "CoreExtendedNFCIdentity",
                .product(name: "OpenSSL", package: "openssl-spm"),
            ]
        ),
    ]
)
