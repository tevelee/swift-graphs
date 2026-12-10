#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Graphs
    import PropertyBased
    import Testing

    /// Writing a graph, reading it back and writing it again must reproduce the first output.
    @Suite(.replaySeed)
    struct SerializationProperties {

        @Test func structuralRoundTripsReproduceTheirOutput() async throws {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let graph = Built(spec).graph
                roundTrip("JSON", graph, spec, write: .json(prettyPrint: true, includeMetadata: true), read: .json())
                roundTrip("GraphML", graph, spec, write: .graphML(directed: true, includeSchema: true), read: .graphML())
                roundTrip("DOT", graph, spec, write: .dot(directed: true, graphName: "G"), read: .dot())
            }
        }

        private func roundTrip<W: SerializationFormat, R: DeserializationFormat>(
            _ name: String,
            _ graph: AdjacencyList,
            _ spec: GraphSpec,
            write: W,
            read: R
        ) where W.G == AdjacencyList, R.G == AdjacencyList {
            let formatter = GraphFormatter()
            do {
                let text = try formatter.string(from: graph, using: write)
                var restored = AdjacencyList()
                try formatter.read(text, using: read, into: &restored)
                #expect(restored.vertexCount == spec.vertexCount, "\(name) vertex count")
                #expect(restored.edgeCount == spec.arcs.count, "\(name) edge count")
                let again = try formatter.string(from: restored, using: write)
                #expect(again == text, "\(name) output changes after a round trip")
            } catch {
                Issue.record("\(name) round trip threw \(error)")
            }
        }
    }
#endif
