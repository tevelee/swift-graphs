#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import Testing

    struct SinglePassJSONTests {
        private struct Input: IncidenceGraph, VertexListGraph, EdgeListGraph {
            let jobs = AnyIterator([0, 1, 2, 3].makeIterator())
            let links = AnyIterator([0, 1, 2].makeIterator())
            var vertexCount: Int { 4 }
            var edgeCount: Int { 3 }
            func vertices() -> AnyIterator<Int> { jobs }
            func edges() -> AnyIterator<Int> { links }
            func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [0, 1, 2] : [] }
            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { edge == 2 ? 3 : 1 }
        }

        @Test(arguments: [true, false])
        func metadataCountsTheWrittenRows(metadata: Bool) throws {
            let selection = Input().filterVertices { $0 != 3 }
            let data = try GraphFormatter().format(selection, using: .json(includeMetadata: metadata, directed: true))
            let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
            let vertices = try #require(json["vertices"] as? [[String: String]])
            let edges = try #require(json["edges"] as? [[String: String]])
            #expect(vertices.map { $0["id"] } == ["0", "1", "2"])
            #expect(edges == Array(repeating: ["source": "0", "target": "1"], count: 2))
            #expect(json["vertexCount"] as? Int == (metadata ? vertices.count : nil))
            #expect(json["edgeCount"] as? Int == (metadata ? edges.count : nil))
            #expect(json["directed"] as? Bool == (metadata ? true : nil))
        }
    }
#endif
