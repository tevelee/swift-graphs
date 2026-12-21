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

    registerShortestPathBenchmarks()
    registerRoutingBenchmarks()
    registerDijkstraMemoizationBenchmarks()
    registerBoundedMemoizationBenchmarks()
    registerMemoizedRowBenchmarks()
    registerSelectedListingBenchmarks()
    registerAllPairsBenchmarks()
    registerMinimumCostFlowBenchmarks()
    registerMatchingBenchmarks()
    registerTraversalBenchmarks()
    registerBreadthFirstGoalBenchmarks()
    registerStateExpansionBenchmarks()
    registerSearchSnapshotBenchmarks()
    registerVertexPartitionBenchmarks()
    registerLazyResultsBenchmarks()
    registerConnectivityBenchmarks()
    registerMSTBenchmarks()
    registerTopologicalSortBenchmarks()
    registerColoringBenchmarks()
    registerCentralityBenchmarks()
    registerStorageBenchmarks()
    registerFilteredRowBenchmarks()
    registerFilteredLookupBenchmarks()
    registerStringKeyLookupBenchmarks()
    registerComplementBenchmarks()
    registerProductRowBenchmarks()
}
