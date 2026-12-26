import Graphs
import PropertyBased
import Testing

// Every representation and view is checked against its documented edge set with the same laws.
// The laws compare each protocol requirement with that definition and with the other requirements.

private typealias Vertex = AdjacencyList.VertexDescriptor

extension Built {
    fileprivate func endpoints(_ arcs: [Arc]) -> [Endpoints<Vertex>] { arcs.map { Endpoints(vertices[$0.source], vertices[$0.target]) } }
}

@Suite(.replaySeed)
struct RepresentationProperties {
    @Test func adjacencyListFollowsEveryLaw() async {
        await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
            let built = Built(spec)
            let arcs = built.endpoints(spec.arcs)
            GraphLaws.incidence(built.graph, vertices: built.vertices, arcs: arcs, "AdjacencyList")
            GraphLaws.edgeList(built.graph, arcs: arcs, "AdjacencyList")
            GraphLaws.bidirectional(built.graph, arcs: arcs, "AdjacencyList")
            GraphLaws.adjacency(built.graph, "AdjacencyList")
        }
    }

    @Test func adjacencyMatrixFollowsEveryLaw() async {
        await propertyCheck(count: iterations, input: GraphGen.graph(parallel: false)) { spec in
            var matrix = AdjacencyMatrix()
            let vertices = spec.vertices.map { _ in matrix.addVertex() }
            for arc in spec.arcs { _ = matrix.addEdge(from: vertices[arc.source], to: vertices[arc.target]) }
            let arcs = spec.arcs.map { Endpoints(vertices[$0.source], vertices[$0.target]) }
            GraphLaws.all(matrix, vertices: vertices, arcs: arcs, "AdjacencyMatrix")
            GraphLaws.adjacency(matrix, "AdjacencyMatrix")
        }
    }

    @Test func viewsMatchTheirDefinitions() async {
        let masks = zip(Gen.int(in: 0 ... 127), Gen.int(in: 0 ... 16383))
        await propertyCheck(count: iterations, input: GraphGen.graph(), masks) { spec, mask in
            let built = Built(spec)
            let graph = built.graph
            let arcs = built.endpoints(spec.arcs)

            let reversed = arcs.map { Endpoints($0.destination, $0.source) }
            GraphLaws.incidence(graph.reversed(), vertices: built.vertices, arcs: reversed, "reversed")
            GraphLaws.edgeList(graph.reversed(), arcs: reversed, "reversed")
            GraphLaws.bidirectional(graph.reversed(), arcs: reversed, "reversed")

            // Each stored edge can be walked both ways; a loop contributes two incidences. edges() lists each once.
            let undirected = graph.undirected()
            let incidences = arcs + reversed
            GraphLaws.incidence(undirected, vertices: built.vertices, arcs: incidences, "undirected")
            GraphLaws.bidirectional(undirected, arcs: incidences, "undirected", undirected: true)
            GraphLaws.lookup(undirected, arcs: incidences, "undirected")
            let undirectedEdges = undirected.edgeCount == spec.arcs.count && Array(undirected.edges()).count == spec.arcs.count
            #expect(undirectedEdges, "undirected: edges() must list each stored edge once")

            let keepVertex = { (v: Vertex) in mask.0 & (1 << built.vertexIDs[v]!) != 0 }
            let keepEdge = { (e: AdjacencyList.EdgeDescriptor) in mask.1 & (1 << built.edgeIDs[e]!) != 0 }
            let filtered = graph.filtered(includeVertex: keepVertex, includeEdge: keepEdge)
            let keptVertices = built.vertices.filter(keepVertex)
            let keptArcs = spec.arcs.indices
                .filter { mask.1 & (1 << $0) != 0 && keepVertex(built.vertices[spec.arcs[$0].source]) && keepVertex(built.vertices[spec.arcs[$0].target]) }
                .map { built.endpoints([spec.arcs[$0]])[0] }
            GraphLaws.incidence(filtered, vertices: keptVertices, outside: built.vertices.filter { !keepVertex($0) }, arcs: keptArcs, "filtered")
            GraphLaws.edgeList(filtered, arcs: keptArcs, "filtered")
            GraphLaws.bidirectional(filtered, arcs: keptArcs, "filtered")

            let memoized = MemoizedGraph(graph)
            for _ in 0 ..< 2 {
                GraphLaws.incidence(memoized, vertices: built.vertices, arcs: arcs, "memoized")
                GraphLaws.bidirectional(memoized, arcs: arcs, "memoized")
                GraphLaws.adjacency(memoized, "memoized")
            }

            let snapshot = graph.snapshot()
            GraphLaws.incidence(snapshot, vertices: built.vertices, arcs: arcs, "snapshot")
            GraphLaws.edgeList(snapshot, arcs: arcs, "snapshot")
            GraphLaws.lookup(snapshot, arcs: arcs, "snapshot")

            let lazy = LazyIncidenceGraph(neighbors: { v in spec.arcs.filter { $0.source == v }.map(\.target) })
            let intArcs = spec.arcs.map { Endpoints($0.source, $0.target) }
            let listed = lazy.withVertices(Array(spec.vertices))
            GraphLaws.incidence(listed, vertices: Array(spec.vertices), outside: [-1, spec.vertexCount], arcs: intArcs, "lazy")
            GraphLaws.lookup(listed, arcs: intArcs, "lazy")
        }
    }

    @Test func memoizingKeepsTheNeighborhoodOfItsBase() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        _ = graph.addEdge(from: a, to: b)
        GraphLaws.adjacency(graph, "AdjacencyList")
        GraphLaws.adjacency(MemoizedGraph(graph), "memoized")
    }

    @Test func reachableSnapshotsKeepExactlyTheReachablePart() async {
        await propertyCheck(count: iterations, input: GraphGen.graph(), GraphGen.vertex) { spec, rawRoot in
            let built = Built(spec)
            let root = rawRoot % spec.vertexCount
            let reachable = spec.reaches[root]
            let vertices = spec.vertices.filter { reachable[$0] }.map { built.vertices[$0] }
            let arcs = built.endpoints(spec.arcs.filter { reachable[$0.source] })
            let snapshot = built.graph.snapshot(reachableFrom: [built.vertices[root]])
            let unreachable = spec.vertices.filter { !reachable[$0] }.map { built.vertices[$0] }
            GraphLaws.incidence(snapshot, vertices: vertices, outside: unreachable, arcs: arcs, "snapshot(reachableFrom:)")

            let lazy = LazyIncidenceGraph(neighbors: { v in spec.arcs.filter { $0.source == v }.map(\.target) })
            let materialized = lazy.materialize(from: root)
            let sizes = materialized.vertexCount == vertices.count && materialized.edgeCount == arcs.count
            #expect(sizes, "materialize(from:) has \(materialized.vertexCount) vertices and \(materialized.edgeCount) edges")
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
        @Test func complementHasExactlyTheMissingPairs() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(parallel: false)) { spec in
                var matrix = AdjacencyMatrix()
                let vertices = spec.vertices.map { _ in matrix.addVertex() }
                for arc in spec.arcs { _ = matrix.addEdge(from: vertices[arc.source], to: vertices[arc.target]) }
                let present = Set(spec.arcs.map { [$0.source, $0.target] })
                var missing: [Endpoints<AdjacencyMatrix.VertexDescriptor>] = []
                for u in spec.vertices {
                    for v in spec.vertices where u != v && !present.contains([u, v]) { missing.append(Endpoints(vertices[u], vertices[v])) }
                }
                let complement = matrix.complement()
                GraphLaws.incidence(complement, vertices: vertices, arcs: missing, "complement")
                GraphLaws.edgeList(complement, arcs: missing, "complement")
                GraphLaws.lookup(complement, arcs: missing, "complement")
            }
        }
    #endif

    @Test func inlineGraphsHoldTheirEdges() async {
        await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
            let graph = InlineGraph(edges: spec.arcs.map { (source: $0.source, destination: $0.target) })
            let endpoints = Set(spec.arcs.flatMap { [$0.source, $0.target] })
            let listed = Array(graph.vertices())
            let arcs = spec.arcs.map { Endpoints($0.source, $0.target) }
            GraphLaws.incidence(graph, vertices: listed.filter { endpoints.contains($0) }, arcs: arcs, "InlineGraph")
            GraphLaws.edgeList(graph, arcs: arcs, "InlineGraph")
            GraphLaws.adjacency(graph, "InlineGraph")
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
        @Test func productsMatchTheirDefinitions() async {
            let factor = GraphGen.graph(edges: 0 ... 6, loops: false, parallel: false)
            let secondFactor = GraphGen.graph(edges: 0 ... 6, loops: false, parallel: false, recordsSeed: false)
            await propertyCheck(count: iterations, input: factor, secondFactor) { left, right in
                let g = Built(left)
                let h = Built(right)
                typealias Product = Pair<Vertex, Vertex>
                var vertices: [Product] = []
                for u in g.vertices { for v in h.vertices { vertices.append(Pair(u, v)) } }
                let gArcs = Set(g.endpoints(left.arcs))
                let hArcs = Set(h.endpoints(right.arcs))
                func arcs(_ connected: (Vertex, Vertex, Vertex, Vertex) -> Bool) -> [Endpoints<Product>] {
                    var result: [Endpoints<Product>] = []
                    for a in vertices { for b in vertices where connected(a.first, a.second, b.first, b.second) { result.append(Endpoints(a, b)) } }
                    return result
                }
                let inG = { (u: Vertex, w: Vertex) in gArcs.contains(Endpoints(u, w)) }
                let inH = { (v: Vertex, x: Vertex) in hArcs.contains(Endpoints(v, x)) }

                let cartesian = arcs { u, v, w, x in (u == w && inH(v, x)) || (v == x && inG(u, w)) }
                let product1 = CartesianProductGraph(left: g.graph, right: h.graph)
                GraphLaws.incidence(product1, vertices: vertices, arcs: cartesian, "Cartesian")
                GraphLaws.edgeList(product1, arcs: cartesian, "Cartesian")
                GraphLaws.lookup(product1, arcs: cartesian, "Cartesian")
                GraphLaws.bidirectional(product1, arcs: cartesian, "Cartesian")

                let tensor = arcs { u, v, w, x in inG(u, w) && inH(v, x) }
                let product2 = TensorProductGraph(left: g.graph, right: h.graph)
                GraphLaws.incidence(product2, vertices: vertices, arcs: tensor, "tensor")
                GraphLaws.edgeList(product2, arcs: tensor, "tensor")
                GraphLaws.lookup(product2, arcs: tensor, "tensor")
                GraphLaws.bidirectional(product2, arcs: tensor, "tensor")

                let strong = arcs { u, v, w, x in (u != w || v != x) && (u == w || inG(u, w)) && (v == x || inH(v, x)) }
                let product3 = StrongProductGraph(left: g.graph, right: h.graph)
                GraphLaws.incidence(product3, vertices: vertices, arcs: strong, "strong")
                GraphLaws.edgeList(product3, arcs: strong, "strong")
                GraphLaws.lookup(product3, arcs: strong, "strong")
                GraphLaws.bidirectional(product3, arcs: strong, "strong")

                let lexicographic = arcs { u, v, w, x in inG(u, w) || (u == w && inH(v, x)) }
                let product4 = LexicographicProductGraph(left: g.graph, right: h.graph)
                GraphLaws.incidence(product4, vertices: vertices, arcs: lexicographic, "lexicographic")
                GraphLaws.edgeList(product4, arcs: lexicographic, "lexicographic")
                GraphLaws.lookup(product4, arcs: lexicographic, "lexicographic")
                GraphLaws.bidirectional(product4, arcs: lexicographic, "lexicographic")
            }
        }
    #endif

    @Test func bipartiteViewsExistExactlyForTwoColorableGraphs() async {
        await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
            let built = Built(spec)
            let colorable = spec.isTwoColorable
            let view = BipartiteGraphView(built.graph)
            #expect((view != nil) == colorable)
            guard let view else { return }
            let left = Set(view.leftPartition())
            let right = Set(view.rightPartition())
            let partitioned = left.isDisjoint(with: right) && left.union(right) == Set(built.vertices)
            #expect(partitioned, "partitions \(left) and \(right) do not split the vertices")
            for arc in spec.arcs {
                let crosses = left.contains(built.vertices[arc.source]) != left.contains(built.vertices[arc.target])
                #expect(crosses, "edge \(arc.source)→\(arc.target) stays inside one partition")
            }
        }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
    /// Graph families have no storage. Every member up to a small size is checked against its definition.
    struct GraphFamilyLaws {
        private func check<G: BidirectionalGraph & VertexListGraph & EdgeListGraph & EdgeLookupGraph & AdjacencyGraph>(
            _ graph: G,
            _ name: String,
            vertices: Range<Int>,
            arcs: [(Int, Int)],
            sourceLocation: SourceLocation = #_sourceLocation
        ) where G.VertexDescriptor == Int {
            let outside = [-1, vertices.upperBound].filter(graph.contains(vertex:))
            #expect(outside.isEmpty, "\(name) contains \(outside)", sourceLocation: sourceLocation)
            GraphLaws.all(graph, vertices: Array(vertices), arcs: arcs.map { Endpoints($0.0, $0.1) }, name, sourceLocation: sourceLocation)
            GraphLaws.adjacency(graph, name, sourceLocation: sourceLocation)
            // These directed families expose successors as adjacent vertices. Compare both
            // directions with the mathematical definition, including sinks and sources.
            let memoized = graph.memoized()
            for vertex in vertices {
                let successors = arcs.filter { $0.0 == vertex }.map(\.1).sorted()
                let predecessors = arcs.filter { $0.1 == vertex }.map(\.0).sorted()
                let query = "\(name) at \(vertex)"
                #expect(graph.successors(of: vertex).sorted() == successors, "\(query)", sourceLocation: sourceLocation)
                #expect(graph.predecessors(of: vertex).sorted() == predecessors, "\(query)", sourceLocation: sourceLocation)
                #expect(memoized.adjacentVertices(of: vertex).sorted() == successors, "\(query)", sourceLocation: sourceLocation)
            }
        }

        @Test func familiesMatchTheirDefinitions() {
            for n in 0 ... 6 {
                let pairs = (0 ..< n).flatMap { u in (0 ..< n).filter { $0 != u }.map { (u, $0) } }
                check(CompleteGraph(vertexCount: n), "CompleteGraph(\(n))", vertices: 0 ..< n, arcs: pairs)
            }
            for n in 1 ... 7 {
                check(CycleGraph(vertexCount: n), "CycleGraph(\(n))", vertices: 0 ..< n, arcs: (0 ..< n).map { ($0, ($0 + 1) % n) })
            }
            for n in 1 ... 7 {
                check(PathGraph(vertexCount: n), "PathGraph(\(n))", vertices: 0 ..< n, arcs: (0 ..< n - 1).map { ($0, $0 + 1) })
            }
            for n in 0 ... 6 {
                check(StarGraph(leafCount: n), "StarGraph(\(n))", vertices: 0 ..< n + 1, arcs: (0 ..< n).map { (n, $0) })
            }
            for n in 3 ... 7 {
                let rim = (0 ..< n).map { ($0, ($0 + 1) % n) }
                check(WheelGraph(spokeCount: n), "WheelGraph(\(n))", vertices: 0 ..< n + 1, arcs: rim + (0 ..< n).map { (n, $0) })
            }
            for d in 0 ... 4 {
                let arcs = (0 ..< 1 << d).flatMap { u in (0 ..< d).filter { u & (1 << $0) == 0 }.map { (u, u | (1 << $0)) } }
                check(HypercubeGraph(dimension: d), "HypercubeGraph(\(d))", vertices: 0 ..< 1 << d, arcs: arcs)
            }
            for n in 1 ... 6 {
                let paths = (0 ..< n - 1).flatMap { i -> [(Int, Int)] in
                    [(i, i + 1), (n + i, n + i + 1)]
                }
                check(LadderGraph(rungCount: n), "LadderGraph(\(n))", vertices: 0 ..< 2 * n, arcs: paths + (0 ..< n).map { ($0, n + $0) })
            }
            for m in 0 ... 3 {
                for n in 0 ... 3 {
                    let arcs = (0 ..< m).flatMap { u in (m ..< m + n).map { (u, $0) } }
                    check(CompleteBipartiteGraph(leftCount: m, rightCount: n), "CompleteBipartiteGraph(\(m), \(n))", vertices: 0 ..< m + n, arcs: arcs)
                }
            }
            let outer = (0 ..< 5).map { ($0, ($0 + 1) % 5) }
            let inner = [(5, 7), (7, 9), (9, 6), (6, 8), (8, 5)]
            let spokes = (0 ..< 5).map { ($0, $0 + 5) }
            let petersen = (outer + inner + spokes).flatMap { [$0, ($0.1, $0.0)] }
            check(PetersenGraph(), "PetersenGraph", vertices: 0 ..< 10, arcs: petersen)
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    @Suite(.replaySeed)
    struct GridGraphLaws {
        @Test func gridsConnectNeighborsInTheAllowedDirections() {
            let steps: [(GridDirection, Int, Int)] = [
                (.up, 0, -1), (.right, 1, 0), (.down, 0, 1), (.left, -1, 0),
                (.upRight, 1, -1), (.downRight, 1, 1), (.downLeft, -1, 1), (.upLeft, -1, -1),
            ]
            for subset in 0 ..< 1 << steps.count where subset % 7 == 0 || subset == 255 {
                let allowed = steps.indices.filter { subset & (1 << $0) != 0 }.map { steps[$0] }
                for width in 0 ... 3 {
                    for height in 0 ... 3 {
                        let grid = GridGraph(width: width, height: height, allowedDirections: .init(allowed.map(\.0)))
                        var vertices: [GridGraph.Vertex] = []
                        var arcs: [Endpoints<GridGraph.Vertex>] = []
                        for y in 0 ..< height {
                            for x in 0 ..< width {
                                vertices.append(.init(x: x, y: y))
                                for (_, dx, dy) in allowed where (0 ..< width).contains(x + dx) && (0 ..< height).contains(y + dy) {
                                    arcs.append(Endpoints(.init(x: x, y: y), .init(x: x + dx, y: y + dy)))
                                }
                            }
                        }
                        let name = "GridGraph(\(width)×\(height), \(allowed.map(\.0)))"
                        GraphLaws.incidence(grid, vertices: vertices, arcs: arcs, name)
                        GraphLaws.edgeList(grid, arcs: arcs, name)
                        GraphLaws.bidirectional(grid, arcs: arcs, name)
                        GraphLaws.lookup(grid, arcs: arcs, name)
                    }
                }
            }
        }
    }
#endif
