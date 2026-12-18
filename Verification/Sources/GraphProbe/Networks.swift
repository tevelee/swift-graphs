import Graphs
import VerificationModel

extension Fixture {
    func networkResult(_ family: String, _ strategy: String) throws -> any Encodable {
        let undirected = graph.undirected()
        switch (family, strategy) {
            case ("components", "dfs"), ("components", "unionFind"):
                let result = strategy == "dfs" ? undirected.connectedComponents(using: .dfs()) : undirected.connectedComponents(using: .unionFind())
                return result.components.map { $0.map(vertex) }
            case ("components", "dfsDirected"):
                return graph.connectedComponents(using: .dfs()).components.map { $0.map(vertex) }
            case ("components", "weakLabels"):
                var labels = DictionaryPropertyMap<Vertex, Int?>(defaultValue: nil)
                let count = graph.labelWeaklyConnectedComponents(storingIn: &labels)
                return (0 ..< count).map { label in vertices.filter { labels[$0] == label }.map(vertex) }
            case ("strongComponents", "singlePass"):
                return strongComponentTrace()
            case ("components", "kosaraju"), ("components", "tarjan"):
                let result =
                    strategy == "kosaraju" ? graph.stronglyConnectedComponents(using: .kosaraju()) : graph.stronglyConnectedComponents(using: .tarjan())
                return result.components.map { $0.map(vertex) }
            case ("topology", "kahn"), ("topology", "dfs"):
                let result = strategy == "kahn" ? graph.topologicalSort(using: .kahn()) : graph.topologicalSort(using: .dfs())
                return Topology(cyclic: result.hasCycle, order: result.sortedVertices.map(vertex))
            case ("properties", "bipartite"): return undirected.isBipartite()
            case ("properties", "bipartiteBFSDirected"): return graph.isBipartite(using: .bfs())
            case ("properties", "bipartiteDFSDirected"): return graph.isBipartite(using: .dfs())
            case ("properties", "cyclic"): return graph.isCyclic()
            case ("properties", "connected"): return undirected.isConnected()
            case ("properties", "tree"): return undirected.isTree()
            case ("articulation", "tarjan"):
                let result = undirected.articulationPoints()
                return ["vertices": result.cutVertices.map(vertex), "edges": result.bridges.map { edge($0.base) }]
            case ("forest", "kruskal"), ("forest", "prim"), ("forest", "boruvka"):
                let costs = undirected.costFromBase(weight)
                let result: MinimumSpanningForest<UndirectedGraphView<AdjacencyList>, Double>
                switch strategy {
                    case "prim": result = undirected.minimumSpanningForest(using: .prim(weight: costs))
                    case "boruvka": result = undirected.minimumSpanningForest(using: .boruvka(weight: costs))
                    default: result = undirected.minimumSpanningForest(using: .kruskal(weight: costs))
                }
                return VerificationModel.Forest(vertices: result.vertices().map(vertex), edges: result.edges().map { edge($0.base) }, weight: result.totalWeight)
            case ("cut", "stoerWagner"):
                let result = undirected.minimumCut(using: .stoerWagner(weight: undirected.costFromBase(weight)))
                return result.map {
                    Cut(left: $0.partitionA.map(vertex), right: $0.partitionB.map(vertex), edges: $0.cutEdges.map { edge($0.base) }, weight: $0.cutWeight)
                }
            case ("flow", "dinic"), ("flow", "edmondsKarp"), ("flow", "fordFulkerson"), ("flow", "minCost"):
                guard let s = input.source, let t = input.target, s != t else { throw ProbeError.invalidInput }
                if strategy == "minCost" {
                    let unit = CostDefinition<AdjacencyList, Int> { edge, _ in input.edges[edgeIDs[edge]!].weight }
                    let result = graph.minimumCostFlow(
                        from: vertices[s],
                        to: vertices[t],
                        capacity: capacity,
                        unitCost: unit,
                        demand: input.parameter == 4 ? nil : input.parameter
                    )
                    return Flow(value: result.flowValue, flows: edges.map(result.flow(through:)), cost: result.totalCost, feasible: result.isFeasible)
                }
                let result: MaxFlowResult<Vertex, Edge, Int>
                switch strategy {
                    case "dinic": result = graph.maximumFlow(from: vertices[s], to: vertices[t], using: .dinic(capacity: capacity))
                    case "edmondsKarp": result = graph.maximumFlow(from: vertices[s], to: vertices[t], using: .edmondsKarp(capacity: capacity))
                    default: result = graph.maximumFlow(from: vertices[s], to: vertices[t], using: .fordFulkerson(capacity: capacity))
                }
                return Flow(value: result.flowValue, flows: edges.map(result.flow(through:)), cost: nil, feasible: nil)
            case ("matching", "hopcroftKarp"):
                var bipartite = BipartiteAdjacencyList()
                let labels = (0 ..< input.count).map { bipartite.addVertex(to: $0.isMultiple(of: 2) ? .left : .right) }
                var ids: [BipartiteAdjacencyList.EdgeDescriptor: Int] = [:]
                for (id, arc) in input.edges.enumerated() {
                    guard let e = bipartite.addEdge(from: labels[arc.source], to: labels[arc.target]) else { throw ProbeError.invalidInput }
                    ids[e] = id
                }
                let result = bipartite.maximumMatching()
                return Pairs(
                    size: result.matchingSize,
                    partners: labels.map { result.partner(of: $0).map { labels.firstIndex(of: $0) ?? -1 } },
                    edges: result.matchingEdges.map { ids[$0] ?? -1 }
                )
            default: throw ProbeError.unknownOperation(strategy)
        }
    }
}
