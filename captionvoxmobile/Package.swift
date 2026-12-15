// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "FielvioVox",
    platforms: [.iOS("27.0"), .macOS(.v14)],
    products: [.library(name: "FielvioVoxCore", targets: ["FielvioVoxCore"])],
    targets: [
        .target(name: "FielvioVoxCore", path: "Sources/Core")
    ], swiftLanguageModes: [.v5])
