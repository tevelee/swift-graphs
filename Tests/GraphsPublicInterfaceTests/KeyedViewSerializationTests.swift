#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Graphs
    import Testing

    struct KeyedViewSerializationTests {
        @Test func optionalValuesSurviveSelectionAndMemoization() throws {
            var graph = KeyedGraph<Int, String?, NoValue>()
            graph[1] = .some(nil)
            graph[2] = "park"
            graph[3] = "hidden"
            let view = graph.induced(by: [2, 1]).memoized()
            let formatter = GraphFormatter()
            let data = try formatter.format(view, using: .json())
            var copy = KeyedGraph<Int, String?, NoValue>()
            try formatter.read(data, using: .json(), into: &copy)
            #expect(copy.vertices().elements == [2, 1])
            #expect(copy[1] == .some(nil))
            #expect(copy[2] == .some("park"))
        }

        @Test func aViewWithoutValuesKeepsTheSameEncoding() throws {
            var graph = KeyedGraph<Int, NoValue, NoValue>()
            graph.addVertex(0)
            let formatter = GraphFormatter()
            let view = graph.filterEdges { _ in true }
            let original = try formatter.format(graph, using: .json())
            let selection = try formatter.format(view, using: .json())
            #expect(selection == original)
        }

        @Test(arguments: ["json", "dot", "graphML"])
        func aSelectionKeepsVertexAndEdgeValues(format: String) throws {
            var graph = KeyedGraph<String, String, Int>()
            graph["a"] = "station"
            graph["b"] = "park"
            graph["c"] = "isolate"
            graph["d"] = "hidden"
            graph.addEdge(from: "a", to: "b", value: 4)
            graph.addEdge(from: "a", to: "b", value: 7)
            graph.addEdge(from: "b", to: "d", value: 9)

            let view = graph.filterVertices { $0 != "d" }.indexingIncomingEdges().reversed()
            var copy = KeyedGraph<String, String, Int>()
            let formatter = GraphFormatter()
            switch format {
                case "json": try formatter.read(formatter.format(view, using: .json()), using: .json(), into: &copy)
                case "dot": try formatter.read(formatter.format(view, using: .dot()), using: .dot(), into: &copy)
                default: try formatter.read(formatter.format(view, using: .graphML()), using: .graphML(), into: &copy)
            }
            #expect(copy.vertexCount == 3)
            #expect(copy["a"] == "station")
            #expect(copy["b"] == "park")
            #expect(copy["c"] == "isolate")
            #expect(copy["d"] == nil)
            #expect(copy.outgoingEdges(of: "b").map { copy[$0] } == [4, 7])
        }
    }
#endif
