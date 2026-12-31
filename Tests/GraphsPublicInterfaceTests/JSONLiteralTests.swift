#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import Testing

    private enum Number<T: FixedWidthInteger & Codable & Sendable>: VertexProperty, SerializableProperty {
        static var defaultValue: T { 0 }
        static var name: String { "number" }
    }

    struct JSONLiteralTests {
        @Test func signedZerosSurviveStoredValues() throws {
            let formatter = GraphFormatter()
            let weights: [Double] = [-0.0, 0.0, -0.25]
            var graph = KeyedGraph<String, [Double], Float>()
            graph["-0"] = weights
            graph.addEdge(from: "-0", to: "-0", value: -0.0)
            let data = try formatter.format(graph, using: .json())
            var copy = KeyedGraph<String, [Double], Float>()
            try formatter.read(data, using: .json(), into: &copy)
            #expect(copy["-0"]?.map(\.bitPattern) == weights.map(\.bitPattern))
            #expect(copy[from: "-0", to: "-0"]?.sign == .minus)
        }

        @Test func onlyStandaloneNegativeZerosNeedADecimalPoint() throws {
            let id = "\u{FEFF}\"[-0,-0]\\"
            let document = #"{"vertices":[{"id":"\ufeff\"[-0,-0]\\","value":[-0,1e-0,2E-00,-0.5,-0e2,-0.0, -0 ]}]}"#
            let data = (Data([0]) + Data(document.utf8)).dropFirst()
            var graph = KeyedGraph<String, [Double], NoValue>()
            try GraphFormatter().read(data, using: .json(), into: &graph)
            let expected: [Double] = [-0.0, 1, 2, -0.5, -0.0, -0.0, -0.0]
            #expect(graph[id]?.map(\.bitPattern) == expected.map(\.bitPattern))
        }

        @Test func integersKeepTheirExactDecimalDigits() throws {
            func check<T: FixedWidthInteger & Codable & Sendable>(_ type: T.Type) throws {
                let key = Number<T>.self
                for value in [T.min, T(1), T.max] {
                    var graph = AdjacencyList()
                    graph.addVertex { $0[key] = value }
                    let formatter = GraphFormatter()
                    let text = try formatter.string(from: graph, using: .json(prettyPrint: false), vertexProperties: [key])
                    #expect(text.contains(#""properties":{"number":\#(value)}"#))
                    var copy = AdjacencyList()
                    try formatter.read(text, using: .json(), into: &copy, vertexProperties: [key])
                    #expect(copy.vertices().map { copy[$0][key] } == [value])
                }
            }

            try check(Int.self)
            try check(Int8.self)
            try check(Int16.self)
            try check(Int32.self)
            try check(Int64.self)
            try check(UInt.self)
            try check(UInt8.self)
            try check(UInt16.self)
            try check(UInt32.self)
            try check(UInt64.self)
        }

        // Text copied from a file can start with a byte order mark.
        @Test(arguments: ["\u{FEFF}", "\u{FEFF}\u{FEFF}a", "a\u{FEFF}b", "a\n\u{FEFF}b", "\\\u{FEFF}", "\"\u{FEFF}"])
        func byteOrderMarksInTextAreKept(text: String) throws {
            struct Label: Codable { var text: String }
            func scalars(_ text: String?) -> [UInt32]? { text?.unicodeScalars.map(\.value) }
            var graph = KeyedGraph<String, String, Label>()
            graph[""] = text
            graph[text] = "marked"
            graph.addEdge(from: text, to: "", value: Label(text: text))
            let formatter = GraphFormatter()
            var copy = KeyedGraph<String, String, Label>()
            try formatter.read(formatter.string(from: graph, using: .json()), using: .json(), into: &copy)
            #expect(copy.vertices().map(scalars) == [[], scalars(text)])
            #expect(scalars(copy[""]) == scalars(text))
            #expect(copy.edges().map { scalars(copy[$0].text) } == [scalars(text)])
        }

        // Other programs can write a mark as an escape. After an escaped backslash the same letters are text.
        @Test(arguments: [
            (#"\ufeff"#, "\u{FEFF}"), (#"\uFeFf\ufeffa"#, "\u{FEFF}\u{FEFF}a"), (#"\n\ufeff\u0301"#, "\n\u{FEFF}\u{0301}"),
            (#"\\ufeff"#, #"\ufeff"#), (#"\\\ufeff"#, "\\\u{FEFF}"), (#"\ufeae"#, "\u{FEAE}"),
        ])
        func escapedByteOrderMarksAreKept(escaped: String, text: String) throws {
            var graph = KeyedGraph<String, [String: [String?]], NoValue>()
            let document = #"{"vertices":[{"id":"a","value":{"\#(escaped)":["\#(escaped)",null,""]}}],"edges":[]}"#
            try GraphFormatter().read(document, using: .json(), into: &graph)
            let value = try #require(graph["a"]?.first)
            #expect(Array(value.key.unicodeScalars) == Array(text.unicodeScalars))
            #expect(value.value.map { $0.map { Array($0.unicodeScalars) } } == [Array(text.unicodeScalars), nil, []])
        }

        @Test(arguments: [
            (String.Encoding.utf16LittleEndian, [UInt8(0xFF), 0xFE]),
            (.utf16BigEndian, [0xFE, 0xFF]),
            (.utf32LittleEndian, [0xFF, 0xFE, 0, 0]),
            (.utf32BigEndian, [0, 0, 0xFE, 0xFF]),
        ])
        func wideJSONKeepsMarksInsideStrings(encoding: String.Encoding, signature: [UInt8]) throws {
            let document = #"""
                 {"vertices":[{"id":"id","value":"plain"},{"id":"\#u{FEFF}id","value":"\ufeffname"}],
                  "edges":[{"source":"\uFEFFid","target":"id","value":["\#u{FEFF}edge","\\ufeff"]}]}
                """#
            let bytes = try #require(document.data(using: encoding))
            for prefix in [Data(), Data(signature)] {
                // A caller may pass a slice of a larger buffer.
                let input = (Data([0]) + prefix + bytes).dropFirst()
                var graph = KeyedGraph<String, String, [String]>()
                try GraphFormatter().read(input, using: .json(), into: &graph)
                #expect(graph.vertices().elements == ["id", "\u{FEFF}id"])
                #expect(graph["\u{FEFF}id"] == "\u{FEFF}name")
                #expect(graph[from: "\u{FEFF}id", to: "id"] == ["\u{FEFF}edge", #"\ufeff"#])
            }
        }

        @Test func partialCodeUnitsDoNotAppendAGraph() throws {
            for encoding in [String.Encoding.utf16BigEndian, .utf16LittleEndian, .utf32BigEndian, .utf32LittleEndian] {
                let document = try #require(#"{"vertices":[{"id":"new"}]}"#.data(using: encoding))
                var graph = KeyedGraph<String, NoValue, NoValue>()
                graph.addVertex("original")
                #expect(throws: SerializationError.self) {
                    try GraphFormatter().read(document + Data([0]), using: .json(), into: &graph)
                }
                #expect(graph.vertices().elements == ["original"])
            }
        }

        // The bytes of a byte order mark also appear inside UTF-16 text.
        @Test func otherTextWithTheSameBytesIsUnchanged() throws {
            let formatter = GraphFormatter()
            let name = "\u{BBEF}\u{BF}\u{EFBB}\u{BF00}"
            let document = #"{"vertices":[{"id":"\#(name)"}],"edges":[]}"#
            for encoding in [String.Encoding.utf8, .utf16LittleEndian, .utf16BigEndian] {
                var graph = KeyedGraph<String, NoValue, NoValue>()
                try formatter.read(#require(document.data(using: encoding)), using: .json(), into: &graph)
                #expect(graph.vertices() == [name])
            }
            var graph = KeyedGraph<String, NoValue, NoValue>()
            let marked = Data([0xEF, 0xBB, 0xBF]) + Data(document.utf8)
            try formatter.read(marked, using: .json(), into: &graph)
            #expect(graph.vertices() == [name])
        }

        // Whatever stands in for a mark must not complete an escape that is cut off before it.
        @Test(arguments: ["\\\u{FEFF}", "\\u\u{FEFF}", "\\u004\u{FEFF}", #"\u004\ufeff"#])
        func unfinishedEscapesBeforeByteOrderMarksThrow(id: String) {
            var graph = KeyedGraph<String, NoValue, NoValue>()
            #expect(throws: SerializationError.self) {
                try GraphFormatter().read(#"{"vertices":[{"id":"\#(id)"}],"edges":[]}"#, using: .json(), into: &graph)
            }
        }

        @Test func optionalEdgeValuesDistinguishBooleansNumbersAndNull() throws {
            enum Count: EdgeProperty { static let defaultValue: UInt64? = nil }
            enum Flag: EdgeProperty { static let defaultValue: Bool? = nil }
            var graph = AdjacencyList()
            let vertex = graph.addVertex()
            graph.addEdge(from: vertex, to: vertex) {
                $0[Count.self] = 9_007_199_254_740_993
                $0[Flag.self] = false
            }
            graph.addEdge(from: vertex, to: vertex)
            let text = try GraphFormatter().string(from: graph, using: .json(prettyPrint: false), edgeProperties: [Count.self, Flag.self])
            #expect(text.contains(#""properties":{"Count":9007199254740993,"Flag":false}"#))
            #expect(text.contains(#""properties":{"Count":null,"Flag":null}"#))
        }
    }
#endif
