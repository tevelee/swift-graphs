#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Graphs
    import Testing

    struct SendableFormatTests {
        // Each task owns its graph, including these mutable vertex values.
        private final class Station: Codable, LosslessStringConvertible {
            var description: String
            init(_ name: String) { description = name }
        }

        private typealias Network = KeyedGraph<Int, Station, Int>
        private static let formatter = GraphFormatter()
        private static let json = JSONFormat<Network>(prettyPrint: false)
        private static let graphML = GraphMLFormat<Network>(includeSchema: false)

        @Test func tasksShareFormatSettingsAndKeepTheirOwnGraphs() async throws {
            try await withThrowingTaskGroup(of: Void.self) { group in
                for index in 0 ..< 8 {
                    group.addTask {
                        let name = "Station \(index)"
                        var graph = Network()
                        graph[index] = Station(name)
                        graph.addEdge(from: index, to: index, value: index)

                        func check<F: KeyedDeserializationFormat>(_ format: F) throws where F.G == Network {
                            let data = try Self.formatter.format(graph, using: format)
                            var copy = Network()
                            try Self.formatter.read(data, using: format, into: &copy)
                            #expect(copy[index]?.description == name)
                            #expect(copy[from: index, to: index] == index)
                        }
                        try check(Self.json)
                        try check(Self.graphML)
                    }
                }
                try await group.waitForAll()
            }
        }
    }
#endif
