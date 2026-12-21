// Each algorithm had a second public type for its events and its run. The strategy now has both roles.
// These names keep event types such as `Kosaraju<Network>.Event` compiling.

/// The former name for the events of ``StandardDiracPropertyAlgorithm``.
@available(*, deprecated, renamed: "StandardDiracPropertyAlgorithm")
public typealias DiracProperty = StandardDiracPropertyAlgorithm

/// The former name for the events of ``StandardOrePropertyAlgorithm``.
@available(*, deprecated, renamed: "StandardOrePropertyAlgorithm")
public typealias OreProperty = StandardOrePropertyAlgorithm

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    /// The former name for the events of ``BronKerboschCliqueDetectionAlgorithm``.
    @available(*, deprecated, renamed: "BronKerboschCliqueDetectionAlgorithm")
    public typealias BronKerboschCliqueDetection = BronKerboschCliqueDetectionAlgorithm
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// The former name for the events of ``DegreeCentralityAlgorithm``.
    @available(*, deprecated, renamed: "DegreeCentralityAlgorithm")
    public typealias DegreeCentrality = DegreeCentralityAlgorithm

    /// The former name for the events of ``ClosenessCentralityAlgorithm``.
    @available(*, deprecated, renamed: "ClosenessCentralityAlgorithm")
    public typealias ClosenessCentrality = ClosenessCentralityAlgorithm

    /// The former name for the events of ``BetweennessCentralityAlgorithm``.
    @available(*, deprecated, renamed: "BetweennessCentralityAlgorithm")
    public typealias BetweennessCentrality = BetweennessCentralityAlgorithm

    /// The former name for the events of ``EigenvectorCentralityAlgorithm``.
    @available(*, deprecated, renamed: "EigenvectorCentralityAlgorithm")
    public typealias EigenvectorCentrality = EigenvectorCentralityAlgorithm

    /// The former name for the events of ``PageRankCentralityAlgorithm``.
    @available(*, deprecated, renamed: "PageRankCentralityAlgorithm")
    public typealias PageRankCentrality = PageRankCentralityAlgorithm

    /// The former name for the events of ``LouvainCommunityDetectionAlgorithm``.
    @available(*, deprecated, renamed: "LouvainCommunityDetectionAlgorithm")
    public typealias LouvainCommunityDetection = LouvainCommunityDetectionAlgorithm
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// The former name for the events of ``DFSConnectedComponentsAlgorithm``.
    @available(*, deprecated, renamed: "DFSConnectedComponentsAlgorithm")
    public typealias DFSConnectedComponents = DFSConnectedComponentsAlgorithm

    /// The former name for the events of ``UnionFindConnectedComponentsAlgorithm``.
    @available(*, deprecated, renamed: "UnionFindConnectedComponentsAlgorithm")
    public typealias UnionFindConnectedComponents = UnionFindConnectedComponentsAlgorithm

    /// The former name for the events of ``TarjanStronglyConnectedComponentsAlgorithm``.
    @available(*, deprecated, renamed: "TarjanStronglyConnectedComponentsAlgorithm")
    public typealias Tarjan = TarjanStronglyConnectedComponentsAlgorithm

    /// The former name for the events of ``KosarajuStronglyConnectedComponentsAlgorithm``.
    @available(*, deprecated, renamed: "KosarajuStronglyConnectedComponentsAlgorithm")
    public typealias Kosaraju = KosarajuStronglyConnectedComponentsAlgorithm

    /// The former name for the events of ``TarjanArticulationPointsAlgorithm``.
    @available(*, deprecated, renamed: "TarjanArticulationPointsAlgorithm")
    public typealias TarjanArticulationPoints = TarjanArticulationPointsAlgorithm
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// The former name for the events of ``BellmanFordShortestPath``.
    @available(*, deprecated, renamed: "BellmanFordShortestPath")
    public typealias BellmanFord = BellmanFordShortestPath

    /// The former name for the events of ``SPFAShortestPath``.
    @available(*, deprecated, renamed: "SPFAShortestPath")
    public typealias SPFA = SPFAShortestPath

    /// The former name for the events of ``BidirectionalDijkstraShortestPath``.
    @available(*, deprecated, renamed: "BidirectionalDijkstraShortestPath")
    public typealias BidirectionalDijkstra = BidirectionalDijkstraShortestPath

    /// The former name for the events of ``BacktrackingDijkstraAllShortestPathsAlgorithm``.
    @available(*, deprecated, renamed: "BacktrackingDijkstraAllShortestPathsAlgorithm")
    public typealias BacktrackingDijkstra = BacktrackingDijkstraAllShortestPathsAlgorithm

    /// The former name for the events of ``FloydWarshallAllPairs``.
    @available(*, deprecated, renamed: "FloydWarshallAllPairs")
    public typealias FloydWarshall = FloydWarshallAllPairs
#endif
