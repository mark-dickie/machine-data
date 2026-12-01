/// Turns text handed back by the C readings into Swift text.
enum CText {
    /// Text held in a fixed-size field of a C struct.
    static func string<Field>(inField field: Field) -> String {
        withUnsafeBytes(of: field) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
    }

    static func string(in characters: [CChar]) -> String {
        String(decoding: characters.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}
