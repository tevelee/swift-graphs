#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import Testing

    private enum Number<T: FixedWidthInteger & Codable & Sendable>: VertexProperty, SerializableProperty {
        static var defaultValue: T { 0 }
        static var name: String { "number" }
    }

    struct JSONLiteralTests {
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
