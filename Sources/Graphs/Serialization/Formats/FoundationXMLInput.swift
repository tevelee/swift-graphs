#if (!GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION) && canImport(FoundationXML)
    import Foundation

    /// Finds input that stops the process in FoundationXML, the XML parser on Linux.
    ///
    /// It force-unwraps names that are not valid UTF-8. It also reads a null pointer for a processing instruction without
    /// text, and for a declaration that leaves out a value.
    enum FoundationXMLInput {
        /// Why the parser can't take this file, or `nil` if it can.
        static func problem(in data: Data) -> String? {
            guard let text = decode(data) else { return "The text is not valid in its encoding" }
            let markup = scan(text)
            if markup.hasInstructionWithoutText { return "Processing instructions without text are not supported" }
            if markup.hasDocumentType, hasUnsupportedDeclaration(text) { return "The file declares attributes, notations or entities that are not supported" }
            return nil
        }

        /// Whether a document type declares an attribute without a default, a notation, an unparsed entity, or an entity that hides an
        /// instruction behind a character reference.
        ///
        /// Each pattern matches a few characters only, because a regular expression fails if it matches too much text.
        private static func hasUnsupportedDeclaration(_ text: String) -> Bool {
            func has(_ pattern: String) -> Bool { text.range(of: pattern, options: .regularExpression) != nil }
            return has("<!NOTATION")
                || has("<!ATTLIST") && has("#IMPLIED|#REQUIRED")
                || has("<!ENTITY") && has(#"["'\s]NDATA\s|((&#|0{9})0{0,9}60|(&#[xX]|0{9})0{0,9}3[cC]);(\?|&#)"#)
        }

        private static func decode(_ data: Data) -> String? {
            let encodings: [([UInt8], String.Encoding)] = [
                ([0xFF, 0xFE], .utf16LittleEndian), ([0x3C, 0, 0x3F, 0], .utf16LittleEndian),
                ([0xFE, 0xFF], .utf16BigEndian), ([0, 0x3C, 0, 0x3F], .utf16BigEndian),
                ([0x3C, 0, 0, 0], .utf32LittleEndian), ([0, 0, 0, 0x3C], .utf32BigEndian),
            ]
            if let (_, encoding) = encodings.first(where: { data.starts(with: $0.0) }) { return String(data: data, encoding: encoding) }
            // The parser converts any other encoding that the declaration names. Latin-1 shows the markup of all of them.
            // It assumes UTF-8 if any part of the declaration is damaged.
            let declaration =
                #"^<\?xml[ \t\r\n]+version[ \t\r\n]*=[ \t\r\n]*(["'])1\.[0-9]+\1[ \t\r\n]+"#
                + #"encoding[ \t\r\n]*=[ \t\r\n]*(["'])(?![Uu][Tt][Ff])[A-Za-z][A-Za-z0-9._-]*\2"#
            let isUTF8 = latin1(data.prefix(256)).range(of: declaration, options: .regularExpression) == nil
            return isUTF8 ? String(data: data, encoding: .utf8) : latin1(data)
        }

        /// Each byte is one of the first 256 characters. In Swift 6.0, Foundation refuses Latin-1 text with a line break.
        private static func latin1(_ data: Data) -> String {
            String(decoding: data.lazy.map(UInt16.init), as: UTF16.self)
        }

        /// Whether the text has an instruction like `<?name?>`, and whether it has a document type declaration before that.
        private static func scan(_ text: String) -> (hasInstructionWithoutText: Bool, hasDocumentType: Bool) {
            // Markup in a comment or in CDATA is text. An entity can contain the start of a comment, so nothing is skipped
            // after a document type declaration.
            let sections = [("<!--", "-->"), ("<![CDATA[", "]]>"), ("<?", "?>")].map { (Array($0.utf8), Array($1.utf8)) }
            let documentType = Array("<!DOCTYPE".utf8)
            let (open, exclamation, question) = (UInt8(ascii: "<"), UInt8(ascii: "!"), UInt8(ascii: "?"))
            var hasDocumentType = false
            var text = text
            return text.withUTF8 { bytes in
                var index = 0
                while index + 1 < bytes.count {
                    guard bytes[index] == open, bytes[index + 1] == exclamation || bytes[index + 1] == question else {
                        index += 1
                        continue
                    }
                    let rest = bytes[index...]
                    if rest.starts(with: "<?".utf8) {
                        let end = rest.dropFirst(2).firstIndex { " \t\r\n?".utf8.contains($0) }
                        if let end, bytes[end...].starts(with: "?>".utf8) { return (true, hasDocumentType) }
                    }
                    if rest.starts(with: documentType) { hasDocumentType = true }
                    index += 2
                    guard !hasDocumentType, let (start, end) = sections.first(where: { rest.starts(with: $0.0) }) else { continue }
                    // The parser stops at a section without an end.
                    let content = rest.dropFirst(start.count)
                    guard let next = content.indices.first(where: { bytes[$0...].starts(with: end) }) else { break }
                    index = next + end.count
                }
                return (false, hasDocumentType)
            }
        }
    }
#endif
