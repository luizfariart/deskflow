// swift-tools-version:6.0
import PackageDescription

let v5: [SwiftSetting] = [.swiftLanguageMode(.v5)]

let package = Package(
    name: "DeskflowSCA",
    defaultLocalization: "pt",
    // macOS 13: o iMac está no Ventura. Nada de APIs 14+ sem checagem de disponibilidade.
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "DeskflowSCA", targets: ["DeskflowSCA"]),
    ],
    targets: [
        .executableTarget(name: "DeskflowSCA", swiftSettings: v5),
    ]
)
