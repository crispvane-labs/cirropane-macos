// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CirroPane",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "CirroPane", targets: ["CirroPane"]),
        .executable(name: "CirroPaneBridge", targets: ["CirroPaneBridge"])
    ],
    targets: [
        .executableTarget(
            name: "CirroPane",
            path: "Sources/CirroPane"
        ),
        .executableTarget(
            name: "CirroPaneBridge",
            path: "Sources/CirroPaneBridge"
        )
    ]
)
