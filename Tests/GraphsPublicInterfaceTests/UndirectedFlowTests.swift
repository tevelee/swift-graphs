#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    /// Flow can use an edge of an undirected graph either way, whichever way the base graph stores it.
    struct UndirectedFlowTests {
        typealias Roads = UndirectedGraphView<WeightedGraph<String, Int>>
        typealias Road = Roads.EdgeDescriptor

        /// Every route from A to D runs against the stored direction of at least one road.
        static let roads: Roads = {
            var graph = WeightedGraph<String, Int>()
            graph.addEdge(from: "B", to: "A", value: 4)
            graph.addEdge(from: "A", to: "C", value: 2)
            graph.addEdge(from: "B", to: "C", value: 3)
            graph.addEdge(from: "D", to: "B", value: 3)
            graph.addEdge(from: "D", to: "C", value: 5)
            return graph.undirected()
        }()

        private var capacity: CostDefinition<Roads, Int> { Self.roads.costFromBase(.value) }

        private func road(_ start: String, _ end: String) throws -> Road {
            try edge(from: start, to: end, in: Self.roads)
        }

        /// The first edge out of `start` that leads to `end`.
        private func edge<G: IncidenceGraph>(from start: G.VertexDescriptor, to end: G.VertexDescriptor, in graph: G) throws -> G.EdgeDescriptor
        where G.VertexDescriptor: Equatable {
            try #require(graph.outgoingEdges(of: start).first { graph.destination(of: $0) == end })
        }

        @Test func oneRoadCarriesFlowBothWays() throws {
            var graph = WeightedGraph<String, Int>()
            graph.addEdge(from: "A", to: "B", value: 2)
            let road = graph.undirected()
            for (start, end) in [("A", "B"), ("B", "A")] {
                let flow = road.flow(from: start, to: end).maximum(capacity: road.costFromBase(.value))
                let along = try edge(from: start, to: end, in: road)
                let against = try edge(from: end, to: start, in: road)
                #expect(flow.flowValue == 2)
                #expect(flow.flow(through: along) == 2 && flow.flow(through: against) == 0)
                #expect(flow.residualCapacity(of: along) == 0 && flow.residualCapacity(of: against) == 2)
                #expect(flow.cutEdges == [along])
                #expect(flow.isCutEdge(along) && flow.isCutEdge(against))
                #expect(flow.minimumCut.isCutEdge(against))
                #expect(flow.saturatedEdges(in: road) == [along])
                func saturated<G: EdgeListGraph<String, Road>>(_ graph: G) -> [Road] {
                    flow.saturatedEdges(in: graph)
                }
                #expect(saturated(road) == [along])
                let copy = MaximumFlowResult(
                    flowValue: flow.flowValue,
                    edgeFlows: flow.edgeFlows,
                    residualCapacities: flow.residualCapacities,
                    cutEdges: flow.cutEdges,
                    sourceSideVertices: flow.sourceSideVertices,
                    sinkSideVertices: flow.sinkSideVertices
                )
                #expect(copy.saturatedEdges(in: road) == [along])
                #expect(copy.isCutEdge(along) && !copy.isCutEdge(against))
            }
        }

        @Test func oppositeDirectedEdgesRemainSeparate() {
            let input = InlineGraph(edges: [(0, 1), (1, 0)])
            let flow = input.flow(from: 0, to: 1).maximum(capacity: .uniform(1))
            let forward = SimpleEdge(source: 0, destination: 1)
            let backward = SimpleEdge(source: 1, destination: 0)
            #expect(flow.cutEdges == [forward])
            #expect(flow.isCutEdge(forward) && !flow.isCutEdge(backward))
            #expect(!flow.minimumCut.isCutEdge(backward))
        }

        @Test func everyStrategyFindsTheWholeFlow() throws {
            try checkWholeFlow("Dinic", .dinic(capacity: capacity))
            try checkWholeFlow("Edmonds–Karp", .edmondsKarp(capacity: capacity))
            try checkWholeFlow("Ford–Fulkerson", .fordFulkerson(capacity: capacity))
            try checkWholeFlow("Ford–Fulkerson by depth", .fordFulkerson(capacity: capacity).augmentingPaths(using: .dfs()))
        }

        private func checkWholeFlow(_ name: String, _ strategy: some MaximumFlowAlgorithm<Roads, Int>) throws {
            for (start, end) in [("A", "D"), ("D", "A")] {
                let flow = Self.roads.flow(from: start, to: end).maximum(using: strategy)
                #expect(flow.flowValue == 6, "\(name) from \(start) to \(end)")
                try flow.verify(in: Self.roads, from: start, to: end, capacity: capacity)
                let rebuilt = MinimumCutResult(
                    in: Self.roads,
                    cutWeight: flow.flowValue,
                    partitionA: flow.sourceSideVertices,
                    partitionB: flow.sinkSideVertices,
                    cutEdges: flow.cutEdges
                )
                #expect(flow.minimumCut == rebuilt)
                for edge in Self.roads.edges() {
                    let from = try #require(Self.roads.source(of: edge))
                    let to = try #require(Self.roads.destination(of: edge))
                    let back = try road(to, from)
                    #expect(flow.flow(through: edge) == 0 || flow.flow(through: back) == 0, "\(name), \(from)–\(to)")
                }

                var stored = DictionaryPropertyMap<Road, Int>(defaultValue: -1)
                let total = Self.roads.flow(from: start, to: end).maximum(storingEdgeFlowsIn: &stored, using: strategy)
                #expect(total == 6, "\(name) from \(start) to \(end)")
                #expect(flow.edgeFlows.count == 10, "\(name) reports both directions of each road")
                for (edge, amount) in flow.edgeFlows { #expect(stored[edge] == amount, "\(name)") }
            }
        }

        @Test func residualGraphKeepsBothDirections() throws {
            var graph = WeightedGraph<String, Int>()
            graph.addEdge(from: "B", to: "A", value: 5)
            graph.addEdge(from: "B", to: "C", value: 3)
            let roads = graph.undirected()
            let flow = roads.flow(from: "A", to: "C").maximum(capacity: roads.costFromBase(.value))
            let residual = flow.residualGraph(in: roads)
            // Three of the five units are in use. All of them can turn back, and five more can follow.
            #expect(residual.edges(from: "A", to: "B").map { residual[$0].capacity } == [2])
            #expect(residual.edges(from: "B", to: "A").map { residual[$0].capacity }.sorted() == [3, 5])
            #expect(residual.edges(from: "B", to: "C").isEmpty)
        }

        @Test func filteredRoadsKeepTheirDirections() throws {
            typealias Open = FilteredGraphView<Roads>
            let capacity = CostDefinition<Open, Int> { edge, open in open.base.base[edge.base] }
            let open = Self.roads.filterVertices { $0 != "C" }
            #expect(open.flow(from: "A", to: "D").maximum(capacity: capacity).flowValue == 3)
            // Closing one direction of each road leaves a directed graph.
            let oneWay = Self.roads.filterEdges { !$0.flipped }
            #expect(oneWay.flow(from: "A", to: "D").maximum(capacity: capacity).flowValue == 0)
            let flow = oneWay.flow(from: "D", to: "C").maximum(capacity: capacity)
            #expect(flow.flowValue == 8)
            let along = try road("D", "C")
            let against = try road("C", "D")
            #expect(flow.isCutEdge(along) && !flow.isCutEdge(against))
        }

        /// Each road has one incidence at either end. Equal roads share an identity.
        private struct ParallelRoads: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
            let listed: [Bool]

            func vertices() -> [Bool] { [false, true] }
            func edges() -> [Bool] { listed }
            func outgoingEdges(of vertex: Bool) -> [Bool] { Array(repeating: vertex, count: listed.count) }
            func source(of edge: Bool) -> Bool? { edge }
            func destination(of edge: Bool) -> Bool? { !edge }
            func edgeIdentity(of edge: Bool) -> Int { 0 }
        }

        @Test func equalRoadsMayBeListedInEitherDirection() throws {
            for count in 1 ... 5 {
                for forward in 0 ... count {
                    let roads = ParallelRoads(listed: (0 ..< count).map { $0 < forward })
                    for start in [false, true] {
                        let flow = roads.flow(from: start, to: !start).maximum(capacity: .uniform(1))
                        #expect(flow.flowValue == count)
                        #expect(flow.cutEdges == Array(repeating: start, count: count))
                        let cut = MinimumCutResult(
                            in: roads,
                            cutWeight: count,
                            partitionA: [start],
                            partitionB: [!start],
                            cutEdges: roads.listed
                        )
                        #expect(flow.minimumCut == cut)
                        #expect(flow.residualCapacity(of: !start) == count)
                        try flow.verify(in: roads, from: start, to: !start, capacity: .uniform(1))

                        let priced = roads.flow(from: start, to: !start).minimumCost(capacity: .uniform(1), unitCost: .uniform(2))
                        #expect(priced.flowValue == count && priced.totalCost == 2 * count)
                    }
                }
            }
        }

        @Test func equivalentCutsMayListTheSameRoadInEitherDirection() throws {
            let roads = ParallelRoads(listed: [true, false])
            let cut = try #require(roads.minimumCut(weight: .uniform(1)))
            for edges in [[false, true], [true, true], [false, false]] {
                let copy = MinimumCutResult(in: roads, cutWeight: 2, partitionA: cut.partitionA, partitionB: cut.partitionB, cutEdges: edges)
                #expect(copy == cut)
                #expect(copy.isCutEdge(false) && copy.isCutEdge(true))
            }
            // Listing each incidence as a separate edge gives the same membership but twice as many edges.
            let separate = MinimumCutResult(cutWeight: 2, partitionA: cut.partitionA, partitionB: cut.partitionB, cutEdges: [false, true, false, true])
            #expect(separate != cut)
        }

        @Test func twoRoadsCannotCertifyThreeUnitsOfFlow() {
            let three = ParallelRoads(listed: [false, false, false])
            let flow = three.flow(from: false, to: true).maximum(capacity: .uniform(1))
            let two = ParallelRoads(listed: [false, true])
            #expect(throws: VerificationError.invalidCapacity) {
                try flow.verify(in: two, from: false, to: true, capacity: .uniform(1))
            }
        }

        @Test func repeatedRoadsAddTheirCapacities() throws {
            let roads = InlineGraph(edges: [(1, 0), (1, 0), (1, 1), (1, 2)]).indexingIncomingEdges().undirected()
            let capacity = CostDefinition<UndirectedGraphView<IncomingEdgeIndex<InlineGraph<Int, SimpleEdge<Int>>>>, Int> { edge, _ in
                edge.base.destination == 0 ? 2 : 3
            }
            let flow = roads.flow(from: 0, to: 2).maximum(capacity: capacity)
            #expect(flow.flowValue == 3)
            try flow.verify(in: roads, from: 0, to: 2, capacity: capacity)
            let pair = try edge(from: 0, to: 1, in: roads)
            #expect(flow.flow(through: pair) == 3 && flow.residualCapacity(of: pair) == 1)
        }

        /// A client graph whose edges have no shortcut to their opposite direction.
        private struct Tunnels: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
            struct Tunnel: Hashable {
                let id: Int
                let source: Int
                let destination: Int
            }

            let ends: [(Int, Int)]
            func vertices() -> Range<Int> { 0 ..< 4 }
            func edges() -> [Tunnel] { ends.enumerated().map { Tunnel(id: $0, source: $1.0, destination: $1.1) } }
            func edgeIdentity(of edge: Tunnel) -> Int { edge.id }
            func source(of edge: Tunnel) -> Int? { edge.source }
            func destination(of edge: Tunnel) -> Int? { edge.destination }
            func outgoingEdges(of vertex: Int) -> [Tunnel] {
                edges().flatMap { edge in
                    let back = Tunnel(id: edge.id, source: edge.destination, destination: edge.source)
                    return [edge, back].filter { $0.source == vertex }
                }
            }
        }

        @Test func clientGraphsNeedNoOppositeLookup() throws {
            let tunnels = Tunnels(ends: [(1, 0), (2, 1), (2, 2), (0, 2), (3, 2), (3, 2)])
            let capacity = CostDefinition<Tunnels, Int> { edge, _ in edge.id + 1 }
            for (start, end) in [(0, 3), (3, 0)] {
                let flow = tunnels.flow(from: start, to: end).maximum(using: .dinic(capacity: capacity))
                #expect(flow.flowValue == 5)
                try flow.verify(in: tunnels, from: start, to: end, capacity: capacity)
                #expect(Set(flow.cutEdges.map(\.id)) == [0, 3])
                for tunnel in tunnels.edges() {
                    #expect(flow.isCutEdge(tunnel) == [0, 3].contains(tunnel.id))
                }
            }
        }

        @Test func cheapestFlowUsesRoadsEitherWay() throws {
            typealias Tolls = KeyedGraph<String, NoValue, (capacity: Int, price: Int)>
            var graph = Tolls()
            for stop in ["A", "B", "C"] { graph.addVertex(stop) }
            graph.addEdge(from: "B", to: "A", value: (capacity: 2, price: 1))
            graph.addEdge(from: "C", to: "B", value: (capacity: 3, price: 1))
            graph.addEdge(from: "A", to: "C", value: (capacity: 4, price: 5))
            let roads = graph.undirected()
            let capacity = CostDefinition<UndirectedGraphView<Tolls>, Int> { edge, roads in roads.base[edge.base].capacity }
            let price = CostDefinition<UndirectedGraphView<Tolls>, Int> { edge, roads in roads.base[edge.base].price }
            for (start, end) in [("A", "C"), ("C", "A")] {
                let all = roads.flow(from: start, to: end).minimumCost(capacity: capacity, unitCost: price)
                #expect(all.flowValue == 6 && all.totalCost == 24 && all.isFeasible)
                let some = roads.flow(from: start, to: end).minimumCost(capacity: capacity, unitCost: price, demand: 3)
                #expect(some.flowValue == 3 && some.totalCost == 9 && some.isFeasible)
                let detour = try edge(from: start, to: "B", in: roads)
                let back = try edge(from: "B", to: start, in: roads)
                #expect(some.flow(through: detour) == 2 && some.flow(through: back) == 0)
            }
        }
    }
#endif
