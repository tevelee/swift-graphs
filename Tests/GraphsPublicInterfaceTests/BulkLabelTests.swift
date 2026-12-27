import Graphs
import Testing

private enum Station: VertexProperty { static let defaultValue: Int? = -1 }
private enum Line: EdgeProperty { static let defaultValue = 0 }

extension VertexProperties {
    fileprivate var station: Int? {
        get { self[Station.self] }
        set { self[Station.self] = newValue }
    }
}

struct BulkLabelTests {
    @Test func labelsDoNotRequireWritableEdgeProperties() {
        var graph = AdjacencyList().withEdgeProperty(for: Line.self) { _, _ in 7 }
        let first = graph.addEdges(providing: \.station, edges: [(8, 1), (8, nil)])
        let second = graph.addEdges(providing: \.station) { (8, 1) }

        #expect(first.count == 3)
        #expect(second.count == 2)
        #expect(first[8] != second[8])
        #expect(graph.vertices().map { graph[$0].station } == [8, 1, nil, 8, 1])
        #expect(graph.edges().map { graph[$0][Line.self] } == [7, 7, 7])
    }

    @Test func arrayAndBuilderCreateStationsInFirstEncounterOrder() {
        let edges: [(source: Int?, destination: Int?)] = [
            (8, nil), (nil, 2), (8, nil), (2, 2), (4, 9), (1, 7), (0, 3), (6, 5),
        ]
        let expected: [Int?] = [8, nil, 2, 4, 9, 1, 7, 0, 3, 6, 5]
        var list = AdjacencyList()
        list.addEdges(providing: \.station, edges: edges)
        #expect(list.vertices().map { list[$0].station } == expected)
        #expect(list.edges().map { list[list.source(of: $0)!].station } == edges.map(\.source))
        #expect(list.edges().map { list[list.destination(of: $0)!].station } == edges.map(\.destination))

        var matrix = AdjacencyMatrix()
        matrix.addEdges(providing: \.station) {
            for edge in edges { edge }
        }
        #expect(matrix.vertices().map { matrix[$0].station } == expected)
        #expect(matrix.edgeCount == edges.count - 1)
    }

    @Test func configurationFollowsInputOrderAndLabelsBelongToOneBatch() {
        var graph = AdjacencyList()
        graph.addEdges(providing: \.station, edges: [(8, 1)])
        var calls: [Int] = []
        let edges: [(source: Int?, destination: Int?, configure: (inout EdgePropertyValues) -> Void)] =
            [(8, 5), (8, 5), (5, 5), (3, 6), (0, 9), (3, 2)].enumerated().map { index, pair in
                (
                    pair.0, pair.1,
                    { properties in
                        calls.append(index)
                        properties[Line.self] = index + 1
                    }
                )
            }
        graph.addEdges(providing: \.station) {
            for edge in edges { edge }
        }
        #expect(graph.vertices().map { graph[$0].station } == [8, 1, 8, 5, 3, 6, 0, 9, 2])
        #expect(calls == Array(edges.indices))
        #expect(graph.edges().map { graph[$0][Line.self] } == [0, 1, 2, 3, 4, 5, 6])
    }

    @Test func everyFormReturnsTheVertexOfEachLabel() {
        var list = AdjacencyList()
        let first = list.addEdges(providing: \.station, edges: [(8, 1), (1, nil), (8, 1)])
        #expect(first.count == 3)
        #expect(first.allSatisfy { label, vertex in list[vertex].station == label })

        // The returned vertices connect a later edge to the same stations.
        if let source = first[nil], let destination = first[8] {
            list.addEdge(from: source, to: destination)
        }
        #expect(list.vertexCount == 3)
        #expect(list.edgeCount == 4)

        let built = list.addEdges(providing: \.station) { (8, 2) }
        #expect(built[8] != first[8])
        #expect(Set(built.keys) == [8, 2])

        let configured = list.addEdges(providing: \.station, edges: [(5, 6, { $0[Line.self] = 7 })])
        #expect(configured[5].map { list.outgoingEdges(of: $0).map { list[$0][Line.self] } } == [7])

        var matrix = AdjacencyMatrix()
        let stations = matrix.addEdges(providing: \.station) {
            (source: 3, destination: 4, configure: { (properties: inout EdgePropertyValues) in properties[Line.self] = 1 })
        }
        #expect(stations.allSatisfy { label, vertex in matrix[vertex].station == label })
    }

    @Test func anEmptyBatchReturnsNoVertices() {
        var graph = AdjacencyList()
        let none: [(source: Int?, destination: Int?)] = []
        #expect(graph.addEdges(providing: \.station, edges: none).isEmpty)
        #expect(graph.vertexCount == 0)
    }

    @Test func aNilDescriptorIsRegisteredOnceAndRejectedEdgesSkipConfiguration() {
        struct Network: MutableVertexPropertyGraph, MutableEdgePropertyGraph {
            typealias VertexDescriptor = Int?
            typealias EdgeDescriptor = Int
            var stations: [Int?: VertexPropertyValues] = [:]
            var lines: [Int: EdgePropertyValues] = [:]
            var attempts: [[Int?]] = []
            var counts: [Int] = []

            mutating func addVertex() -> Int? { stations.isEmpty ? nil : stations.count }
            mutating func addEdge(from source: Int?, to destination: Int?) -> Int? {
                counts.append(stations.count)
                attempts.append([source, destination])
                return source == destination ? nil : attempts.count
            }
            mutating func remove(vertex: Int?) { stations[vertex] = nil }
            mutating func remove(edge: Int) { lines[edge] = nil }
            subscript(vertex: Int?) -> VertexPropertyValues {
                get { stations[vertex] ?? .init() }
                set { stations[vertex] = newValue }
            }
            subscript(edge: Int) -> EdgePropertyValues {
                get { lines[edge] ?? .init() }
                set { lines[edge] = newValue }
            }
        }
        var graph = Network()
        var configured: [Int] = []
        graph.addEdges(
            providing: \.station,
            edges: [
                (3, 5, { _ in configured.append(1) }),
                (3, 3, { _ in configured.append(2) }),
                (9, 3, { _ in configured.append(3) }),
            ]
        )
        #expect(graph[nil].station == 3)
        #expect(graph.attempts == [[nil, 1], [nil, nil], [2, nil]])
        #expect(graph.counts == [3, 3, 3])
        #expect(configured == [1, 3])
    }
}
