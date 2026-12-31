import Benchmark

/// Entry point discovered by the package-benchmark plugin.
///
/// Each `register…()` function below registers a group of related benchmarks
/// via the `Benchmark(…)` API. Splitting registrations across files keeps each
/// algorithm family in its own source file.
let benchmarks: @Sendable () -> Void = {
    // Default configuration applied to every benchmark unless overridden.
    Benchmark.defaultConfiguration = .init(
        metrics: [
            .wallClock,
            .cpuTotal,
            .mallocCountTotal,
            .peakMemoryResident,
            .throughput,
        ],
        warmupIterations: 2,
        scalingFactor: .one,
        maxDuration: .seconds(3),
        maxIterations: 100,
        thresholds: [.wallClock: .init(relative: [.p50: 10])]
    )

    registerDOTBenchmarks()
    registerShortestPathBenchmarks()
    registerPathVerificationBenchmarks()
    registerBidirectionalPrecisionBenchmarks()
    registerRoutingBenchmarks()
    registerAStarRowBenchmarks()
    registerDijkstraMemoizationBenchmarks()
    registerBoundedMemoizationBenchmarks()
    registerMemoizedRowBenchmarks()
    registerSelectedListingBenchmarks()
    registerAllPairsBenchmarks()
    registerResidualFlowBenchmarks()
    registerMinimumCostFlowBenchmarks()
    registerGraphMLBenchmarks()
    registerMatchingBenchmarks()
    registerIsomorphismBenchmarks()
    registerTraversalBenchmarks()
    registerIterativeDeepeningBenchmarks()
    registerBreadthFirstGoalBenchmarks()
    registerDepthFirstRowBenchmarks()
    registerBoundedDFSBenchmarks()
    registerStateExpansionBenchmarks()
    registerJSONBenchmarks()
    registerSearchSnapshotBenchmarks()
    registerMultiSourceBenchmarks()
    registerVertexPartitionBenchmarks()
    registerLazyResultsBenchmarks()
    registerDOTReaderBenchmarks()
    registerConnectivityBenchmarks()
    registerCommunityBenchmarks()
    registerMSTBenchmarks()
    registerMinimumCutBenchmarks()
    registerTopologicalSortBenchmarks()
    registerColoringBenchmarks()
    registerGenerationBenchmarks()
    registerCentralityBenchmarks()
    registerHubRemovalBenchmarks()
    registerStorageBenchmarks()
    registerStorageDegreeBenchmarks()
    registerFilteredRowBenchmarks()
    registerFilteredLookupBenchmarks()
    registerKeyedLookupBenchmarks()
    registerStringKeyLookupBenchmarks()
    registerComplementBenchmarks()
    registerProductRowBenchmarks()
}
