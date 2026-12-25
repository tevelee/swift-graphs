// 0.12.0 spells these types differently. The other files use the current names, so this list is the whole
// change that a client needs. Later releases have the current names. Give their old names a block of their own.
#if RELEASED_0_12_0
    import Graphs

    typealias BreadthFirstSearch<Graph: IncidenceGraph> = BFSSearch<Graph> where Graph.VertexDescriptor: Hashable
    typealias BreadthFirstSearchVisits<Graph: IncidenceGraph> = Graphs.BreadthFirstSearch<Graph> where Graph.VertexDescriptor: Hashable
    typealias DepthFirstSearch<Graph: IncidenceGraph> = DFSSearch<Graph> where Graph.VertexDescriptor: Hashable
    typealias DepthFirstSearchVisits<Graph: IncidenceGraph> = Graphs.DepthFirstSearch<Graph> where Graph.VertexDescriptor: Hashable
    typealias OrderedDepthFirstSearch<Graph: IncidenceGraph> = DFSOrderedSearch<Graph> where Graph.VertexDescriptor: Hashable
    typealias IterativelyDeepeningDepthFirstSearch<Graph: IncidenceGraph> = IterativelyDeepeningDFSSearch<Graph> where Graph.VertexDescriptor: Hashable
    typealias IterativelyDeepeningDepthFirstSearchVisits<Graph: IncidenceGraph> = IterativelyDeepeningDFSSearchIterator<Graph> where Graph.VertexDescriptor: Hashable

    #if !CORE
        typealias Dijkstra<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight> = DijkstraSearch<Graph, EdgeWeight>
        typealias DijkstraVisits<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight> = Graphs.Dijkstra<Graph, EdgeWeight>
        where Graph.VertexDescriptor: Hashable
        typealias UniformCostSearch<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight> = UniformCostSearchAlgorithm<Graph, EdgeWeight>
        where Graph.VertexDescriptor: Hashable
        typealias UniformCostSearchVisits<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight> = Graphs.UniformCostSearch<Graph, EdgeWeight>
        where Graph.VertexDescriptor: Hashable
        typealias AStar<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight, HScore: AdditiveArithmetic, FScore: Comparable> =
            AStarSearch<Graph, EdgeWeight, HScore, FScore> where Graph.VertexDescriptor: Hashable
        typealias AStarVisits<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight, HScore: AdditiveArithmetic, FScore: Comparable> =
            Graphs.AStar<Graph, EdgeWeight, HScore, FScore> where Graph.VertexDescriptor: Hashable
        typealias Dial<Graph: IncidenceGraph> = DialShortestDistances<Graph>
        typealias DialVisits<Graph: IncidenceGraph> = DialSearch<Graph> where Graph.VertexDescriptor: Hashable
        typealias DepthFirstAllPaths<Graph: IncidenceGraph> = DFSAllPathsAlgorithm<Graph> where Graph.VertexDescriptor: Hashable
        typealias DepthFirstConnectedComponents<Graph: IncidenceGraph & VertexListGraph> = DFSConnectedComponents<Graph>
        where Graph.VertexDescriptor: Hashable
        typealias SimplePaths<Graph: IncidenceGraph> = Graphs.DFSAllPaths<Graph> where Graph.VertexDescriptor: Hashable
        typealias TarjanStronglyConnectedComponents<Graph: IncidenceGraph & VertexListGraph> = Tarjan<Graph> where Graph.VertexDescriptor: Hashable
    #endif

    #if FULL
        typealias LPAStar<Graph: BidirectionalGraph, EdgeWeight: NonnegativeWeight> = LifelongPlanningAStar<Graph, EdgeWeight>
        where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable
        typealias ARAStar<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight> = AnytimeRepairingAStar<Graph, EdgeWeight>
        where Graph.VertexDescriptor: Hashable, EdgeWeight.Distance: FixedWidthInteger
        typealias PageRank<Graph: IncidenceGraph & VertexListGraph> = PageRankCentrality<Graph> where Graph.VertexDescriptor: Hashable
        typealias Louvain<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> = LouvainCommunityDetection<Graph>
        where Graph.VertexDescriptor: Hashable
        typealias BronKerbosch<Graph: IncidenceGraph & VertexListGraph> = BronKerboschCliqueDetection<Graph> where Graph.VertexDescriptor: Hashable
        typealias VF2<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> = VF2Isomorphism<Graph> where Graph.VertexDescriptor: Hashable
        typealias WeisfeilerLehman<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> = WeisfeilerLehmanIsomorphism<Graph>
        where Graph.VertexDescriptor: Hashable
        typealias BacktrackingHamiltonianPath<Graph: IncidenceGraph & VertexListGraph> = BacktrackingHamiltonian<Graph>
        where Graph.VertexDescriptor: Hashable
    #endif
#endif
