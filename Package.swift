// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "OmniVaultX",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "OmniVaultX", targets: ["OmniVaultX"])
    ],
    targets: [
        .executableTarget(
            name: "OmniVaultX",
            path: "Sources"
        )
    ]
)
