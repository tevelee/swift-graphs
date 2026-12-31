import Graphs

/// A client's own maximum flow strategy needs no package trait. This one fills the road between the two vertices.
private struct DirectRoadFlow: MaximumFlowAlgorithm {
    typealias Graph = WeightedGraph<Int, UInt>
    typealias Event = Never

    func maximumFlow(
        from source: Int,
        to sink: Int,
        in graph: Graph,
        observation: AlgorithmObservation<Never>?
    ) -> MaximumFlowResult<Int, Graph.EdgeDescriptor, UInt> {
        let road = graph.outgoingEdges(of: source).first { graph.destination(of: $0) == sink }!
        return MaximumFlowResult(
            flowValue: 9,
            edgeFlows: [road: 9],
            residualCapacities: [road: 0],
            cutEdges: [road],
            sourceSideVertices: [source],
            sinkSideVertices: [sink]
        )
    }
}

/// The only offer pairs the two vertices, even without the Optimization trait.
private struct SingleOffer: MatchingAlgorithm {
    typealias Graph = BipartiteGraphView<WeightedGraph<Int, UInt>>
    typealias Event = Never

    func maximumMatching(in graph: Graph, observation: AlgorithmObservation<Never>?) -> MatchingResult<Int, Graph.EdgeDescriptor> {
        let offer = graph.outgoingEdges(of: 0).first { _ in true }!
        return MatchingResult(matchingEdges: [offer], in: graph)!
    }
}

/// A strategy has the name of its factory, and the sequence that a search returns adds Visits to it.
func strategyNames() {
    typealias Roads = WeightedGraph<Int, UInt>
    let roads = Roads {
        (0, 1, 2)
        (1, 2, 2)
        (0, 2, 9)
    }

    func first<Visits: Sequence>(_ visits: Visits, as _: Visits.Type) -> Visits.Element? {
        visits.first { _ in true }
    }

    func unmatched<A: MatchingAlgorithm>(_ graph: A.Graph, using strategy: A) -> Int where A.Graph: VertexListGraph {
        graph.vertexCount - 2 * strategy.maximumMatching(in: graph).matchingSize
    }
    let shifts = Roads { (0, 1, 1) }.bipartiteView()!
    precondition(unmatched(shifts, using: SingleOffer()) == 0)

    let bfs: BreadthFirstSearch<Roads> = .bfs()
    precondition(first(bfs.search(from: 0, in: roads, observation: nil), as: BreadthFirstSearchVisits<Roads>.self)?.currentVertex == 0)
    let dfs: DepthFirstSearch<Roads> = .dfs()
    precondition(first(dfs.search(from: 0, in: roads, observation: nil), as: DepthFirstSearchVisits<Roads>.self)?.currentVertex == 2)
    let cycleCheck: UnionFindCyclicProperty<Roads> = .unionFind()
    var examined: [Roads.EdgeDescriptor] = []
    precondition(!roads.isCyclic(using: cycleCheck.observing(.edgeExamined) { examined.append($0) }))
    precondition(examined == Array(roads.edges()))
    let preorder: OrderedDepthFirstSearch<Roads> = .dfs(order: .preorder)
    precondition(roads.traverse(from: 0, using: preorder).vertices.first == 0)
    let deepening: IterativelyDeepeningDepthFirstSearch<Roads> = .iterativelyDeepeningDFS()
    precondition(first(deepening.search(from: 0, in: roads, observation: nil), as: IterativelyDeepeningDepthFirstSearchVisits<Roads>.self) != nil)

    let flow = DirectRoadFlow().maximumFlow(from: 0, to: 2, in: roads)
    let cut = flow.minimumCut
    precondition(cut.cutWeight == flow.flowValue && cut.cutEdges == flow.cutEdges)
    precondition(flow.flowValue == 9 && flow.cutEdges.count == 1 && flow.cutEdges.allSatisfy(flow.isCutEdge))

    #if !CORE
        // A run over a graph and the strategy that makes it agree on the distance.
        let dijkstra: Dijkstra<Roads, UInt> = .dijkstra(weight: .value)
        precondition(roads.shortestDistance(from: 0, to: 2, using: dijkstra) == 4)
        let settled = DijkstraVisits(on: roads, from: 0, weight: .value).first { $0.currentVertex == 2 }
        precondition(settled?.distance(to: 2) == 4)
        let uniform: UniformCostSearch<Roads, UInt> = .uniformCostSearch(weight: .value)
        precondition(roads.shortestDistance(from: 0, to: 2, using: uniform) == 4)
        let cheapest = UniformCostSearchVisits(on: roads, from: 0, weight: .value).first { $0.currentVertex == 2 }
        precondition(cheapest?.distance(to: 2) == 4)
        let aStar: AStar<Roads, UInt, UInt, UInt> = .aStar(weight: .value, heuristic: .uniform(0), calculateTotalCost: +)
        precondition(roads.shortestDistance(from: 0, to: 2, using: aStar) == 4)
        let informed = AStarVisits(on: roads, from: 0, weight: .value, heuristic: .uniform(UInt(0)), calculateTotalCost: +)
        precondition(informed.first { $0.currentVertex == 2 }?.distance(to: 2) == 4)

        typealias Steps = WeightedGraph<Int, Int>
        let steps = Steps { (0, 1, 1) }
        let dial: Dial<Steps> = .dial(maximumEdgeWeight: 1, weight: .value)
        let reached: MultiSourceVisits<ObservedAlgorithm<DialVisits<Steps>>, Int> = dial.search(fromAnyOf: [0], in: steps, observation: nil)
        precondition(Array(reached).count == 2)
        let paths: DepthFirstAllPaths<Roads> = .dfs(maxLength: 1)
        precondition(first(paths.allPaths(from: 0, to: 2, in: roads), as: SimplePaths<Roads>.self)?.vertices == [0, 2])
    #endif

    func edgeCount<A: IsomorphismAlgorithm>(for _: A.Type, in graph: A.Graph) -> Int where A.Graph: EdgeListGraph {
        graph.edgeCount
    }
    #if FULL
        let isomorphism: VF2<Roads> = .vf2()
        let refinement: WeisfeilerLehman<Roads> = .weisfeilerLehman()
        precondition(roads.isIsomorphic(to: roads, using: isomorphism) && roads.isIsomorphic(to: roads, using: refinement))
        let enhanced: EnhancedWeisfeilerLehman<Roads> = .enhancedWeisfeilerLehman()
        precondition(edgeCount(for: VF2<Roads>.self, in: roads) == 3)
        precondition(roads.findIsomorphism(to: roads, using: enhanced) == [0: 0, 1: 1, 2: 2])
        let tour: BacktrackingHamiltonianPath<Roads> = .backtracking()
        precondition(roads.hamiltonian.path(from: 0, using: tour)?.vertices == [0, 1, 2])

        // A strategy takes its weight under the same label as its factory.
        let kruskal = Kruskal<Roads, UInt>(weight: .value)
        let boruvka = Boruvka<Roads, UInt>(weight: .value)
        let prim = Prim<Roads, UInt>(weight: .value)
        precondition(roads.minimumSpanningForest(using: kruskal).totalWeight == 4)
        precondition(roads.minimumSpanningForest(using: boruvka).totalWeight == 4)
        precondition(roads.minimumSpanningForest(using: prim).totalWeight == 4)
        let stoerWagner = StoerWagner<Roads, UInt>(weight: .value)
        precondition(roads.minimumCut(using: stoerWagner)?.cutWeight == 4)

        var directions = AdjacencyList()
        let here = directions.addVertex()
        let there = directions.addVertex()
        directions.addEdge(from: here, to: there)
        let repeated: LPAStarPlanner<AdjacencyList, UInt> = LPAStar<AdjacencyList, UInt>.lpaStar(weight: .uniform(3)).planner(
            from: here,
            to: there,
            in: directions,
            observation: nil
        )
        precondition(repeated.distance() == 3)
    #else
        precondition(edgeCount(for: DisabledAlgorithm<Roads, Never>.self, in: roads) == 3)
    #endif
    print("Verified \(#function)")
}
