#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    import Graphs
    import PropertyBased
    import Testing

    /// Planarity answers carry certificates that are checked here without the library: a planar answer
    /// must come with a rotation system whose faces satisfy Euler's formula, a non-planar answer with a
    /// subdivision of K5 or K3,3 inside the graph. Every planarity test must agree with the certified
    /// answer, and a planar drawing must have no crossings.
    ///
    /// Planarity concerns the underlying simple graph, so loops, parallel edges and directions are ignored.
    @Suite(.replaySeed)
    struct PlanarityProperties {
        /// Graphs on up to nine vertices with up to 40 edges. `GraphGen.graph` is too sparse: about one of
        /// its graphs in fifty is non-planar.
        static var graphs: Generator<GraphSpec, some SendableSequenceType> {
            zip(Replay.probe, Gen.int(in: 1 ... 9), zip(Gen.int(in: 0 ... 8), Gen.int(in: 0 ... 8)).array(of: 0 ... 40))
                .map { _, span, raw in
                    GraphSpec(vertexCount: span, arcs: raw.map { Arc(source: $0 % span, target: $1 % span, weight: 1) })
                }
        }

        /// Random subgraphs of a triangulated grid of up to 6 x 6 vertices, which are planar, with the
        /// vertices relabeled at random and up to two random edges added, which often makes them non-planar.
        static var gridGraphs: Generator<GraphSpec, some SendableSequenceType> {
            zip(
                Replay.probe,
                zip(Gen.int(in: 2 ... 6), Gen.int(in: 2 ... 6)),
                Gen.int(in: 0 ... 15).array(of: 36),
                Gen.int(in: 0 ... 999).array(of: 36),
                zip(Gen.int(in: 0 ... 35), Gen.int(in: 0 ... 35)).array(of: 0 ... 2)
            )
            .map { _, size, cells, keys, extra in
                let (width, height) = size
                let n = width * height
                let label = permutation(keys, count: n)
                var arcs: [Arc] = []
                func join(_ a: Int, _ b: Int) { arcs.append(Arc(source: label[a], target: label[b], weight: 1)) }
                for y in 0 ..< height {
                    for x in 0 ..< width {
                        let v = y * width + x
                        let bits = cells[v]
                        if bits & 1 != 0 && x + 1 < width { join(v, v + 1) }
                        if bits & 2 != 0 && y + 1 < height { join(v, v + width) }
                        if bits & 4 != 0 && x + 1 < width && y + 1 < height {
                            if bits & 8 != 0 { join(v, v + width + 1) } else { join(v + 1, v + width) }
                        }
                    }
                }
                for (a, b) in extra { join(a % n, b % n) }
                return GraphSpec(vertexCount: n, arcs: arcs)
            }
        }

        @Test func planarityAnswersCarryCertificates() async {
            await propertyCheck(count: iterations, input: Self.graphs) { checkPlanarity($0) }
        }

        @Test func planarityAnswersCarryCertificatesOnGrids() async {
            await propertyCheck(count: iterations, input: Self.gridGraphs) { checkPlanarity($0) }
        }

        private func checkPlanarity(_ spec: GraphSpec) {
            let built = Built(spec)
            let result = built.graph.planarEmbedding(using: .leftRight())
            let (certified, problem) = built.checkCertificate(result)
            verify(
                problem == nil,
                else: Counterexample(
                    summary: "the Left-Right embedding's \(certified ? "planar embedding" : "Kuratowski subgraph") is not a valid certificate",
                    call: "graph.planarEmbedding(using: .leftRight())",
                    spec: spec,
                    expected: certified ? "a rotation system of the simple graph satisfying Euler's formula" : "a subdivision of K5 or K3,3",
                    actual: "\(built.describe(result)): \(problem ?? "")"
                )
            )
            guard problem == nil else { return }

            let tests: [(String, Bool)] = [
                ("leftRight", built.graph.isPlanar(using: .leftRight())),
                ("eulerFormula", built.graph.isPlanar(using: .eulerFormula())),
            ]
            for (name, answer) in tests {
                verify(
                    answer == certified,
                    else: Counterexample(
                        summary: "\(name) planarity disagrees with the certified answer",
                        call: "graph.isPlanar(using: .\(name)())",
                        spec: spec,
                        expected: "\(certified), certified by \(built.describe(result))",
                        actual: "\(answer)",
                        assertion: "result == \(certified)"
                    )
                )
            }

            let drawing = built.graph.planarDrawing(using: .chrobakPayne())
            let drawingProblem = built.drawingProblem(drawing, planar: certified)
            verify(
                drawingProblem == nil,
                else: Counterexample(
                    summary: "the Chrobak-Payne drawing is wrong",
                    call: "graph.planarDrawing(using: .chrobakPayne())",
                    spec: spec,
                    expected: certified ? "a straight-line drawing without crossings on the (2n - 4) x (n - 2) grid" : "nil, the graph is not planar",
                    actual: drawingProblem ?? ""
                )
            )
        }
    }

    extension GraphSpec {
        /// Distinct neighbors in the underlying simple graph, without loops.
        var simpleNeighbors: [Set<Int>] {
            var neighbors = Array(repeating: Set<Int>(), count: vertexCount)
            for arc in arcs where arc.source != arc.target {
                neighbors[arc.source].insert(arc.target)
                neighbors[arc.target].insert(arc.source)
            }
            return neighbors
        }

        /// Edges of the underlying simple graph as `[smaller, larger]` pairs.
        var simpleEdges: [[Int]] {
            Set(arcs.filter { $0.source != $0.target }.map { [min($0.source, $0.target), max($0.source, $0.target)] }).sorted {
                $0.lexicographicallyPrecedes($1)
            }
        }
    }

    extension Built {
        func checkCertificate(_ result: PlanarEmbeddingResult<Vertex>) -> (planar: Bool, problem: String?) {
            switch result {
                case .planar(let embedding): return (true, embeddingProblem(embedding))
                case .nonPlanar(let subgraph): return (false, kuratowskiProblem(subgraph))
            }
        }

        func describe(_ result: PlanarEmbeddingResult<Vertex>) -> String {
            switch result {
                case .planar(let embedding):
                    let rotations = vertices.indices.map { i in "\(i): \(embedding.neighbors(of: vertices[i]).map { vertexIDs[$0] ?? -1 })" }
                    return "planar, rotations [\(rotations.joined(separator: "; "))]"
                case .nonPlanar(let subgraph):
                    let branch = subgraph.branchVertices.map { vertexIDs[$0] ?? -1 }
                    let edges = subgraph.edges.map { $0.map { vertexIDs[$0] ?? -1 } }
                    return "non-planar, \(subgraph.kind) with branch vertices \(branch) and edges \(edges)"
            }
        }

        /// Why `embedding` does not certify planarity, or `nil` when it does.
        ///
        /// Each rotation must list the vertex's simple-graph neighbors once each. Tracing faces with
        /// "next neighbor around the far end" must then give V - E + F = 2 for every component with an edge.
        func embeddingProblem(_ embedding: PlanarEmbedding<Vertex>) -> String? {
            let neighbors = spec.simpleNeighbors
            guard Set(embedding.rotationSystem.keys) == Set(vertices) else { return "rotation keys differ from the vertex set" }
            var rotation: [[Int]] = []
            for v in spec.vertices {
                let listed = embedding.neighbors(of: vertices[v]).map { vertexIDs[$0] ?? -1 }
                guard listed.count == neighbors[v].count, Set(listed) == neighbors[v] else {
                    return "vertex \(v) lists \(listed), but its neighbors are \(neighbors[v].sorted())"
                }
                rotation.append(listed)
            }
            var visited = Set<[Int]>()
            var faces = 0
            for u in spec.vertices {
                for v in rotation[u] where !visited.contains([u, v]) {
                    faces += 1
                    var (from, to) = (u, v)
                    while visited.insert([from, to]).inserted {
                        let around = rotation[to]
                        let next = around[(around.firstIndex(of: from)! + 1) % around.count]
                        (from, to) = (to, next)
                    }
                }
            }
            let reported = embedding.faceCount
            guard reported == faces else { return "faceCount reports \(reported), but tracing the rotations gives \(faces)" }
            let withEdges = spec.vertices.filter { !neighbors[$0].isEmpty }
            let components = spec.weakComponents.filter { !$0.isDisjoint(with: withEdges) }.count
            let euler = withEdges.count - spec.simpleEdges.count + faces
            guard euler == 2 * components else {
                let sum = "V - E + F = \(withEdges.count) - \(spec.simpleEdges.count) + \(faces) = \(euler)"
                return "\(sum), but \(components) component(s) with edges need \(2 * components)"
            }
            let libraryFaces = embedding.faces().count
            guard libraryFaces == faces else { return "faces() lists \(libraryFaces) faces, but the rotation system has \(faces)" }
            return nil
        }

        /// Why `subgraph` is not a subdivision of K5 or K3,3 inside the graph, or `nil` when it is.
        func kuratowskiProblem(_ subgraph: KuratowskiSubgraph<Vertex>) -> String? {
            let neighbors = spec.simpleNeighbors
            let branch = subgraph.branchVertices.map { vertexIDs[$0] ?? -1 }
            let branchDegree = subgraph.kind == .k5 ? 4 : 3
            guard branch.count == (subgraph.kind == .k5 ? 5 : 6), Set(branch).count == branch.count else {
                return "\(branch.count) branch vertices \(branch) for \(subgraph.kind)"
            }
            var adjacency: [Int: [Int]] = [:]
            var seen = Set<[Int]>()
            for edge in subgraph.edges {
                let ends = edge.map { vertexIDs[$0] ?? -1 }
                guard ends.count == 2, ends[0] != ends[1], neighbors.indices.contains(ends[0]), neighbors[ends[0]].contains(ends[1]) else {
                    return "edge \(ends) is not an edge of the graph"
                }
                guard seen.insert(ends.sorted()).inserted else { return "edge \(ends) appears twice" }
                adjacency[ends[0], default: []].append(ends[1])
                adjacency[ends[1], default: []].append(ends[0])
            }
            let branchSet = Set(branch)
            for (v, around) in adjacency {
                let degree = branchSet.contains(v) ? branchDegree : 2
                guard around.count == degree else { return "vertex \(v) has degree \(around.count) in the subgraph, not \(degree)" }
            }
            // Follow each path from a branch vertex through degree-2 vertices to the next branch vertex.
            var pairs: [[Int]: Int] = [:]
            var traced = 0
            for start in branch {
                for first in adjacency[start] ?? [] {
                    var (previous, current, length) = (start, first, 1)
                    while !branchSet.contains(current) {
                        guard length <= subgraph.edges.count, let next = adjacency[current]?.first(where: { $0 != previous }) else {
                            return "the path from \(start) through \(first) does not reach a branch vertex"
                        }
                        (previous, current, length) = (current, next, length + 1)
                    }
                    guard current != start else { return "a path from \(start) returns to it" }
                    pairs[[min(start, current), max(start, current)], default: 0] += 1
                    traced += length
                }
            }
            guard traced == 2 * subgraph.edges.count else { return "some edges lie on no path between branch vertices" }
            guard pairs.values.allSatisfy({ $0 == 2 }) else { return "two branch vertices are joined by more than one path" }
            let joined = Set(pairs.keys)
            if subgraph.kind == .k5 {
                guard joined.count == 10 else { return "paths join \(joined.count) pairs of branch vertices, not all 10" }
            } else {
                let side = Set(branch.filter { joined.contains([min(branch[0], $0), max(branch[0], $0)]) })
                let other = branchSet.subtracting(side)
                let crossing = Set(side.flatMap { a in other.map { b in [min(a, b), max(a, b)] } })
                guard side.count == 3, joined == crossing else { return "paths \(joined.sorted { $0.lexicographicallyPrecedes($1) }) do not form K3,3" }
            }
            return nil
        }

        /// Why `drawing` is not a crossing-free straight-line drawing on the documented grid, or `nil`.
        func drawingProblem(_ drawing: PlanarDrawing<Vertex>?, planar: Bool) -> String? {
            guard planar else { return drawing == nil ? nil : "a drawing of a non-planar graph" }
            guard let drawing else { return "nil for a planar graph" }
            var points: [(x: Int, y: Int)] = []
            for v in spec.vertices {
                guard let point = drawing.positions[vertices[v]] else { return "vertex \(v) has no position" }
                points.append((point.x, point.y))
            }
            let listing = points.enumerated().map { "\($0): (\($1.x), \($1.y))" }.joined(separator: ", ")
            let n = spec.vertexCount
            if n >= 3, let outside = points.firstIndex(where: { !(0 ... 2 * n - 4).contains($0.x) || !(0 ... n - 2).contains($0.y) }) {
                return "vertex \(outside) lies outside the \(2 * n - 4) x \(n - 2) grid; positions \(listing)"
            }
            for i in points.indices {
                for j in points.indices where j > i && points[i] == points[j] {
                    return "vertices \(i) and \(j) share a position; positions \(listing)"
                }
            }
            func orientation(_ a: Int, _ b: Int, _ c: Int) -> Int {
                let value = (points[b].x - points[a].x) * (points[c].y - points[a].y) - (points[b].y - points[a].y) * (points[c].x - points[a].x)
                return value.signum()
            }
            func onSegment(_ v: Int, _ a: Int, _ b: Int) -> Bool {
                orientation(a, b, v) == 0 && (min(points[a].x, points[b].x) ... max(points[a].x, points[b].x)).contains(points[v].x)
                    && (min(points[a].y, points[b].y) ... max(points[a].y, points[b].y)).contains(points[v].y)
            }
            let edges = spec.simpleEdges
            for edge in edges {
                for v in spec.vertices where !edge.contains(v) && onSegment(v, edge[0], edge[1]) {
                    return "vertex \(v) lies on edge \(edge); positions \(listing)"
                }
            }
            for (index, e) in edges.enumerated() {
                for f in edges[(index + 1)...] where Set(e).isDisjoint(with: f) {
                    let crosses =
                        orientation(e[0], e[1], f[0]) * orientation(e[0], e[1], f[1]) < 0
                        && orientation(f[0], f[1], e[0]) * orientation(f[0], f[1], e[1]) < 0
                    if crosses { return "edges \(e) and \(f) cross; positions \(listing)" }
                }
            }
            return nil
        }
    }
#endif
