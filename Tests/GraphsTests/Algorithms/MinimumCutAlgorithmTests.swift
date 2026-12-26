#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @testable import Graphs
    import Testing

    struct MinimumCutAlgorithmTests {

        @Test func cutLookupAcceptsEitherIncidence() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            let view = graph.undirected()
            let result = try #require(view.minimumCut(using: .stoerWagner(weight: .uniform(1))))
            #expect(result.cutEdges.count == 1)
            for vertex in [a, b] {
                for edge in view.outgoingEdges(of: vertex) {
                    #expect(result.isCutEdge(edge))
                }
            }
        }

        /// The edges around C weigh 300, which UInt8 cannot hold. The minimum cut separates D and weighs 1.
        @Test func heavyCutsCanWeighMoreThanTheTypeHolds() throws {
            let roads = WeightedGraph<String, UInt8>(edges: [("A", "B", 200), ("A", "C", 100), ("B", "C", 200), ("A", "D", 1)]).undirected()
            var weights: [UInt8] = []
            typealias Algorithm = StoerWagner<UndirectedGraphView<WeightedGraph<String, UInt8>>, UInt8>
            let cut = try #require(
                roads.minimumCut(using: Algorithm(weight: .value).observing(Algorithm.EventCases.vertexAdded) { weights.append($0.weight) })
            )
            #expect(cut.cutWeight == 1)
            #expect(cut.partitionA == ["D"] || cut.partitionB == ["D"])
            #expect(weights.contains(255))
        }

        @Test func smallWeightTypesFindTheSameCut() {
            var compared = 0
            for round in 0 ..< 200 {
                let count = 2 + round % 6
                let wide = WeightedGraph<Int, UInt>(
                    vertices: Array(0 ..< count),
                    edges: (0 ..< 2 * count).map { _ in (Int.random(in: 0 ..< count), Int.random(in: 0 ..< count), UInt.random(in: 0 ... 255)) }
                )
                guard let expected = wide.undirected().minimumCut(weight: .value), expected.cutWeight <= 255 else { continue }
                let cut = wide.mapEdgeValues { UInt8($0) }.undirected().minimumCut(weight: .value)
                #expect(cut.map { UInt($0.cutWeight) } == expected.cutWeight)
                #expect(cut?.partitionB == expected.partitionB)
                compared += 1
            }
            #expect(compared > 20)
        }

        /// Sparse graphs find the next vertex with a heap and dense graphs with a scan. Both take the most tightly connected vertex,
        /// and the one listed first on a tie.
        @Test(arguments: [(150, 170), (150, 400), (40, 300), (12, 0)])
        func everyPhaseAddsTheMostTightlyConnectedVertex(count: Int, edges: Int) throws {
            for negative in [false, true] {
                let arcs = (0 ..< edges).map { _ in
                    (Int.random(in: 0 ..< count), Int.random(in: 0 ..< count), Int.random(in: negative ? -2 ... 5 : 0 ... 5))
                }
                var weights = Array(repeating: Array(repeating: 0, count: count), count: count)
                for (source, destination, weight) in arcs where source != destination {
                    weights[source][destination] += weight
                    weights[destination][source] += weight
                }
                var active = Array(0 ..< count)
                var waiting: [Int: Int] = [:]
                var cuts: [Int] = []
                let graph = WeightedGraph(vertices: Array(0 ..< count), edges: arcs).undirected()
                let algorithm = StoerWagner<UndirectedGraphView<WeightedGraph<Int, Int>>, Int>(weight: .value)
                let cut = try #require(
                    graph.minimumCut(
                        using: algorithm.observing { event in
                            switch event {
                                case .phaseStarted:
                                    waiting = Dictionary(uniqueKeysWithValues: active.map { ($0, 0) })
                                case .vertexAdded(let addition):
                                    let next = waiting.min { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
                                    #expect(addition.vertex == next?.key)
                                    #expect(addition.weight == next?.value)
                                    waiting[addition.vertex] = nil
                                    for vertex in waiting.keys { waiting[vertex]! += weights[addition.vertex][vertex] }
                                case .phaseCompleted(let phase):
                                    cuts.append(phase.cutWeight)
                                case .verticesMerged(let merge):
                                    active.removeAll { $0 == merge.removed }
                                    for vertex in active where vertex != merge.retained {
                                        weights[merge.retained][vertex] += weights[merge.removed][vertex]
                                        weights[vertex][merge.retained] += weights[merge.removed][vertex]
                                    }
                                default: break
                            }
                        }
                    )
                )
                #expect(cuts.count == count - 1)
                #expect(cut.cutWeight == cuts.min())
            }
        }

        /// Each phase started from an arbitrary set member and broke connectivity ties in dictionary order,
        /// so among equally light cuts the one returned changed from call to call. On the separate edges
        /// 0–1 and 2–3, partitionA was {0, 1} on some calls and {2, 3} on others.
        @Test func repeatedCallsReturnTheSameCut() throws {
            var graph = AdjacencyList()
            let v = (0 ..< 4).map { _ in graph.addVertex() }
            graph.addEdge(from: v[0], to: v[1]) { $0.weight = 1 }
            graph.addEdge(from: v[2], to: v[3]) { $0.weight = 1 }
            let undirected = graph.undirected()
            let weight = undirected.costFromBase(CostDefinition<AdjacencyList, Double>.property(\.weight))
            var partitions = Set<Set<AdjacencyList.VertexDescriptor>>()
            for size in 1 ... 20 {
                _ = [Int](repeating: size, count: size * 7)
                let viewCut = try #require(undirected.minimumCut(using: .stoerWagner(weight: weight)))
                let baseCut = try #require(graph.minimumCut(using: .stoerWagner(weight: .property(\.weight))))
                partitions.insert(viewCut.partitionA)
                partitions.insert(baseCut.partitionA)
            }

            #expect(partitions.count == 1)
        }

        @Test func singleVertex() {
            var graph = AdjacencyList()
            graph.addVertex { $0.label = "A" }

            let result = graph.minimumCut(using: .stoerWagner(weight: .property(\.weight)))

            #expect(result == nil)
        }

        private typealias Link = (u: Int, v: Int, weight: Double)
        private static let triangle: [Link] = [(0, 1, 1), (1, 2, 2), (0, 2, 10)]

        private func makeGraph(_ count: Int, _ links: [Link]) -> AdjacencyList {
            var graph = AdjacencyList()
            let vertices = (0 ..< count).map { _ in graph.addVertex() }
            for (u, v, weight) in links {
                graph.addEdge(from: vertices[u], to: vertices[v]) { $0.weight = weight }
                graph.addEdge(from: vertices[v], to: vertices[u]) { $0.weight = weight }
            }
            return graph
        }

        // Pin the last vertex outside the subset to visit each nontrivial cut once.
        // Each crossing link contributes both stored directions.
        private func minimumWeight(_ count: Int, _ links: [Link]) -> Double {
            var best = Double.infinity
            for mask in 1 ..< (1 << (count - 1)) {
                var total = 0.0
                for (u, v, weight) in links where ((mask >> u) & 1) != ((mask >> v) & 1) {
                    total += 2 * weight
                }
                best = min(best, total)
            }
            return best
        }

        private func check(_ count: Int, _ links: [Link]) throws {
            let graph = makeGraph(count, links)
            #expect(graph.edgeCount == 2 * links.count)
            let result = try #require(graph.minimumCut(using: .stoerWagner(weight: .property(\.weight))))
            let a = result.partitionA
            let b = result.partitionB
            #expect(!a.isEmpty && !b.isEmpty)
            #expect(a.isDisjoint(with: b))
            #expect(a.union(b) == Set(graph.vertices()))
            #expect(result.cutWeight == minimumWeight(count, links))

            var crossing: [AdjacencyList.EdgeDescriptor] = []
            var weight = 0.0
            for edge in graph.edges() {
                let crosses = a.contains(graph.source(of: edge)!) != a.contains(graph.destination(of: edge)!)
                #expect(result.isCutEdge(edge) == crosses)
                if crosses {
                    crossing.append(edge)
                    weight += graph[edge].weight
                }
            }
            #expect(result.cutEdges == crossing)
            #expect(result.cutWeight == weight)
        }

        @Test func weightedCuts() throws {
            try check(2, [(0, 1, 3)])
            try check(3, Self.triangle)
            try check(3, [(0, 1, 1), (1, 2, 1), (0, 2, 100)])
            try check(4, [(0, 1, 3), (1, 2, 1), (2, 3, 5)])
            try check(4, [(0, 1, 1), (1, 2, 1), (2, 3, 1), (0, 3, 10)])
            try check(4, [(0, 1, 0), (0, 1, 2), (1, 2, 8), (2, 3, 9), (0, 0, 100)])
            try check(
                6,
                [
                    (0, 1, 10), (1, 2, 10), (0, 2, 10),
                    (3, 4, 10), (4, 5, 10), (3, 5, 10),
                    (2, 3, 1),
                ]
            )
        }

        @Test(arguments: 0 ..< 729)
        func fourVertexCuts(_ code: Int) throws {
            // Six unordered pairs, each absent or weighted one or two.
            var digits = code
            var links: [Link] = []
            for u in 0 ..< 4 {
                for v in (u + 1) ..< 4 {
                    let weight = digits % 3
                    digits /= 3
                    if weight != 0 { links.append((u, v, Double(weight))) }
                }
            }
            try check(4, links)
        }

        /// Vertices 1 and 2 have no edges, so splitting them off is free. The search followed outgoing edges only
        /// and returned a cut of 5.
        @Test func oneWayEdgesJoinBothEndpoints() throws {
            let roads = WeightedGraph<Int, Int>(vertices: Array(0 ..< 6), edges: [(4, 3, 9), (5, 0, 5)])
            let cut = try #require(roads.minimumCut(weight: .value))
            #expect(cut.cutWeight == 0)
            #expect(cut.cutEdges.isEmpty)
        }

        @Test(arguments: 0 ..< 729)
        func oneWayCutsMatchTheUndirectedView(_ code: Int) throws {
            // Six unordered pairs, each absent or joined by one edge in either direction. Weights are all different.
            var digits = code
            var edges: [(Int, Int, Int)] = []
            for u in 0 ..< 4 {
                for v in (u + 1) ..< 4 {
                    let weight = 1 << edges.count
                    if digits % 3 == 1 { edges.append((u, v, weight)) }
                    if digits % 3 == 2 { edges.append((v, u, weight)) }
                    digits /= 3
                }
            }
            let graph = WeightedGraph<Int, Int>(vertices: Array(0 ..< 4), edges: edges)
            let cut = try #require(graph.minimumCut(weight: .value))
            let expected = try #require(graph.undirected().minimumCut(weight: .value))
            #expect(cut.cutWeight == expected.cutWeight)
            #expect(cut.partitionA == expected.partitionA)
            #expect(cut.partitionB == expected.partitionB)
            #expect(cut.cutEdges == expected.cutEdges.map(\.base))
        }

        /// An edge in each direction counts as two, both in the result and in the phase that found it.
        @Test func phasesReportTheWeightOfTheirCut() throws {
            typealias Algorithm = StoerWagner<WeightedGraph<Int, Int>, Int>
            let graph = WeightedGraph<Int, Int>(edges: [(0, 1, 3), (1, 0, 4), (1, 2, 20), (2, 1, 20)])
            var best: [Int] = []
            let cut = try #require(
                graph.minimumCut(using: Algorithm(weight: .value).observing(Algorithm.EventCases.minimumCutImproved) { best.append($0) })
            )
            #expect(cut.cutWeight == 7)
            #expect(best.last == 7)
        }

        @Test func convenienceAPI() throws {
            let graph = makeGraph(2, [(0, 1, 5)])
            let result = try #require(graph.minimumCut(weight: .property(\.weight)))
            #expect(result.cutWeight == 10)
        }

        @Test func composedObservationsReceiveAllEvents() {
            let graph = makeGraph(3, Self.triangle)
            enum Step: Equatable {
                case start(Int)
                case add
                case finish(Int)
                case merge
                case improve
            }
            var first: [Step] = []
            var second: [Step] = []
            typealias Cases = StoerWagner<AdjacencyList, Double>.EventCases
            let algorithm = StoerWagner<AdjacencyList, Double>(weight: .property(\.weight))
                .observing(Cases.phaseStarted) { first.append(.start($0)) }
                .observing(Cases.vertexAdded) { _ in first.append(.add) }
                .observing(Cases.phaseCompleted) { first.append(.finish($0.phase)) }
                .observing(Cases.verticesMerged) { _ in first.append(.merge) }
                .observing(Cases.minimumCutImproved) { _ in first.append(.improve) }
                .observing(Cases.phaseStarted) { second.append(.start($0)) }
                .observing(Cases.vertexAdded) { _ in second.append(.add) }
                .observing(Cases.phaseCompleted) { second.append(.finish($0.phase)) }
                .observing(Cases.verticesMerged) { _ in second.append(.merge) }
                .observing(Cases.minimumCutImproved) { _ in second.append(.improve) }

            _ = graph.minimumCut(using: algorithm)
            #expect(first == second)
            #expect(
                first == [
                    .start(0), .add, .add, .add, .finish(0), .improve, .merge,
                    .start(1), .add, .add, .finish(1), .merge,
                ]
            )
        }
    }
#endif
