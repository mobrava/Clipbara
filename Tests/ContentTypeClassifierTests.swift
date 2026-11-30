import AppKit
import XCTest

final class ContentTypeClassifierTests: XCTestCase {
    private var pasteboard: NSPasteboard!
    private let classifier = ContentTypeClassifier()

    override func setUp() {
        super.setUp()
        pasteboard = NSPasteboard(name: .init("com.minsang.ClipbaraTests.classifier.\(UUID().uuidString)"))
        pasteboard.clearContents()
    }

    override func tearDown() {
        pasteboard.releaseGlobally()
        pasteboard = nil
        super.tearDown()
    }

    private func put(_ values: [NSPasteboard.PasteboardType: String]) {
        pasteboard.declareTypes(Array(values.keys), owner: nil)
        for (type, value) in values {
            pasteboard.setString(value, forType: type)
        }
    }

    /// The reported case: an address copied in a browser came with an HTML
    /// copy of itself and was kept as HTML, so it showed as text, not a link.
    func testAnAddressWithAnHTMLCopyIsALink() {
        let address = "https://bucketplace.career.greetinghr.com/ko/o/168634"
        put([.html: "<meta charset='utf-8'><a href=\"\(address)\">\(address)</a>", .string: address])

        let content = classifier.classify(pasteboard)

        XCTAssertEqual(content?.contentType, .url)
        XCTAssertEqual(content?.textContent, address)
        XCTAssertEqual(content.flatMap { String(data: $0.rawData, encoding: .utf8) }, address)
    }

    func testAnAddressWithAnRTFCopyIsALink() {
        let address = "https://github.com/mobrava/Clipbara"
        pasteboard.declareTypes([.rtf, .string], owner: nil)
        let rtf = try? NSAttributedString(string: address).data(
            from: NSRange(location: 0, length: (address as NSString).length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        pasteboard.setData(rtf, forType: .rtf)
        pasteboard.setString(address, forType: .string)

        XCTAssertEqual(classifier.classify(pasteboard)?.contentType, .url)
    }

    /// A link whose text is a title keeps its formatting.
    func testHTMLWhoseTextIsNotAnAddressStaysHTML() {
        put([.html: "<a href=\"https://example.com\">Example page</a>", .string: "Example page"])

        XCTAssertEqual(classifier.classify(pasteboard)?.contentType, .html)
    }

    func testHTMLWithASentenceThatStartsWithAnAddressStaysHTML() {
        put([.html: "<p>https://example.com is down</p>", .string: "https://example.com is down"])

        XCTAssertEqual(classifier.classify(pasteboard)?.contentType, .html)
    }

    func testAPlainAddressWithATrailingNewlineIsATrimmedLink() {
        put([.string: "https://example.com/path\n"])

        let content = classifier.classify(pasteboard)

        XCTAssertEqual(content?.contentType, .url)
        XCTAssertEqual(content?.textContent, "https://example.com/path")
    }

    func testAPlainSentenceThatStartsWithAnAddressIsText() {
        put([.string: "https://example.com is down again"])

        XCTAssertEqual(classifier.classify(pasteboard)?.contentType, .plainText)
    }

    func testAddressesWithoutAHostAreText() {
        put([.string: "mailto:someone@example.com"])

        XCTAssertEqual(classifier.classify(pasteboard)?.contentType, .plainText)
    }

    func testAnExplicitURLTypeIsStillALink() {
        put([.URL: "https://example.com", .string: "Example"])

        let content = classifier.classify(pasteboard)

        XCTAssertEqual(content?.contentType, .url)
        XCTAssertEqual(content?.textContent, "https://example.com")
    }
}
