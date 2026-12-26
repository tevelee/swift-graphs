#if (!GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION) && !canImport(FoundationXML)
    import Foundation

    /// Apple's XMLParser treats U+FEFF at the start of an attribute or a chunk of text
    /// as a file signature. Even an XML character reference can start such a chunk.
    struct GraphMLByteOrderMarks {
        let data: Data
        private let token: String

        private static let characterNumber = "(?:0*65279|x0*[fF][eE][fF][fF])"

        init?(_ input: Data) {
            let encoding = Self.encoding(of: input)
            let mark = "\u{FEFF}".data(using: encoding) ?? Data()
            guard let reference = "&#".data(using: encoding) else { return nil }
            let start = input.starts(with: mark) ? mark.count : 0
            let body = input.dropFirst(start)
            guard (!mark.isEmpty && body.range(of: mark) != nil) || body.range(of: reference) != nil,
                let text = String(data: body, encoding: encoding), text.data(using: encoding) == body,
                text.range(of: "\u{FEFF}|&#\(Self.characterNumber);", options: .regularExpression) != nil
            else { return nil }

            // Use a fresh token for each file, as in the JSON reader.
            let token = UUID().uuidString
            // A reference starts with an encoded underscore. XMLParser expands it in
            // ordinary text but leaves it alone in CDATA, preserving the original spelling.
            let escaped = text.replacingOccurrences(of: "\u{FEFF}", with: "_\(token)_", options: .literal)
                .replacingOccurrences(of: "&#(\(Self.characterNumber));", with: "&#95;\(token)#$1;", options: .regularExpression)
            guard let bytes = escaped.data(using: encoding) else { return nil }
            self.data = input.prefix(start) + bytes
            self.token = token
        }

        /// Wait until a whole value is available, since a callback can split a token.
        func restore(_ value: String) -> String {
            guard value.contains(token) else { return value }
            return value.replacingOccurrences(of: "_\(token)(?:_|#\(Self.characterNumber);)", with: "\u{FEFF}", options: .regularExpression)
                .replacingOccurrences(of: "&#95;\(token)#", with: "&#", options: .literal)
        }

        private static func encoding(of input: Data) -> String.Encoding {
            let open = UInt8(ascii: "<")
            let prefix = Array(input.prefix(4))
            if prefix == [0xFF, 0xFE, 0, 0] || prefix == [open, 0, 0, 0] { return .utf32LittleEndian }
            if prefix == [0, 0, 0xFE, 0xFF] || prefix == [0, 0, 0, open] { return .utf32BigEndian }
            if prefix.starts(with: [0xFF, 0xFE]) || prefix.starts(with: [open, 0]) { return .utf16LittleEndian }
            if prefix.starts(with: [0xFE, 0xFF]) || prefix.starts(with: [0, open]) { return .utf16BigEndian }
            // In legacy encodings even bytes EF BB BF can be ordinary letters.
            guard input.starts(with: "<?xml".utf8) else { return .utf8 }
            guard let declaration = String(bytes: input.prefix(while: { $0 != UInt8(ascii: ">") }), encoding: .utf8),
                let range = declaration.range(of: #"encoding\s*=\s*['"][A-Za-z0-9._-]+"#, options: .regularExpression),
                let name = declaration[range].split(whereSeparator: { $0 == "'" || $0 == "\"" }).last
            else { return .utf8 }
            let encoding = CFStringConvertIANACharSetNameToEncoding(String(name) as CFString)
            guard encoding != kCFStringEncodingInvalidId else { return .utf8 }
            return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(encoding))
        }
    }
#endif
