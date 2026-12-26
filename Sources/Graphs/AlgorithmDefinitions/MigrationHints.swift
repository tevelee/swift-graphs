// These 0.12 spellings are unavailable. Keep their argument types so Swift can
// resolve contextual strategies and offer a rename without changing the arguments.
#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @available(*, unavailable, renamed: "coloring()")
        public func colorGraph() -> GraphColoring<VertexDescriptor, Int> { fatalError("unavailable") }

        @available(*, unavailable, renamed: "coloring(using:)")
        public func colorGraph<Color>(using algorithm: some ColoringAlgorithm<Self, Color>) -> GraphColoring<VertexDescriptor, Color> {
            fatalError("unavailable")
        }

        @available(*, unavailable, renamed: "coloring(storingIn:using:)")
        public func colorGraph<Color>(
            storingIn colors: inout some MutablePropertyMap<VertexDescriptor, Color?>,
            using algorithm: some ColoringAlgorithm<Self, Color>
        ) -> ColoringSummary {
            fatalError("unavailable")
        }

        @available(*, unavailable, renamed: "communities()")
        public func detectCommunities() -> CommunityDetectionResult<VertexDescriptor> where Self: EdgeListGraph {
            fatalError("unavailable")
        }

        @available(*, unavailable, renamed: "communities(using:)")
        public func detectCommunities(using algorithm: some CommunityDetectionAlgorithm<Self>) -> CommunityDetectionResult<VertexDescriptor> {
            fatalError("unavailable")
        }

        @available(*, unavailable, renamed: "vertexOrder()")
        public func orderVertices() -> VertexOrdering<VertexDescriptor> where Self: BidirectionalGraph {
            fatalError("unavailable")
        }

        @available(*, unavailable, renamed: "vertexOrder(using:)")
        public func orderVertices(using algorithm: some VertexOrderingAlgorithm<Self>) -> VertexOrdering<VertexDescriptor> where Self: BidirectionalGraph {
            fatalError("unavailable")
        }
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @available(*, unavailable, renamed: "cliques()")
        public func findCliques() -> CliqueDetectionResult<VertexDescriptor> { fatalError("unavailable") }

        @available(*, unavailable, renamed: "cliques(using:)")
        public func findCliques(using algorithm: some CliqueDetectionAlgorithm<Self>) -> CliqueDetectionResult<VertexDescriptor> {
            fatalError("unavailable")
        }
    }
#endif

extension GraphColoring {
    @available(*, unavailable, renamed: "colorCount", message: "This counts the colors used by this coloring.")
    public var chromaticNumber: Int { fatalError("unavailable") }
}

extension CliqueDetectionResult {
    @available(*, unavailable, renamed: "maximumCliqueSize")
    public var maximalCliqueSize: Int { fatalError("unavailable") }
}

extension MaximumFlowResult {
    @available(*, unavailable, renamed: "cutEdges")
    public var minCutEdges: [Edge] { fatalError("unavailable") }

    @available(*, unavailable, renamed: "isCutEdge(_:)")
    public func isMinCutEdge(_ edge: Edge) -> Bool { fatalError("unavailable") }
}

extension EdgeStorage {
    @available(*, unavailable, renamed: "indexed()")
    public func cacheInOutEdges() -> IndexedEdgeStorage<Self> { fatalError("unavailable") }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
    extension StarGraph {
        @available(*, unavailable, renamed: "hub")
        public var center: Int { fatalError("unavailable") }
    }
#endif
