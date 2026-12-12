import Foundation
import Testing
import VerificationEngine
import VerificationModel

@testable import GraphVerification

struct GraphExampleTests {
    private func graph(_ json: String, for operation: String) throws -> Input {
        let example = try JSONDecoder().decode(GraphExample.self, from: Data(json.utf8))
        return try example.materialize(for: #require(GraphOperation.named(operation)))
    }

    @Test func preservesIsolatesParallelEdgesAndRanks() throws {
        let input = try graph(
            """
            {"vertices":["start","end","island"], "from":"start", "to":"end", "rankOrder":["end","island","start"],
             "edges":[{"from":"start","to":"end","weight":7},{"from":"start","to":"end","capacity":4}]}
            """,
            for: "path/dijkstra"
        )
        #expect(
            input
                == Input(
                    count: 3,
                    edges: [Arc(source: 0, target: 1, weight: 7, capacity: 1), Arc(source: 0, target: 1, weight: 1, capacity: 4)],
                    order: [2, 0, 1],
                    source: 0,
                    target: 1,
                    parameter: 0
                )
        )
    }

    @Test func decodesEquivalentRepresentationsInDeclaredRowOrder() throws {
        let fields = #""vertices":["z","a","island"],"from":"z","to":"a""#
        let edges = #""edges":[{"from":"z","to":"a","weight":0},{"from":"a","to":"a"}]"#
        let adjacency = #""adjacencyList":{"a":["a"],"z":[{"to":"a","weight":0}]}"#
        let matrix = #""weightMatrix":[[null,0,null],[null,1,null],[null,null,null]]"#
        let expected = try graph("{\(fields),\(edges)}", for: "path/dijkstra")
        for representation in [adjacency, matrix] {
            #expect(try graph("{\(fields),\(representation)}", for: "path/dijkstra") == expected)
        }
        let parallel = #""adjacencyList":{"z":[{"to":"a","capacity":8},"a"]}"#
        let flow = try graph("{\(fields),\(parallel)}", for: "flow/dinic")
        #expect(flow.edges.map(\.capacity) == [8, 1])
    }

    @Test func translatesGridCellsInVertexOrder() throws {
        let input = try graph(
            """
            {"vertices":["shop","home","park"],"grid":{"width":2,"cells":{"home":0,"park":3,"shop":1}},
             "edges":[{"from":"home","to":"shop","weight":3},{"from":"shop","to":"park"}],"from":"home","to":"park"}
            """,
            for: "path/gridAStar"
        )
        #expect(input.grid == GridLayout(width: 2, cells: [1, 0, 3]))
        #expect(input.source == 1 && input.target == 2)
        #expect(input.order == [0, 1, 2])
    }

    @Test func preservesSourceListsAndExpandsSparseEstimates() throws {
        let multi = try graph(
            #"{"vertices":["east","west"],"sources":["west","east","west"],"maxDepth":2}"#,
            for: "traversal/multiSourceDepthLimited"
        )
        #expect(multi.sources == [1, 0, 1])
        #expect(multi.parameter == 2)
        let informed = try graph(
            """
            {"vertices":["home","park","shop"], "from":"home", "goals":["shop","park"],
             "edges":[{"from":"home","to":"park","weight":3}], "heuristic":{"home":2}}
            """,
            for: "path/astarUntilAny"
        )
        #expect(informed.goals == [2, 1])
        #expect(informed.heuristic == [2, 0, 0])
        #expect(informed.target == 2)
        let emptyGoals = try graph(#"{"vertices":["start"],"from":"start","goals":[]}"#, for: "path/astarUntilAny")
        #expect(emptyGoals.goals == [] && emptyGoals.heuristic == [0] && emptyGoals.target == 0)
    }

    @Test func fillsUnusedWorkerEndpoints() throws {
        let distances = try graph(#"{"vertices":["east","west"],"from":"west"}"#, for: "distance/weighted")
        #expect(distances.source == 1 && distances.target == 1)
        let allPairs = try graph(#"{"vertices":["east","west"]}"#, for: "distance/johnson")
        #expect(allPairs.source == 0 && allPairs.target == 0)
    }

    @Test(arguments: [
        ("paths/yen", "k"),
        ("search/depthLimited", "maxDepth"),
        ("search/dfsFiltered", "maxEdgeWeight"),
        ("distance/bfsFiltered", "maxDestinationRank"),
        ("flow/minCost", "parameter"),
    ])
    func readsOperationQueryLimits(_ operation: String, _ key: String) throws {
        let json = #"{"vertices":["s","t"],"from":"s","to":"t","\#(key)":3}"#
        #expect(try graph(json, for: operation).parameter == 3)
    }

    @Test(arguments: [
        (#"{"vertices":["s","t"],"to":"t"}"#, "path/dijkstra", "source vertex (from)"),
        (#"{"vertices":["s","t"],"from":"s"}"#, "path/dijkstra", "target vertex (to)"),
        (#"{"vertices":["a"],"from":"a","to":"a","grid":{"width":0,"cells":{"a":0}}}"#, "path/gridAStar", "width in 1...8"),
    ])
    func identifiesTheInvalidField(_ json: String, _ operation: String, _ hint: String) throws {
        do {
            _ = try graph(json, for: operation)
            Testing.Issue.record("Accepted an invalid example")
        } catch let error as Usage {
            #expect(error.description.contains(hint))
        }
    }

    @Test func handlesSignedWeightsAccordingToTheQuery() throws {
        let cycle = #"{"vertices":["s","t"],"from":"s","to":"t","edges":[{"from":"s","to":"s","weight":-1}]}"#
        for operation in ["search/bfs", "traversal/dfsPostorder", "distance/negativeCycleBellmanFord", "distance/negativeCycleSPFA"] {
            #expect(try graph(cycle, for: operation).edges.first?.weight == -1)
        }
        for operation in ["path/dijkstra", "distance/weighted", "distance/dial", "distance/spfa", "distance/johnson", "flow/minCost"] {
            #expect(throws: (any Error).self) { try graph(cycle, for: operation) }
        }
        let isolatedCycle = #"{"vertices":["s","t"],"from":"s","edges":[{"from":"t","to":"t","weight":-1}]}"#
        #expect(try graph(isolatedCycle, for: "distance/bellmanFord").source == 0)
        #expect(throws: (any Error).self) { try graph(isolatedCycle, for: "distance/floydWarshall") }
    }

    @Test(arguments: [
        (#"{"vertices":["a"],"adjacencyList":{"z":[]}}"#, "components/dfs"),
        (#"{"vertices":["a"],"adjacencyList":{"a":["z"]}}"#, "components/dfs"),
        (#"{"vertices":["a"],"adjacencyList":{"a":[{"to":"a","wight":5}]}}"#, "components/dfs"),
        (#"{"vertices":["a"],"edges":[],"adjacencyList":{}}"#, "components/dfs"),
        (#"{"vertices":["a","b"],"weightMatrix":[[1,2],[3]]}"#, "components/dfs"),
        (#"{"vertices":["a"],"from":"a","to":"a","weightMatrix":[[-1]]}"#, "path/dijkstra"),
        (#"{"vertices":["a","a"]}"#, "components/dfs"),
        (#"{"vertices":["a"],"edges":[{"from":"a","to":"b"}]}"#, "components/dfs"),
        (#"{"vertices":["a","b"],"rankOrder":["a","a"]}"#, "components/dfs"),
        (#"{"vertices":["a"],"from":"a"}"#, "path/dijkstra"),
        (#"{"vertices":["a"],"from":"a"}"#, "distance/bfsFiltered"),
        (#"{"vertices":["a"],"from":"a","maxDeth":1}"#, "search/depthLimited"),
        (#"{"vertices":["a"],"edges":[{"from":"a","to":"a","wight":5}]}"#, "components/dfs"),
        (#"{"vertices":["a"],"from":"a","to":"a","grid":{"width":2,"cells":{"a":1},"height":2}}"#, "path/gridAStar"),
        (#"{"vertices":["a","b"],"from":"a","to":"b","grid":{"width":2,"cells":{"b":1}}}"#, "path/gridAStar"),
        (#"{"vertices":["a"],"from":"a","to":"a","heuristic":{"a":1}}"#, "path/astarConsistent"),
        (#"{"vertices":["a"],"from":"a","to":"a","heuristic":{"b":2}}"#, "path/astarAdmissible"),
        (#"{"vertices":["a"],"from":"a","to":"a","heuristic":{"a":0}}"#, "path/astar"),
        (#"{"vertices":["a"],"from":"a","to":"a","grid":{"width":1,"cells":{"a":0}}}"#, "path/dijkstra"),
        (#"{"vertices":["a"],"sources":["b"]}"#, "distance/multiSourceHops"),
        (#"{"vertices":["a"],"from":"a","goals":["a"]}"#, "search/bfs"),
        (#"{"vertices":["a"],"from":"a","to":"a","goals":["a"]}"#, "path/dijkstraUntilAny"),
        (#"{"vertices":["a"],"from":"a","sources":["a"]}"#, "distance/multiSourceHops"),
        (#"{"vertices":["a"],"from":"a","parameter":1,"maxDepth":1}"#, "search/depthLimited"),
        (#"{"vertices":["a"],"from":"a","k":1}"#, "search/depthLimited"),
        (#"{"vertices":["a"],"from":"a","edges":[{"from":"a","to":"a","weight":65536}]}"#, "distance/dial"),
        (#"{"vertices":["a","b"],"from":"a","to":"b","edges":[{"from":"a","to":"b","capacity":65536}]}"#, "flow/dinic"),
        (#"{"vertices":["a"],"from":"a","edges":[{"from":"a","to":"a"},{"from":"a","to":"a"}]}"#, "distance/matrix"),
        (#"{"vertices":["a"],"parameter":5}"#, "generation/erdosRenyi"),
        (#"{"vertices":["a","b","c","d","e","f","g","h","i"]}"#, "components/dfs"),
        (#"{"vertices":["a"],"from":"a","maxDepth":33}"#, "search/depthLimited"),
        (#"{"vertices":["a"],"from":"a","to":"a","grid":{"width":9223372036854775807,"cells":{"a":0}}}"#, "path/gridAStar"),
        (#"{"vertices":["a"],"from":"a","to":"a","grid":{"width":1,"cells":{"a":-9223372036854775808}}}"#, "path/gridAStar"),
    ])
    func rejectsMalformedExamples(_ json: String, _ operation: String) {
        #expect(throws: (any Error).self) { try graph(json, for: operation) }
    }
}
