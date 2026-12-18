import Graphs
import VerificationModel

extension Fixture {
    private typealias Incidence = UndirectedGraphView<AdjacencyList>.EdgeDescriptor

    // Probe rejected links as well as accepted ones, independently of the result's rows.
    private var incidences: [Incidence] {
        edges.flatMap { [Incidence(base: $0, flipped: false), Incidence(base: $0, flipped: true)] }
    }

    private func incidenceID(_ edge: Incidence) -> Int {
        2 * self.edge(edge.base) + (edge.flipped ? 1 : 0)
    }

    private func observe(_ result: MinimumSpanningForest<UndirectedGraphView<AdjacencyList>, Double>) -> VerificationModel.Forest {
        var forest = VerificationModel.Forest(vertices: result.vertices().map(vertex), edges: result.edges().map { edge($0.base) }, weight: result.totalWeight)
        let candidates = incidences
        forest.members = candidates.filter(result.contains(edge:)).map(incidenceID)
        forest.sources = candidates.map { result.source(of: $0).map(vertex) }
        forest.destinations = candidates.map { result.destination(of: $0).map(vertex) }
        forest.outgoing = vertices.map { result.outgoingEdges(of: $0).map(incidenceID) }
        forest.incoming = vertices.map { result.incomingEdges(of: $0).map(incidenceID) }
        forest.lookup = vertices.map { source in
            vertices.map { result.edge(from: source, to: $0).map(incidenceID) }
        }
        return forest
    }

    private func connectivityResult(_ family: String, _ strategy: String) throws -> any Encodable {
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
            default: throw ProbeError.unknownOperation(strategy)
        }
    }

    func networkResult(_ family: String, _ strategy: String) throws -> any Encodable {
        switch (family, strategy) {
            case ("components", _), ("topology", _), ("properties", _):
                return try connectivityResult(family, strategy)
            case ("articulation", "tarjan"):
                let result = graph.undirected().articulationPoints()
                return [
                    "vertices": result.cutVertices.map(vertex),
                    "edges": result.bridges.map { edge($0.base) },
                    "members": incidences.filter(result.isBridge).map(incidenceID),
                ]
            case ("forest", "kruskal"), ("forest", "prim"), ("forest", "boruvka"):
                let undirected = graph.undirected()
                let costs = undirected.costFromBase(weight)
                let result: MinimumSpanningForest<UndirectedGraphView<AdjacencyList>, Double>
                switch strategy {
                    case "prim": result = undirected.minimumSpanningForest(using: .prim(weight: costs))
                    case "boruvka": result = undirected.minimumSpanningForest(using: .boruvka(weight: costs))
                    default: result = undirected.minimumSpanningForest(using: .kruskal(weight: costs))
                }
                return observe(result)
            case ("cut", "stoerWagner"):
                let undirected = graph.undirected()
                let result = undirected.minimumCut(using: .stoerWagner(weight: undirected.costFromBase(weight)))
                return result.map { cut in
                    Cut(
                        left: cut.partitionA.map(vertex),
                        right: cut.partitionB.map(vertex),
                        edges: cut.cutEdges.map { edge($0.base) },
                        members: incidences.filter(cut.isCutEdge).map(incidenceID),
                        weight: cut.cutWeight
                    )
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
