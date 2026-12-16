import XCTest

final class LinkPreviewPolicyTests: XCTestCase {
    private func allows(_ string: String) -> Bool {
        LinkPreviewPolicy.shouldFetch(URL(string: string)!)
    }

    func testLoadsOrdinaryPages() {
        XCTAssertTrue(allows("https://x.com/whatRanjuSaid/status/2132893461179257102"))
        XCTAssertTrue(allows("https://x.com/whatRanjuSaid/status/2132893461179257102?s=46&t=AbCdEf"))
        XCTAssertTrue(allows("https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=30s"))
        XCTAssertTrue(allows("https://github.com/mobrava/Clipbara/issues/96"))
        XCTAssertTrue(allows("http://example.com/blog/author/kim"))
    }

    func testSkipsOneTimeAndCredentialLinks() {
        XCTAssertFalse(allows("https://app.example.com/auth/magic?email=a@b.c"))
        XCTAssertFalse(allows("https://example.com/reset-password?id=1"))
        XCTAssertFalse(allows("https://example.com/account/verify-email/abc"))
        XCTAssertFalse(allows("https://news.example.com/unsubscribe/123"))
        XCTAssertFalse(allows("https://example.com/login?next=/"))
        XCTAssertFalse(allows("https://example.com/invite/abc"))
        XCTAssertFalse(allows("https://example.com/page?access_token=abc"))
        XCTAssertFalse(allows("https://example.com/page?code=abc"))
        XCTAssertFalse(allows("https://bucket.s3.amazonaws.com/file.pdf?X-Amz-Signature=abc"))
        XCTAssertFalse(allows("https://example.com/cb#access_token=abc"))
        XCTAssertFalse(allows("https://user:pass@example.com/"))
    }

    func testSkipsLocalNetworkAndOtherSchemes() {
        XCTAssertFalse(allows("http://localhost:3000/"))
        XCTAssertFalse(allows("http://192.168.0.1/admin"))
        XCTAssertFalse(allows("http://[::1]:8080/"))
        XCTAssertFalse(allows("http://nas.local/"))
        XCTAssertFalse(allows("http://intranet/wiki"))
        XCTAssertFalse(allows("ftp://example.com/file"))
        XCTAssertFalse(allows("file:///Users/me/doc.txt"))
        XCTAssertFalse(allows("clipbara://open"))
    }
}
