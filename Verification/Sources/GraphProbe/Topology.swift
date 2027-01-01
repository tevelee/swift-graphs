import Graphs
import VerificationModel

// A listing and its rows are one-shot, including across saved result queries.
// Record the original IDs even for parallel edges with identical endpoints.
private final class ScheduleInput: IncidenceGraph, VertexListGraph {
    let input: Input
    var reads = Topology.Reads()

    init(_ input: Input) { self.input = input }

    var vertexCount: Int { input.count }
    func vertices() -> AnyIterator<Int> {
        reads.listings += 1
        let listing = input.order.indices.sorted { input.order[$0] < input.order[$1] }
        return AnyIterator((reads.listings == 1 ? listing : []).makeIterator())
    }

    func outgoingEdges(of v: Int) -> AnyIterator<Int> {
        let repeated = reads.rows.contains(v)
        reads.rows.append(v)
        return AnyIterator(input.edges.indices.filter { !repeated && input.edges[$0].source == v }.makeIterator())
    }

    func source(of edge: Int) -> Int? { input.edges[edge].source }
    func destination(of edge: Int) -> Int? {
        reads.edges.append(edge)
        return input.edges[edge].target
    }
    func outDegree(of v: Int) -> Int { input.edges.filter { $0.source == v }.count }
}

extension Fixture {
    func topology(_ strategy: String) throws -> Topology {
        let stored: TopologicalSortResult<Vertex>
        let single = ScheduleInput(input)
        let result: TopologicalSortResult<Int>
        switch strategy {
            case "dfs":
                stored = graph.topologicalSort(using: .dfs())
                result = single.topologicalSort()
            case "kahn":
                stored = graph.topologicalSort(using: .kahn())
                result = single.topologicalSort(using: .kahn())
            case "priority":
                // Equal priorities must retain readiness order.
                stored = graph.topologicalSort(using: .kahn().prioritizing { vertex($0) % 2 < vertex($1) % 2 })
                result = single.topologicalSort(using: .kahn().prioritizing { $0 % 2 < $1 % 2 })
            default: throw ProbeError.unknownOperation(strategy)
        }
        var output = Topology(cyclic: stored.hasCycle, order: stored.sortedVertices.map(vertex), witness: stored.cycleVertices.map(vertex))
        // Recreate a caller-supplied result without the built-in sort's generation plan.
        let rebuilt = TopologicalSortResult(sortedVertices: stored.sortedVertices, hasCycle: stored.hasCycle, cycleVertices: stored.cycleVertices)
        output.storedBatches = stored.generations(in: graph)?.map { $0.map(vertex) }
        output.rebuiltBatches = rebuilt.generations(in: graph)?.map { $0.map(vertex) }
        output.schedule.cyclic = result.hasCycle
        output.schedule.order = result.sortedVertices
        output.schedule.witness = result.cycleVertices
        output.schedule.batches = result.generations(in: single)
        switch result.generationsResult(in: single) {
            case .generations(let batches): output.schedule.saved = batches
            case .cycle(let cycle): output.schedule.blocking = cycle
            case .invalidOrder: throw ProbeError.invalidInput
        }
        output.reads = single.reads

        if strategy == "kahn" {
            output.storedReady = graph.readyGenerations().map { $0.map(vertex) }
            let lazy = ScheduleInput(input)
            var stream = Topology.Stream()
            let batches = lazy.readyGenerations().observing { event in
                if case .cycleDetected(let cycle) = event { stream.cycles.append(cycle) }
            }
            stream.batches = Array(batches)
            stream.reads = lazy.reads
            output.stream = stream
        }
        return output
    }
}
