#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import Testing

    struct ImportCapacityTests {
        @Test(arguments: [false, true])
        func parallelEdgesRequireAStoreThatKeepsBoth(properties: Bool) throws {
            let formatter = GraphFormatter()
            let source = InlineGraph(edges: [(0, 1), (0, 1)])
            func check<Format: PropertyDeserializationFormat>(_ data: Data, using format: Format) throws where Format.G == AdjacencyMatrix {
                var matrix = AdjacencyMatrix()
                let root = matrix.addVertex()
                let insertion = matrix.addEdge(from: root, to: root)
                let loop = try #require(insertion)
                #expect(throws: SerializationError.self) {
                    if properties {
                        try format.deserialize(data, into: &matrix, vertexProperties: [], edgeProperties: [])
                    } else {
                        try format.deserialize(data, into: &matrix)
                    }
                }
                #expect(Array(matrix.vertices()) == [root])
                #expect(Array(matrix.edges()) == [loop])
            }

            try check(formatter.format(source, using: .json()), using: .json())
            try check(formatter.format(source, using: .dot()), using: .dot())
            try check(formatter.format(source, using: .graphML()), using: .graphML())
        }

        @Test func aListRetainsBothParallelEdgesAlongsideExistingEdges() throws {
            var graph = AdjacencyList()
            let root = graph.addVertex()
            graph.addEdge(from: root, to: root)
            try GraphFormatter().read("digraph { a -> b; a -> b }", using: .dot(), into: &graph)
            #expect(graph.vertexCount == 3)
            #expect(graph.edgeCount == 3)
            #expect(graph.vertices().map(graph.outDegree) == [1, 2, 0])
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            @Test func aThirdChildCannotReplaceTheSecondDuringImport() throws {
                var tree = AdjacencyListWithEdges(edgeStorage: BinaryEdgeStore())
                let formatter = GraphFormatter()
                #expect(throws: SerializationError.self) {
                    try formatter.read("digraph { a -> b; a -> c; a -> d }", using: .dot(), into: &tree)
                }
                #expect(tree.vertexCount == 0)
                #expect(tree.edgeCount == 0)
                try formatter.read("digraph { a -> b; a -> c }", using: .dot(), into: &tree)
                #expect(tree.vertexCount == 3)
                #expect(tree.edgeCount == 2)
            }
        #endif
    }
#endif
