import XCTest
@testable import EronApple

final class EronAppleEventTests: XCTestCase {
    func testBuildProducesV2Event() throws {
        let event = EronAppleEvent.build(
            error: "NSRangeException: index 3 beyond bounds",
            stackTrace: "0 App 0x1 main + 4",
            source: "crash",
            appVersion: "1.2.3",
            commitSha: "abc1234",
            context: ["screen": "cart"],
            capturedAt: Date(timeIntervalSince1970: 1_764_000_000),
            id: "id-1"
        )
        XCTAssertEqual(event["captured_at"] as? String, "2025-11-24T16:00:00.000Z")
        XCTAssertEqual(event["schema"] as? Int, 2)
        XCTAssertEqual(event["runtime"] as? String, "apple")
        XCTAssertEqual(event["id"] as? String, "id-1")
        XCTAssertEqual(event["source"] as? String, "crash")
        XCTAssertEqual(event["error"] as? String, "NSRangeException: index 3 beyond bounds")
        XCTAssertEqual(event["stack_trace"] as? String, "0 App 0x1 main + 4")
        XCTAssertEqual(event["app_version"] as? String, "1.2.3")
        XCTAssertEqual(event["commit_sha"] as? String, "abc1234")
        XCTAssertEqual(event["platform"] as? String, EronAppleEvent.platform)
        XCTAssertEqual((event["context"] as? [String: Any])?["screen"] as? String, "cart")
        XCTAssertTrue(JSONSerialization.isValidJSONObject(event))
    }

    func testPlatformMatchesBuildTarget() {
        #if os(iOS)
        XCTAssertEqual(EronAppleEvent.platform, "ios")
        #else
        XCTAssertEqual(EronAppleEvent.platform, "macos")
        #endif
    }

    func testDefaultIdIsFreshLowercaseUuid() {
        let make = { EronAppleEvent.build(error: "e", stackTrace: "", source: "crash", appVersion: "1",
                                         commitSha: "c", context: [:], capturedAt: Date())["id"] as? String }
        let first = make(), second = make()
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(first, first?.lowercased())
        XCTAssertNotNil(first.flatMap(UUID.init(uuidString:)))
    }

    func testDeviceInfoDescribesThisDevice() {
        let info = DeviceInfo.snapshot()
        XCTAssertFalse((info["model"] as? String ?? "").isEmpty)
        #if os(iOS)
        XCTAssertEqual(info["os"] as? String, "iOS")
        #else
        XCTAssertEqual(info["os"] as? String, "macOS")
        #endif
        XCTAssertNotNil((info["os_version"] as? String)?.range(of: #"^\d+\.\d+\.\d+$"#, options: .regularExpression))
        XCTAssertTrue(["arm64", "x86_64"].contains(info["arch"] as? String ?? ""))
        XCTAssertNotNil(info["simulator"] as? Bool)
        XCTAssertTrue(JSONSerialization.isValidJSONObject(info))
    }
}
