#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import Testing

    struct ImportPropertySelectionTests {
        private enum Visits: VertexProperty, SerializableProperty {
            static let defaultValue = 0
            static let name = "count"
        }

        private enum Rides: EdgeProperty, SerializableProperty {
            static let defaultValue = 0
            static let name = "count"
        }

        @Test func aSharedListReadsOnlyTheRequestedJSONObjects() throws {
            let formatter = GraphFormatter()
            let edgeOnly = #"{"vertices":[{"id":"a","properties":null}],"edges":[{"source":"a","target":"a","properties":{"count":7}}]}"#
            let vertexOnly = #"{"vertices":[{"id":"a","properties":{"count":5}}],"edges":[{"source":"a","target":"a","properties":false}]}"#
            var graph = AdjacencyList()
            let edges: [any GraphProperty.Type] = [Rides.self]
            let vertices: [any GraphProperty.Type] = [Visits.self]
            try formatter.read(edgeOnly, using: .json(), into: &graph, vertexProperties: edges, edgeProperties: edges)
            try formatter.read(vertexOnly, using: .json(), into: &graph, vertexProperties: vertices, edgeProperties: vertices)
            #expect(graph.vertices().map { graph[$0][Visits.self] } == [0, 5])
            #expect(graph.edges().map { graph[$0][Rides.self] } == [7, 0])

            #expect(throws: SerializationError.self) {
                try formatter.read(vertexOnly, using: .json(), into: &graph, edgeProperties: edges)
            }
            #expect(graph.vertexCount == 2 && graph.edgeCount == 2)
        }

        private enum Count: VertexProperty, EdgeProperty, SerializableProperty {
            static let defaultValue = 0
            @TaskLocal static var onName: (@Sendable () -> Void)?
            static var name: String {
                onName?()
                return "count"
            }
        }

        @Test func namesAreResolvedOncePerTypeAndDomain() async throws {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0[Visits.self] = 4 }
            let b = graph.addVertex { $0[Visits.self] = 6 }
            graph.addEdge(from: a, to: b) { $0[Rides.self] = 2 }
            graph.addEdge(from: a, to: b) { $0[Rides.self] = 3 }

            func check<F: PropertySerializationFormat & PropertyDeserializationFormat>(_ format: F) async throws where F.G == AdjacencyList {
                let data = try format.serialize(graph, vertexProperties: [Visits.self], edgeProperties: [Rides.self])
                try await confirmation(expectedCount: 2) { observed in
                    var copy = AdjacencyList()
                    let fields: [any GraphProperty.Type] = [Count.self, Visits.self, Count.self, Rides.self]
                    let record: @Sendable () -> Void = { observed() }
                    try Count.$onName.withValue(record) {
                        try format.deserialize(data, into: &copy, vertexProperties: fields, edgeProperties: fields)
                    }
                    #expect(copy.vertices().map { copy[$0][Count.self] } == [4, 6])
                    #expect(copy.vertices().map { copy[$0][Visits.self] } == [4, 6])
                    #expect(copy.edges().map { copy[$0][Count.self] } == [2, 3])
                    #expect(copy.edges().map { copy[$0][Rides.self] } == [2, 3])
                }
            }

            try await check(.json())
            try await check(.dot())
        }
    }
#endif
