import XCTest
@testable import TailRemote

final class PrivilegedDaemonServiceTests: XCTestCase {
    @MainActor
    func testDaemonLabelDiffersFromUpstreamAndMatchesPackagedPlist() throws {
        // macOS pins a launch daemon's record to the Team ID that first registered its label. A fork signed by
        // another team must use its own label, or the daemon never spawns ("spawn failed", EX_CONFIG).
        let name = PrivilegedDaemonService.plistName
        XCTAssertNotEqual(name, "com.reddawn.tailremote.daemon.plist")
        let packaging = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Packaging/\(name)")
        let plist = try XCTUnwrap(NSDictionary(contentsOf: packaging), "missing \(packaging.path)")
        XCTAssertEqual(plist["Label"] as? String, String(name.dropLast(".plist".count)))
    }
}
