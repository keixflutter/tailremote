import CoreGraphics
import XCTest
@testable import TailRemote

final class ViewerKeyCaptureTests: XCTestCase {
    func testSystemShortcutsAreForwarded() {
        XCTAssertTrue(ViewerKeyCapture.isSystemShortcut(keyCode: 48, flags: .maskCommand))                 // Cmd+Tab
        XCTAssertTrue(ViewerKeyCapture.isSystemShortcut(keyCode: 48, flags: [.maskCommand, .maskShift]))   // Cmd+Shift+Tab
        XCTAssertTrue(ViewerKeyCapture.isSystemShortcut(keyCode: 50, flags: .maskCommand))                 // Cmd+`
        XCTAssertTrue(ViewerKeyCapture.isSystemShortcut(keyCode: 49, flags: .maskCommand))                 // Cmd+Space
        XCTAssertTrue(ViewerKeyCapture.isSystemShortcut(keyCode: 49, flags: .maskControl))                 // Ctrl+Space
        XCTAssertTrue(ViewerKeyCapture.isSystemShortcut(keyCode: 123, flags: .maskControl))                // Ctrl+Left
        XCTAssertTrue(ViewerKeyCapture.isSystemShortcut(keyCode: 126, flags: .maskControl))                // Ctrl+Up
    }

    func testOrdinaryKeysAreLeftAlone() {
        XCTAssertFalse(ViewerKeyCapture.isSystemShortcut(keyCode: 48, flags: []))                          // Tab
        XCTAssertFalse(ViewerKeyCapture.isSystemShortcut(keyCode: 49, flags: .maskShift))                  // Shift+Space
        XCTAssertFalse(ViewerKeyCapture.isSystemShortcut(keyCode: 123, flags: .maskCommand))               // Cmd+Left
        XCTAssertFalse(ViewerKeyCapture.isSystemShortcut(keyCode: 13, flags: .maskCommand))                // Cmd+W
        XCTAssertFalse(ViewerKeyCapture.isSystemShortcut(keyCode: 12, flags: .maskCommand))                // Cmd+Q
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
