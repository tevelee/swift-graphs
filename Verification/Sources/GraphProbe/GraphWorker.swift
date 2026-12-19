import VerificationEngine
import VerificationModel

extension GraphOperation {
    var worker: WorkerOperation {
        WorkerOperation(id, setup: Fixture.init) { fixture in
            switch lane {
                case .analysis where family == "orderedColoring": try fixture.orderedColoring(strategy)
                case .relations: try fixture.relationResult(strategy)
                case .paths: try fixture.pathResult(family, strategy)
                case .search: try fixture.searchResult(family, strategy)
                case .analysis where family == "weightedCommunities": try fixture.weightedCommunities(strategy)
                case .networks: try fixture.networkResult(family, strategy)
                case .quotients: try fixture.quotientResult(strategy)
                case .analysis: try fixture.analysisResult(family, strategy)
            }
        }
    }
}

/// Explicit handlers can supply a scenario-specific fixture or register an independent algorithm.
/// The rest of the graph catalog uses the shared adjacency-list fixture.
func graphWorkers(custom: [WorkerOperation] = []) throws -> WorkerRegistry {
    let customIDs = Set(custom.map(\.id))
    let standard =
        GraphOperation.all.map(\.worker) + NeighborhoodQuery.allCases.map(\.worker) + EditBackend.allCases.map(\.worker) + GraphProduct.allCases.map(\.worker)
        + [FamilyQuery.worker, ListedRows.worker] + SinglePassRows.workers
    return try WorkerRegistry(standard.filter { !customIDs.contains($0.id) } + custom)
}
