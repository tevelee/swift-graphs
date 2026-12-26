import Testing

@testable import Graphs

struct LazyGraphMaterializeTests {

    @Test(arguments: ["breadthFirst", "depthLimited", "deepening"])
    func discoveryAndCopyShareTheFirstRow(strategy: String) {
        var opened: [Int] = []
        let graph = LazyIncidenceGraph { (source: Int) -> [Int] in
            defer { opened.append(source) }
            return opened.contains(source) ? [] : [[1, 1], [1, 0, 2], []][source]
        }

        let copy: AdjacencyList
        switch strategy {
            case "depthLimited": copy = graph.materialize(from: 0, using: .dfs().withinDepth(1))
            case "deepening": copy = graph.materialize(from: 0, using: .iterativelyDeepeningDFS())
            default: copy = graph.materialize(from: 0)
        }

        let limited = strategy == "depthLimited"
        #expect(opened.sorted() == (limited ? [0, 1] : [0, 1, 2]))
        let vertices = Array(copy.vertices())
        let rows = vertices.map { source in
            copy.successors(of: source).compactMap { vertices.firstIndex(of: $0) }
        }
        #expect(rows == (limited ? [[1, 1], [1, 0]] : [[1, 1], [1, 0, 2], []]))
    }

    @Test func materializeBasicGraph() {
        // Create a simple lazy graph: A -> B -> C, A -> C
        let lazyGraph = LazyIncidenceGraph { (vertex: String) in
            switch vertex {
                case "A":
                    return ["B", "C"]
                case "B":
                    return ["C"]
                case "C":
                    return []
                default:
                    return []
            }
        }

        // Materialize the graph - returns AdjacencyList
        let materializedGraph = lazyGraph.materialize(from: "A")

        // Verify that we got an AdjacencyList with the correct structure
        #expect(materializedGraph.vertexCount == 3)
        #expect(materializedGraph.edgeCount == 3)
    }

    @Test func materializeDisconnectedGraph() {
        // Create a disconnected graph: A -> B, C -> D
        let lazyGraph = LazyIncidenceGraph { (vertex: String) in
            switch vertex {
                case "A":
                    return ["B"]
                case "B":
                    return []
                case "C":
                    return ["D"]
                case "D":
                    return []
                default:
                    return []
            }
        }

        // Materialize starting from "A" - should only discover A and B
        let materializedGraph = lazyGraph.materialize(from: "A")

        // Verify that only reachable vertices from "A" were discovered
        #expect(materializedGraph.vertexCount == 2)
        #expect(materializedGraph.edgeCount == 1)
    }

    @Test func materializeWithFloydWarshall() {
        // Create a simple graph structure first
        let lazyGraph = LazyIncidenceGraph { (vertex: String) in
            switch vertex {
                case "A":
                    return ["B", "C"]
                case "B":
                    return ["C"]
                case "C":
                    return []
                default:
                    return []
            }
        }

        // Materialize the graph - now returns AdjacencyList
        let materializedGraph = lazyGraph.materialize(from: "A")

        // Verify that the materialized graph is an AdjacencyList with correct structure
        #expect(materializedGraph.vertexCount == 3)
        #expect(materializedGraph.edgeCount == 3)

        // Test that we can iterate over vertices (required for Floyd-Warshall)
        let vertexList = Array(materializedGraph.vertices())
        #expect(vertexList.count == 3)

        // Test that we can iterate over edges (required for Floyd-Warshall)
        let edgeList = Array(materializedGraph.edges())
        #expect(edgeList.count == 3)

    }

    /// Every traversal keeps each edge between discovered vertices once: iterative deepening listed tree edges
    /// of every pass and dropped loops, and best-first listed tree edges only.
    /// Found by `materializingALazyGraphKeepsEveryDiscoveredEdgeOnce`.
    @Test func materializeKeepsEveryEdgeOnceWithAnyTraversal() {
        let table = [[1, 2], [2], [2]]
        let graph = LazyIncidenceGraph(neighbors: { table[$0] })

        let deepening = graph.materialize(from: 0, using: .iterativelyDeepeningDFS())
        #expect(deepening.vertexCount == 3)
        #expect(deepening.edgeCount == 4)

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            let bestFirst = graph.materialize(from: 0, using: .bestFirst(heuristic: .uniform(0)))
            #expect(bestFirst.vertexCount == 3)
            #expect(bestFirst.edgeCount == 4)
        #endif
    }
}
