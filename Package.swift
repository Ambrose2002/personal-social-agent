// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "Stillroom",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Stillroom", targets: ["Stillroom"]), .library(name: "StillroomCore", targets: ["StillroomCore"])],
    targets: [
        .target(name: "StillroomCore"),
        .executableTarget(name: "Stillroom", dependencies: ["StillroomCore"]),
        .testTarget(name: "StillroomCoreTests", dependencies: ["StillroomCore"])
    ]
)
