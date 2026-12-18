import CompletionTesting
import Testing

@Suite(.completion(format: .names, imports: ["Graphs"], record: .never))
struct AlgorithmCompletionTests {
    private func client(_ expression: String) -> String {
        "func test(_ graph: WeightedGraph<Int, UInt>) { _ = graph.\(expression) }"
    }

    @Test func shortestPath() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestPath(from: 0, to: 1, using: .#^HERE^#)")
        } matches: {
            """
            aStar
            bellmanFord
            bfs
            bidirectionalBFS
            bidirectionalDijkstra
            dag
            dial
            dijkstra
            idaStar
            minimax
            spfa
            timeDependentDijkstra
            uniformCostSearch
            widest
            zeroOneBFS
            """
        }
    }

    @Test func shortestDistance() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestDistance(from: 0, to: 1, using: .#^HERE^#)")
        } matches: {
            """
            aStar
            bellmanFord
            bfs
            dial
            dijkstra
            spfa
            uniformCostSearch
            zeroOneBFS
            """
        }
    }

    @Test func shortestDistances() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestDistances(from: 0, using: .#^HERE^#)")
        } matches: {
            """
            bellmanFord
            bfs
            dag
            dial
            dijkstra
            spfa
            uniformCostSearch
            zeroOneBFS
            """
        }
    }

    @Test func shortestPaths() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestPaths(from: 0, using: .#^HERE^#)")
        } matches: {
            """
            backtrackingDijkstra
            bellmanFord
            bfs
            dial
            dijkstra
            spfa
            uniformCostSearch
            zeroOneBFS
            """
        }
    }

    @Test func shortestPathsForAllPairs() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestPathsForAllPairs(using: .#^HERE^#)")
        } matches: {
            """
            bellmanFord
            bfs
            dial
            dijkstra
            floydWarshall
            johnson
            spfa
            uniformCostSearch
            zeroOneBFS
            """
        }
    }

    @Test func allShortestPaths() {
        assertCompletions(matching: \.isStaticMethod) {
            client("allShortestPaths(from: 0, to: 1, using: .#^HERE^#)")
        } matches: {
            """
            backtrackingDijkstra
            bfs
            dial
            dijkstra
            uniformCostSearch
            zeroOneBFS
            """
        }
    }

    @Test func shortestPathCount() {
        assertCompletions(matching: \.isStaticMethod) {
            client("shortestPathCount(from: 0, to: 1, using: .#^HERE^#)")
        } matches: {
            "bfs"
        }
    }

    @Test func longestPath() {
        assertCompletions(matching: \.isStaticMethod) {
            client("longestPath(from: 0, to: 1, using: .#^HERE^#)")
        } matches: {
            "dag"
        }
    }

    @Test func search() {
        assertCompletions(matching: \.isStaticMethod) {
            client("search(from: 0, using: .#^HERE^#)")
        } matches: {
            """
            aStar
            bfs
            dfs
            dial
            dijkstra
            iterativelyDeepeningDFS
            uniformCostSearch
            zeroOneBFS
            """
        }
    }

    @Test func traverse() {
        assertCompletions(matching: \.isStaticMethod) {
            client("traverse(from: 0, using: .#^HERE^#)")
        } matches: {
            """
            aStar
            bestFirst
            bfs
            dfs
            dijkstra
            iterativelyDeepeningDFS
            uniformCostSearch
            """
        }
    }

    @Test func minimumSpanningTree() {
        assertCompletions(matching: \.isStaticMethod) {
            client("minimumSpanningTree(using: .#^HERE^#)")
        } matches: {
            """
            boruvka
            kruskal
            prim
            """
        }
    }

    @Test func minimumSpanningForest() {
        assertCompletions(matching: \.isStaticMethod) {
            client("minimumSpanningForest(using: .#^HERE^#)")
        } matches: {
            """
            boruvka
            kruskal
            prim
            """
        }
    }

    @Test func eulerianPath() {
        assertCompletions(matching: \.isStaticMethod) {
            client("eulerianPath(using: .#^HERE^#)")
        } matches: {
            "hierholzer"
        }
    }

    @Test func eulerianCycle() {
        assertCompletions(matching: \.isStaticMethod) {
            client("eulerianCycle(using: .#^HERE^#)")
        } matches: {
            "hierholzer"
        }
    }

    @Test func hamiltonianPath() {
        assertCompletions(matching: \.isStaticMethod) {
            client("hamiltonianPath(using: .#^HERE^#)")
        } matches: {
            """
            backtracking
            heuristic
            """
        }
    }

    @Test func hamiltonianCycle() {
        assertCompletions(matching: \.isStaticMethod) {
            client("hamiltonianCycle(using: .#^HERE^#)")
        } matches: {
            """
            backtracking
            heuristic
            """
        }
    }

    @Test func topologicalSort() {
        assertCompletions(matching: \.isStaticMethod) {
            client("topologicalSort(using: .#^HERE^#)")
        } matches: {
            """
            dfs
            kahn
            """
        }
    }

    @Test func centrality() {
        assertCompletions(matching: \.isStaticMethod) {
            client("centrality(using: .#^HERE^#)")
        } matches: {
            """
            betweenness
            closeness
            degree
            eigenvector
            harmonic
            pageRank
            """
        }
    }

    @Test func connectedComponents() {
        assertCompletions(matching: \.isStaticMethod) {
            client("connectedComponents(using: .#^HERE^#)")
        } matches: {
            """
            dfs
            unionFind
            """
        }
    }

    @Test func minimumCut() {
        assertCompletions(matching: \.isStaticMethod) {
            client("minimumCut(using: .#^HERE^#)")
        } matches: {
            "stoerWagner"
        }
    }

    @Test func maximumFlow() {
        assertCompletions(matching: \.isStaticMethod) {
            client("maximumFlow(from: 0, to: 1, using: .#^HERE^#)")
        } matches: {
            """
            dinic
            edmondsKarp
            fordFulkerson
            """
        }
    }

    @Test func isTree() {
        assertCompletions(matching: \.isStaticMethod) {
            client("isTree(using: .#^HERE^#)")
        } matches: {
            """
            bfs
            composite
            dfs
            singlePass
            """
        }
    }

    @Test func isBipartite() {
        assertCompletions(matching: \.isStaticMethod) {
            client("isBipartite(using: .#^HERE^#)")
        } matches: {
            """
            bfs
            dfs
            """
        }
    }
}
