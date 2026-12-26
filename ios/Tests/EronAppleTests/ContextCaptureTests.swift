#if canImport(UIKit)
import UIKit
import XCTest
@_spi(Testing) @testable import EronApple

/// The manual-report context (screens, breadcrumbs, device) is covered end to end in
/// `CrashCaptureTests.testReportUploadsManualEventWithTraceAndContext`; this file adds UIKit screen capture.
final class ContextCaptureTests: XCTestCase {
    func testViewControllersAreRecordedExceptUIKitContainers() throws {
        let (event, _) = try firstUpload {
            CheckoutViewController().viewDidAppear(false)
            UINavigationController().viewDidAppear(false)
            EronSDK.report(CouponError.unavailable)
        }
        let context = try XCTUnwrap(event["context"] as? [String: Any])
        XCTAssertEqual((context["routes"] as? [[String: String]])?.map { $0["screen"] }, ["CheckoutViewController"])
    }
}

private final class CheckoutViewController: UIViewController {}
#endif
