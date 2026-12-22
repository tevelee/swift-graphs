import Graphs
import VerificationModel

private struct Seeded: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state
    }
}

extension Fixture {
    func analysisResult(_ family: String, _ strategy: String) throws -> any Encodable {
        let undirected = graph.undirected()
        switch (family, strategy) {
            case ("color", "greedy"), ("color", "dsatur"), ("color", "welshPowell"):
                let coloring: GraphColoring<Vertex, Int>
                switch strategy {
                    case "dsatur": coloring = graph.colorGraph(using: .dsatur())
                    case "welshPowell": coloring = graph.colorGraph(using: .welshPowell())
                    default: coloring = graph.colorGraph(using: .greedy())
                }
                return Coloring(colors: vertices.map(coloring.color(for:)), count: coloring.colorCount, proper: coloring.isProper)
            case ("cliques", "bronKerbosch"):
                return undirected.findCliques().cliques.map { $0.map(vertex) }
            case ("communities", "louvain"):
                let result = undirected.detectCommunities()
                return Communities(groups: result.communities.map { $0.map(vertex) }, modularity: result.modularity)
            case ("eigenvector", "incoming"), ("eigenvector", "reversed"), ("eigenvector", "weighted"):
                return eigenvectorTrace(strategy)
            case ("centrality", "closeness"):
                let result = graph.centrality(using: .closeness())
                return vertices.map { result.values[$0] }
            case ("centrality", "betweenness"):
                let result = graph.centrality(using: .betweenness(normalized: false))
                return vertices.map { result.values[$0] }
            case ("centrality", "degree"), ("centrality", "pageRank"):
                let result =
                    strategy == "degree"
                    ? graph.centrality(using: .degree(normalized: false))
                    : graph.centrality(using: .pageRank(maxIterations: 500, tolerance: 1e-10))
                return vertices.map { result.values[$0] }
            case ("ordering", "smallestLast"), ("ordering", "reverseCuthillMcKee"):
                let result = strategy == "smallestLast" ? undirected.orderVertices() : undirected.orderVertices(using: .reverseCuthillMcKee())
                return result.orderedVertices.map(vertex)
            case ("euler", "singlePass"): return directedWalks.eulerian()
            case ("euler", "undirected"): return undirectedWalks.eulerian()
            case ("euler", "path"): return graph.eulerianPath().map(route)
            case ("euler", "cycle"): return graph.eulerianCycle().map(route)
            case ("hamilton", "path"): return graph.hamiltonianPath(using: .backtracking()).map(route)
            case ("hamilton", "cycle"): return graph.hamiltonianCycle(using: .backtracking()).map(route)
            case ("hamilton", "singlePass"): return directedWalks.hamiltonian()
            case ("hamilton", "undirected"): return undirectedWalks.hamiltonian()
            case ("isomorphism", "vf2"), ("isomorphism", "weisfeilerLehman"), ("isomorphism", "enhanced"):
                var other = AdjacencyList()
                let labels = vertices.map { _ in other.addVertex() }
                for (i, arc) in input.edges.enumerated() {
                    if input.parameter == 4 && i == 0 { continue }
                    var source = input.order[arc.source]
                    var target = input.order[arc.target]
                    if input.parameter == 2 && i == 0 { target = (target + 1) % labels.count }
                    if input.parameter == 3 { swap(&source, &target) }
                    other.addEdge(from: labels[source], to: labels[target])
                }
                let mapping: [Vertex: Vertex]?
                switch strategy {
                    case "enhanced": mapping = graph.findIsomorphism(to: other, using: .enhancedWeisfeilerLehman())
                    case "weisfeilerLehman": mapping = graph.findIsomorphism(to: other, using: .weisfeilerLehman())
                    default: mapping = graph.findIsomorphism(to: other, using: .vf2())
                }
                return mapping.map { map in vertices.map { map[$0].flatMap(labels.firstIndex(of:)) ?? -1 } }
            case ("planarity", "leftRight"): return ProjectionCursor(self).isPlanar(using: .leftRight())
            case ("planarity", "eulerFormula"): return ProjectionCursor(self).isPlanar(using: .eulerFormula())
            case ("planarity", "edgeBound"): return ProjectionCursor(self).satisfiesPlanarEdgeBound()
            case ("planarity", "embedding"):
                switch graph.planarEmbedding() {
                    case .planar(let embedding):
                        return Embedding(rotation: vertices.map { embedding.neighbors(of: $0).map(vertex) }, branches: nil, edges: nil, kind: nil)
                    case .nonPlanar(let certificate):
                        return Embedding(
                            rotation: nil,
                            branches: certificate.branchVertices.map(vertex),
                            edges: certificate.edges.map { $0.map(vertex) },
                            kind: certificate.kind == .k5 ? "K5" : "K33"
                        )
                }
            case ("drawing", "chrobakPayne"), ("drawing", "observedLeftRight"):
                let drawing =
                    strategy == "chrobakPayne"
                    ? graph.planarDrawing()
                    : ProjectionCursor(self).planarDrawing(using: .chrobakPayne().embedding(using: .leftRight().observing { _ in }))
                return drawing.map { drawing in vertices.map { v in drawing.position(of: v).map { [$0.x, $0.y] } } }
            case ("generation", "erdosRenyi"), ("generation", "barabasiAlbert"), ("generation", "wattsStrogatz"):
                let rng = Seeded(state: UInt64(input.order.reduce(0) { $0 * 8 + $1 }))
                let p = Double(input.parameter) / 4
                let generated: AdjacencyList
                switch strategy {
                    case "barabasiAlbert":
                        generated = .randomGraph(vertexCount: input.count, using: .barabasiAlbert(edgesPerVertex: 2).withGenerator(rng))
                    case "wattsStrogatz":
                        generated = .randomGraph(vertexCount: input.count, using: .wattsStrogatz(averageDegree: 2, rewiringProbability: p).withGenerator(rng))
                    default:
                        generated = .randomGraph(vertexCount: input.count, using: .erdosRenyi(edgeProbability: p).withGenerator(rng))
                }
                let labels = Array(generated.vertices())
                return Generated(
                    count: labels.count,
                    edges: generated.edges().map { edge in
                        [
                            generated.source(of: edge).flatMap(labels.firstIndex(of:)) ?? -1,
                            generated.destination(of: edge).flatMap(labels.firstIndex(of:)) ?? -1,
                        ]
                    }
                )
            default: throw ProbeError.unknownOperation(strategy)
        }
    }
}

/// Repeated requests share the same cursor. Even counting consumes a listing.
private struct ProjectionCursor: IncidenceGraph, VertexListGraph, EdgeListGraph {
    private let graph: AdjacencyList
    private let vertexCursor: AnyIterator<Vertex>
    private let edgeCursor: AnyIterator<Edge>

    init(_ fixture: Fixture) {
        graph = fixture.graph
        vertexCursor = AnyIterator(fixture.vertices.makeIterator())
        edgeCursor = AnyIterator(fixture.edges.makeIterator())
    }

    var vertexCount: Int { vertices().reduce(0) { count, _ in count + 1 } }
    var edgeCount: Int { edges().reduce(0) { count, _ in count + 1 } }
    func vertices() -> AnyIterator<Vertex> { vertexCursor }
    func edges() -> AnyIterator<Edge> { edgeCursor }
    func source(of edge: Edge) -> Vertex? { graph.source(of: edge) }
    func destination(of edge: Edge) -> Vertex? { graph.destination(of: edge) }
    func outgoingEdges(of vertex: Vertex) -> AdjacencyList.OutgoingEdges { graph.outgoingEdges(of: vertex) }
}
