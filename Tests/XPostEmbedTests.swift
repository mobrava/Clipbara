import XCTest

final class XPostEmbedTests: XCTestCase {
    func testRecognizesPostLinks() {
        XCTAssertTrue(XPostEmbed.isPost(URL(string: "https://x.com/whatRanjuSaid/status/2132893461179257102")!))
        XCTAssertTrue(XPostEmbed.isPost(URL(string: "https://twitter.com/a/status/123?s=20&t=x")!))
        XCTAssertTrue(XPostEmbed.isPost(URL(string: "https://mobile.x.com/a/status/123/photo/1")!))
        XCTAssertFalse(XPostEmbed.isPost(URL(string: "https://x.com/whatRanjuSaid")!))
        XCTAssertFalse(XPostEmbed.isPost(URL(string: "https://x.com/i/lists/123")!))
        XCTAssertFalse(XPostEmbed.isPost(URL(string: "https://example.com/a/status/123")!))
    }

    func testTitleFromEmbedResponse() throws {
        let json = #"""
        {"author_name":"Ranju","html":"<blockquote class=\"twitter-tweet\"><p lang=\"en\" dir=\"ltr\">BREAKING: Meta&#39;s lawyers &amp; Zuck.<br>Second line <a href=\"https://t.co/59jJFTvkFB\">https://t.co/59jJFTvkFB</a> <a href=\"https://t.co/GsbDErW5w0\">pic.twitter.com/GsbDErW5w0</a></p>&mdash; Ranju (@whatRanjuSaid) <a href=\"https://x.com/x\">December 15, 2026</a></blockquote>"}
        """#
        XCTAssertEqual(
            XPostEmbed.title(from: Data(json.utf8)),
            "Ranju: BREAKING: Meta's lawyers & Zuck.\nSecond line"
        )
    }

    func testKeepsLinksInsideTheText() {
        let html = #"<p>See <a href="https://t.co/a">https://t.co/a</a> for more</p>"#
        XCTAssertEqual(XPostEmbed.postText(fromHTML: html), "See https://t.co/a for more")
    }

    func testDecodesEntities() {
        XCTAssertEqual(XPostEmbed.decodeEntities("a &lt;b&gt; &#x1F600; &#8230; & c"), "a <b> \u{1F600} \u{2026} & c")
    }

    func testNoTextGivesNil() {
        XCTAssertNil(XPostEmbed.title(from: Data(#"{"author_name":"A","html":"<p></p>"}"#.utf8)))
        XCTAssertNil(XPostEmbed.title(from: Data("not json".utf8)))
    }
}
