import Graphs
import Testing

struct InlineGraphNeighborsTests {
    @Test func keepsVertexAndNeighborOrderIncludingDestinationOnlyVertices() {
        var queried: [String] = []
        let graph = InlineGraph(vertices: ["a", "isolated", "b", "a"]) { vertex -> [String] in
            queried.append(vertex)
            return vertex == "a" ? ["c", "b", "a", "c"] : []
        }
        #expect(queried == ["a", "isolated", "b"])
        #expect(Array(graph.vertices()) == ["a", "isolated", "b", "c"])
        #expect(Array(graph.successors(of: "a")) == ["c", "b", "a", "c"])
        #expect(graph.outDegree(of: "isolated") == 0)
        #expect(graph.outDegree(of: "c") == 0)
        #expect(graph.edgeCount == 4)
    }

    @Test func appendedSinksDoNotBecomeSourcesDuringTableGrowth() {
        let vertices = [3, 1, 3, 2]
        var queried: [Int] = []
        let graph = InlineGraph(vertices: AnyIterator(vertices.makeIterator())) { source in
            queried.append(source)
            return AnyIterator((source == 3 ? Array(4 ..< 1_028) : [1, source, 4]).makeIterator())
        }
        #expect(queried == [3, 1, 2])
        #expect(Array(graph.vertices()) == [3, 1, 2] + Array(4 ..< 1_028))
        #expect(Array(graph.successors(of: 3)) == Array(4 ..< 1_028))
        #expect(Array(graph.successors(of: 1)) == [1, 1, 4])
        #expect(Array(graph.successors(of: 2)) == [1, 2, 4])
    }

    @Test func equalSourceKeysKeepTheFirstRepresentative() {
        final class Key: Hashable {
            let id: Int
            init(_ id: Int) { self.id = id }
            static func == (lhs: Key, rhs: Key) -> Bool { lhs.id == rhs.id }
            func hash(into hasher: inout Hasher) { hasher.combine(id) }
        }

        let first = Key(1)
        let second = Key(2)
        var queried: [Key] = []
        let graph = InlineGraph(vertices: [first, second, Key(1)]) { source in
            queried.append(source)
            return [Key(1)]
        }
        #expect(queried.count == 2)
        #expect(queried.first === first)
        #expect(graph.vertices().first === first)
        #expect(graph.vertices().last === second)
        #expect(graph.outDegree(of: first) == 1)
    }

    @Test func registeringAndFillingIsolatedRowsAvoidsRepeatedLookups() {
        final class Key: Hashable {
            var hashes = 0
            static func == (lhs: Key, rhs: Key) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                hashes += 1
                hasher.combine(ObjectIdentifier(self))
            }
        }

        let vertices = (0 ..< 128).map { _ in Key() }
        let graph = InlineGraph(vertices: vertices) { source -> [Key] in
            // Earlier keys can be rehashed as the table grows. The final key
            // has no subsequent insertions to trigger another lookup.
            if source === vertices.last { #expect(source.hashes <= 1) }
            source.hashes = 0
            return []
        }
        #expect(graph.vertexCount == vertices.count)
        #expect(vertices.allSatisfy { $0.hashes == 0 })
    }

    @Test func emptyVertexListDoesNotCallNeighbors() {
        let graph = InlineGraph(vertices: [Int]()) { vertex in
            Issue.record("Unexpected vertex \(vertex)")
            return [vertex]
        }
        #expect(graph.vertexCount == 0)
    }
}
