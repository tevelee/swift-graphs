import Graphs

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

    let bfs: BreadthFirstSearch<Roads> = .bfs()
    precondition(first(bfs.search(from: 0, in: roads, observation: nil), as: BreadthFirstSearchVisits<Roads>.self)?.currentVertex == 0)
    let dfs: DepthFirstSearch<Roads> = .dfs()
    precondition(first(dfs.search(from: 0, in: roads, observation: nil), as: DepthFirstSearchVisits<Roads>.self)?.currentVertex == 2)
    let preorder: OrderedDepthFirstSearch<Roads> = .dfs(order: .preorder)
    precondition(roads.traverse(from: 0, using: preorder).vertices.first == 0)
    let deepening: IterativelyDeepeningDepthFirstSearch<Roads> = .iterativelyDeepeningDFS()
    precondition(first(deepening.search(from: 0, in: roads, observation: nil), as: IterativelyDeepeningDepthFirstSearchVisits<Roads>.self) != nil)

    #if !CORE
        // A run over a graph and the strategy that makes it agree on the distance.
        let dijkstra: Dijkstra<Roads, UInt> = .dijkstra(weight: .value)
        precondition(roads.shortestDistance(from: 0, to: 2, using: dijkstra) == 4)
        let settled = DijkstraVisits(on: roads, from: 0, edgeWeight: .value).first { $0.currentVertex == 2 }
        precondition(settled?.distance(to: 2) == 4)
        let uniform: UniformCostSearch<Roads, UInt> = .uniformCostSearch(weight: .value)
        precondition(roads.shortestDistance(from: 0, to: 2, using: uniform) == 4)
        let cheapest = UniformCostSearchVisits(on: roads, from: 0, edgeWeight: .value).first { $0.currentVertex == 2 }
        precondition(cheapest?.distance(to: 2) == 4)
        let aStar: AStar<Roads, UInt, UInt, UInt> = .aStar(weight: .value, heuristic: .uniform(0), calculateTotalCost: +)
        precondition(roads.shortestDistance(from: 0, to: 2, using: aStar) == 4)
        let informed = AStarVisits(on: roads, from: 0, edgeWeight: .value, heuristic: .uniform(UInt(0)), calculateTotalCost: +)
        precondition(informed.first { $0.currentVertex == 2 }?.distance(to: 2) == 4)

        typealias Steps = WeightedGraph<Int, Int>
        let steps = Steps { (0, 1, 1) }
        let dial: Dial<Steps> = .dial(maximumEdgeWeight: 1, weight: .value)
        let reached: MultiSourceVisits<ObservedAlgorithm<DialVisits<Steps>>, Int> = dial.search(fromAnyOf: [0], in: steps, observation: nil)
        precondition(Array(reached).count == 2)
        let paths: DepthFirstAllPaths<Roads> = .dfs(maxLength: 1)
        precondition(first(paths.allPaths(from: 0, to: 2, in: roads), as: SimplePaths<Roads>.self)?.vertices == [0, 2])
    #endif

    #if FULL
        let isomorphism: VF2<Roads> = .vf2()
        let refinement: WeisfeilerLehman<Roads> = .weisfeilerLehman()
        precondition(roads.isIsomorphic(to: roads, using: isomorphism) && roads.isIsomorphic(to: roads, using: refinement))
        let tour: BacktrackingHamiltonianPath<Roads> = .backtracking()
        precondition(roads.hamiltonianPath(from: 0, using: tour)?.vertices == [0, 1, 2])
    #endif
    print("Verified \(#function)")
}
