import CoreGraphics
import XCTest
@testable import TailRemote

final class ViewerKeyCaptureTests: XCTestCase {
    func testEveryCommandOrControlComboIsCaptured() {
        XCTAssertTrue(ViewerKeyCapture.isCaptured(keyCode: 48, flags: .maskCommand))                 // Cmd+Tab
        XCTAssertTrue(ViewerKeyCapture.isCaptured(keyCode: 50, flags: .maskCommand))                 // Cmd+`
        XCTAssertTrue(ViewerKeyCapture.isCaptured(keyCode: 13, flags: .maskCommand))                 // Cmd+W
        XCTAssertTrue(ViewerKeyCapture.isCaptured(keyCode: 12, flags: .maskCommand))                 // Cmd+Q
        XCTAssertTrue(ViewerKeyCapture.isCaptured(keyCode: 17, flags: [.maskCommand, .maskShift]))   // Cmd+Shift+T
        XCTAssertTrue(ViewerKeyCapture.isCaptured(keyCode: 53, flags: [.maskCommand, .maskAlternate])) // Cmd+Opt+Esc
        XCTAssertTrue(ViewerKeyCapture.isCaptured(keyCode: 49, flags: .maskControl))                 // Ctrl+Space
        XCTAssertTrue(ViewerKeyCapture.isCaptured(keyCode: 123, flags: .maskControl))                // Ctrl+Left
    }

    func testPlainTypingIsLeftAlone() {
        XCTAssertFalse(ViewerKeyCapture.isCaptured(keyCode: 48, flags: []))                          // Tab
        XCTAssertFalse(ViewerKeyCapture.isCaptured(keyCode: 49, flags: .maskShift))                  // Shift+Space
        XCTAssertFalse(ViewerKeyCapture.isCaptured(keyCode: 0, flags: .maskAlternate))               // Opt+A (å)
    }

    func testForwardedFlagsDropCommandAndControlOnly() {
        // The browser must not see Cmd/Ctrl (or it acts on Cmd+W etc.); the viewer restores them from held keys.
        let stripped = ViewerKeyCapture.browserFlags([.maskCommand, .maskControl, .maskShift, .maskAlternate])
        XCTAssertFalse(stripped.contains(.maskCommand))
        XCTAssertFalse(stripped.contains(.maskControl))
        XCTAssertTrue(stripped.contains(.maskShift))
        XCTAssertTrue(stripped.contains(.maskAlternate))
    }

    func testViewerWindowTitle() {
        XCTAssertTrue(ViewerKeyCapture.isViewerTitle("anns-mac-mini · TailRemote"))
        XCTAssertTrue(ViewerKeyCapture.isViewerTitle("Kei’s MacBook Air · Built-in Display · TailRemote"))
        // Chrome appends " - <profile>" to window titles when several profiles exist.
        XCTAssertTrue(ViewerKeyCapture.isViewerTitle("Kei’s MacBook Air · TailRemote - Kei"))
        XCTAssertFalse(ViewerKeyCapture.isViewerTitle("Gmail - Inbox"))
        // Ordinary pages that merely mention TailRemote must keep local shortcuts.
        XCTAssertFalse(ViewerKeyCapture.isViewerTitle("LewisOrton/tailremote: The fast remote desktop"))
        XCTAssertFalse(ViewerKeyCapture.isViewerTitle("TailRemote"))
        XCTAssertFalse(ViewerKeyCapture.isViewerTitle(nil))
    }

    func testKeyUpFollowsForwardedKeyDownEvenAfterModifierRelease() {
        var state = ViewerKeyCapture.State()
        XCTAssertTrue(state.shouldForward(keyDown: true, keyCode: 48, flags: .maskCommand, inViewer: true))
        // Cmd released before Tab: keyUp has no modifier but must still go to the viewer, or the remote key sticks.
        XCTAssertTrue(state.shouldForward(keyDown: false, keyCode: 48, flags: [], inViewer: true))
        XCTAssertFalse(state.shouldForward(keyDown: false, keyCode: 48, flags: [], inViewer: true))
    }

    func testNothingForwardedOutsideViewer() {
        var state = ViewerKeyCapture.State()
        XCTAssertFalse(state.shouldForward(keyDown: true, keyCode: 48, flags: .maskCommand, inViewer: false))
    }
}
