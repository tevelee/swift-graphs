#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import Testing

    struct SerializationFailureTests {
        private struct Incomplete: VertexListGraph, EdgeListGraph, IncidenceGraph {
            let missingSource: Bool

            func vertices() -> [Int] { [0] }
            func edges() -> [SimpleEdge<Int>] { [.init(source: 0, destination: 0)] }
            func outgoingEdges(of vertex: Int) -> [SimpleEdge<Int>] { edges() }
            func source(of edge: SimpleEdge<Int>) -> Int? { missingSource ? nil : edge.source }
            func destination(of edge: SimpleEdge<Int>) -> Int? { missingSource ? edge.destination : nil }
        }

        @Test(arguments: [true, false])
        func missingEndpointIdentifiesTheGraphProblem(missingSource: Bool) throws {
            let graph = Incomplete(missingSource: missingSource)
            func check<F: SerializationFormat>(_ format: F) throws where F.G == Incomplete {
                do {
                    _ = try GraphFormatter().format(graph, using: format)
                    Issue.record("Wrote an edge without both endpoints")
                } catch let error as SerializationError {
                    guard case .missingDescriptorIdentifier = error else { throw error }
                    #expect(error.localizedDescription.contains("source"))
                    #expect(error.localizedDescription.contains("destination"))
                }
            }

            try check(.dot())
            try check(.json())
            try check(.graphML())
        }

        @Test func foundationReportsTheReasonAfterTypeErasure() {
            struct Failure: Error {}
            let failures: [SerializationError] = [
                .missingDescriptorIdentifier, .unsupportedPropertyType("Station"),
                .encodingFailed(Failure()), .invalidFormat("duplicate vertex id 'a'"), .unknownVertexReference("b"),
            ]
            for failure in failures {
                let error: any Error = failure
                #expect(error.localizedDescription == failure.description)
                #expect((error as NSError).localizedDescription == failure.description)
            }
        }

        private struct Stop: LosslessStringConvertible, Equatable, Sendable {
            let description: String

            init?(_ description: String) {
                guard description.hasPrefix("ST-") else { return nil }
                self.description = description
            }
        }

        private enum Platform: VertexProperty {
            static let defaultValue: Stop? = nil
        }

        @Test func aSupportedTypeCanRejectMalformedText() throws {
            let formatter = GraphFormatter()
            var graph = KeyedGraph<String, Stop, NoValue>()
            try formatter.read(#"digraph { a [value="ST-1"] }"#, using: .dot(), into: &graph)
            #expect(graph["a"] == Stop("ST-1"))
            do {
                try formatter.read(#"digraph { b [value="wrong"] }"#, using: .dot(), into: &graph)
                Issue.record("Accepted a malformed stop")
            } catch SerializationError.invalidFormat(let detail) {
                #expect(detail.contains("vertex 'b'"))
                #expect(detail.contains("Stop"))
            }
            #expect(Array(graph.vertices()) == ["a"])

            var stops = AdjacencyList()
            let vertex = stops.addVertex()
            let xml = #"<graphml><graph><node id="a"><data key="Platform">wrong</data></node></graph></graphml>"#
            do {
                try formatter.read(xml, using: .graphML(), into: &stops, vertexProperties: [Platform.self])
                Issue.record("Accepted a malformed optional property")
            } catch SerializationError.invalidFormat(let detail) {
                #expect(detail.contains("Platform"))
                #expect(detail.contains("Stop"))
            }
            #expect(Array(stops.vertices()) == [vertex])
        }

        private struct Alias: LosslessStringConvertible, Decodable {
            let description: String

            init?(_ description: String) {
                guard description.hasPrefix("ST-") else { return nil }
                self.description = description
            }

            init(from decoder: any Decoder) throws {
                description = "ST-" + (try decoder.singleValueContainer().decode(String.self))
            }
        }

        @Test func aDecoderCanAcceptAnotherSpelling() throws {
            var graph = KeyedGraph<String, Alias, NoValue>()
            try GraphFormatter().read(#"digraph { a [value="1"]; b [value="ST-2"] }"#, using: .dot(), into: &graph)
            #expect(graph["a"]?.description == "ST-1")
            #expect(graph["b"]?.description == "ST-2")
        }
    }
#endif
