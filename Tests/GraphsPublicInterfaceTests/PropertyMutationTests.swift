import Graphs
import Testing

struct PropertyMutationTests {
    private enum Labels: VertexProperty, EdgeProperty {
        static let defaultValue: [Int]? = [1]
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
        @Test func configureVerticesInTheirDeclaredPartitions() {
            enum Available: EdgeProperty { static let defaultValue = true }
            var shifts = BipartiteAdjacencyList().withEdgeProperty(for: Available.self) { _, _ in true }
            var calls = 0
            let worker = shifts.addVertex(to: .left) {
                calls += 1
                $0[Labels.self]?.append(2)
            }
            let shift = shifts.addVertex(
                to: .right,
                configure: {
                    calls += 1
                    $0[Labels.self] = nil
                }
            )
            #expect(calls == 2)
            #expect(Array(shifts.leftPartition()) == [worker])
            #expect(Array(shifts.rightPartition()) == [shift])
            #expect(shifts[worker][Labels.self] == [1, 2])
            #expect(shifts[shift][Labels.self] == nil)
        }
    #endif

    @Test func nestedMutationDistinguishesStoredNilFromAMissingProperty() throws {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let inserted = graph.addEdge(from: a, to: b)
        let edge = try #require(inserted)
        graph[a][Labels.self] = nil
        graph[a][Labels.self]?.append(2)
        graph[b][Labels.self]?.append(3)
        graph[edge][Labels.self]?.append(4)
        #expect(graph[a][Labels.self] == nil)
        #expect(graph[b][Labels.self] == [1, 3])
        #expect(graph[edge][Labels.self] == [1, 4])
    }

    @Test func throwingMutationRestoresTheChangedPropertyAndItsNeighbors() throws {
        enum Other: VertexProperty, EdgeProperty { static let defaultValue = 0 }
        enum Stop: Error { case requested }
        func update(_ row: inout [Int]?) throws {
            row?.append(3)
            throw Stop.requested
        }

        var graph = AdjacencyList()
        let vertex = graph.addVertex()
        let inserted = graph.addEdge(from: vertex, to: vertex)
        let edge = try #require(inserted)
        graph[vertex][Other.self] = 4
        graph[edge][Other.self] = 5
        graph[vertex][Labels.self] = [1]
        graph[edge][Labels.self] = [2]
        #expect(throws: Stop.requested) { try update(&graph[vertex][Labels.self]) }
        #expect(throws: Stop.requested) { try update(&graph[edge][Labels.self]) }
        #expect(graph[vertex][Labels.self] == [1, 3])
        #expect(graph[edge][Labels.self] == [2, 3])
        #expect(graph[vertex][Other.self] == 4)
        #expect(graph[edge][Other.self] == 5)
    }

    #if compiler(>=6.2)
        private struct Row: Sendable {
            private final class Buffer: Sendable {}
            private var buffer = Buffer()
            var copies = 0
            var values: [Int] = []

            mutating func append(_ value: Int) {
                if !isKnownUniquelyReferenced(&buffer) {
                    copies += 1
                    buffer = Buffer()
                }
                values.append(value)
            }
        }

        private enum History: VertexProperty, EdgeProperty {
            static var defaultValue: Row { Row() }
        }

        @Test func graphPropertiesOnlyCopyWhenDetachingFromASnapshot() throws {
            var graph = AdjacencyList()
            let vertex = graph.addVertex()
            let inserted = graph.addEdge(from: vertex, to: vertex)
            let edge = try #require(inserted)
            checkPropertyCopies(in: &graph, vertex: vertex, edge: edge)
        }

        @Test func matrixPropertiesOnlyCopyWhenDetachingFromASnapshot() throws {
            var graph = AdjacencyMatrix()
            let vertex = graph.addVertex()
            let inserted = graph.addEdge(from: vertex, to: vertex)
            let edge = try #require(inserted)
            checkPropertyCopies(in: &graph, vertex: vertex, edge: edge)
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
            @Test func bipartitePropertiesOnlyCopyWhenDetachingFromASnapshot() throws {
                var graph = BipartiteAdjacencyList()
                let left = graph.addVertex(to: .left)
                let right = graph.addVertex(to: .right)
                let inserted = graph.addEdge(from: left, to: right)
                let edge = try #require(inserted)
                checkPropertyCopies(in: &graph, vertex: left, edge: edge)
                #expect(graph[right][History.self].values.isEmpty)
            }
        #endif

        private func checkPropertyCopies<G: MutablePropertyGraph>(
            in graph: inout G,
            vertex: G.VertexDescriptor,
            edge: G.EdgeDescriptor
        ) {
            for i in 0 ..< 32 {
                graph[vertex][History.self].append(i)
                graph[edge][History.self].append(-i)
            }
            let snapshot = graph
            for i in 32 ..< 64 {
                graph[vertex][History.self].append(i)
                graph[edge][History.self].append(-i)
            }
            #expect(snapshot[vertex][History.self].copies == 0)
            #expect(snapshot[edge][History.self].copies == 0)
            #expect(graph[vertex][History.self].copies == 1)
            #expect(graph[edge][History.self].copies == 1)
            let originalEdgeValues: [Int] = (0 ..< 32).map { -$0 }
            let updatedEdgeValues: [Int] = (0 ..< 64).map { -$0 }
            #expect(snapshot[vertex][History.self].values == Array(0 ..< 32))
            #expect(snapshot[edge][History.self].values == originalEdgeValues)
            #expect(graph[vertex][History.self].values == Array(0 ..< 64))
            #expect(graph[edge][History.self].values == updatedEdgeValues)
        }
    #endif
}
