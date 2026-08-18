// swift-tools-version: 6.0
import PackageDescription

let packageVersion = "2.9.4-rootshell.1"
let artifactChecksum = "fc4b398669cc2cf7cfcf647330dc1e573b594e7439ac94a884a50e9ade58c1ec"

let package = Package(
    name: "SparkleRootshell",
    platforms: [
        .macOS(.v10_13),
        .iOS(.v18),
    ],
    products: [
        .library(name: "Sparkle", targets: ["Sparkle"]),
    ],
    targets: [
        .binaryTarget(
            name: "Sparkle",
            url: "https://github.com/kitknox/Sparkle-rootshell/releases/download/\(packageVersion)/Sparkle-for-Swift-Package-Manager.zip",
            checksum: artifactChecksum
        ),
    ]
)
