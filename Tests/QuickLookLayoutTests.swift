import CoreGraphics
import XCTest

final class QuickLookLayoutTests: XCTestCase {
    private let screen = CGSize(width: 1512, height: 944)
    private let bubble = CGSize(width: 480, height: 200)

    /// The reported case: the first card was selected but the bubble sat in
    /// the middle of the screen with its pointer on the fourth card.
    func testBubbleSitsOverACardNearTheLeftEdgeAndStillPointsAtIt() {
        let cardMidX: CGFloat = 165
        let placement = QuickLookLayout.place(size: bubble, anchorX: cardMidX, tipY: 700, in: screen)

        XCTAssertEqual(placement.bubble.minX, QuickLookLayout.screenMargin)
        XCTAssertEqual(placement.bubble.minX + placement.pointerX, cardMidX)
    }

    func testBubbleIsCenteredOverACardWithRoomOnBothSides() {
        let placement = QuickLookLayout.place(size: bubble, anchorX: 756, tipY: 700, in: screen)

        XCTAssertEqual(placement.bubble.midX, 756)
        XCTAssertEqual(placement.pointerX, bubble.width / 2)
    }

    func testBubbleStaysOnScreenNearTheRightEdge() {
        let placement = QuickLookLayout.place(size: bubble, anchorX: 1500, tipY: 700, in: screen)

        XCTAssertEqual(placement.bubble.maxX, screen.width - QuickLookLayout.screenMargin)
        // The pointer stops before the rounded corner instead of leaving the bubble.
        let inset = QuickLookLayout.cornerRadius + QuickLookLayout.pointerSize.width / 2
        XCTAssertEqual(placement.pointerX, bubble.width - inset)
    }

    func testWithoutACardTheBubbleIsCentered() {
        let placement = QuickLookLayout.place(size: bubble, anchorX: nil, tipY: 700, in: screen)

        XCTAssertEqual(placement.bubble.midX, screen.width / 2)
    }

    func testPointerTipEndsAtTheRequestedHeight() {
        let placement = QuickLookLayout.place(size: bubble, anchorX: 400, tipY: 700, in: screen)

        XCTAssertEqual(placement.bubble.maxY + QuickLookLayout.pointerSize.height, 700)
    }

    func testMaxHeightLeavesRoomForThePointerAndTopMargin() {
        XCTAssertEqual(QuickLookLayout.maxBubbleHeight(tipY: 300),
                       300 - QuickLookLayout.pointerSize.height - QuickLookLayout.topMargin)
        XCTAssertEqual(QuickLookLayout.maxBubbleHeight(tipY: 2000), 640)
        XCTAssertEqual(QuickLookLayout.maxBubbleHeight(tipY: 5), 0)
    }

    /// A one-line URL gets a bubble about its own width, not most of the screen.
    func testShortTextGetsANarrowBubble() {
        let width = QuickLookLayout.textBubbleWidth(widestLine: 415, horizontalPadding: 52,
                                                    containerWidth: screen.width)
        XCTAssertEqual(width, 467)
    }

    func testTextBubbleWidthIsClamped() {
        XCTAssertEqual(QuickLookLayout.textBubbleWidth(widestLine: 20, horizontalPadding: 52,
                                                       containerWidth: screen.width), 400)
        XCTAssertEqual(QuickLookLayout.textBubbleWidth(widestLine: 3000, horizontalPadding: 52,
                                                       containerWidth: screen.width), 620)
        XCTAssertEqual(QuickLookLayout.textBubbleWidth(widestLine: 3000, horizontalPadding: 52,
                                                       containerWidth: 500), 476)
    }

    func testTextBubbleHeightFitsTheTextWithinLimits() {
        XCTAssertEqual(QuickLookLayout.textBubbleHeight(textHeight: 50, chrome: 74, maxHeight: 600), 180)
        XCTAssertEqual(QuickLookLayout.textBubbleHeight(textHeight: 300, chrome: 74, maxHeight: 600), 374)
        XCTAssertEqual(QuickLookLayout.textBubbleHeight(textHeight: 5000, chrome: 74, maxHeight: 600), 600)
        // On a very short screen the limit wins over the minimum.
        XCTAssertEqual(QuickLookLayout.textBubbleHeight(textHeight: 50, chrome: 74, maxHeight: 150), 150)
    }
}

final class CodeTextDetectorTests: XCTestCase {
    func testCodeIsMonospaced() {
        XCTAssertTrue(CodeTextDetector.looksLikeCode("func greet() { print(\"hi\") }"))
    }

    /// The preview's old list flagged "if " and "for ", so a plain sentence
    /// showed monospaced in the preview but not on its card.
    func testSentencesWithIfAndForAreNotCode() {
        XCTAssertFalse(CodeTextDetector.looksLikeCode("Thanks for the update, tell me if anything changes."))
    }

    func testKoreanProseIsNotCode() {
        XCTAssertFalse(CodeTextDetector.looksLikeCode("메뉴 막대 아이콘 클릭 동작을 고를 수 있게"))
    }
}
