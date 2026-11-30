/// Decides whether a text clip is shown in a monospaced font. The card and
/// the Quick Look preview share it so a clip doesn't switch fonts when it is
/// previewed. The preview used to have its own list that included "if " and
/// "for ", which turned ordinary sentences monospaced in the preview only.
enum CodeTextDetector {
    static let indicators = ["func ", "var ", "let ", "class ", "import ", "def ", "return ",
                             "{", "}", "=>", "->", "();", "//", "/*"]

    /// Only the start of the text is checked so long clips stay cheap.
    static let sampleLength = 900

    static func looksLikeCode(_ text: String) -> Bool {
        let sample = text.prefix(sampleLength)
        return indicators.contains { sample.contains($0) }
    }
}
