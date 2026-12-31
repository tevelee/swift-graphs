import Graphs
import VerificationModel

// Every listing and row can be opened only once, including across calls.
// A fresh iterator over the same backing array would mask a second pass.
private final class SingleReadGraph: BidirectionalGraph, VertexListGraph {
    let input: Input
    var listings = 0
    var forward: [Int] = []
    var reverse: [Int] = []

    init(_ input: Input) { self.input = input }

    var vertexCount: Int { input.count }
    func vertices() -> AnyIterator<Int> {
        listings += 1
        let vertices = input.order.indices.sorted { input.order[$0] < input.order[$1] }
        return AnyIterator((listings == 1 ? vertices : []).makeIterator())
    }

    func outgoingEdges(of v: Int) -> AnyIterator<Int> {
        let repeated = forward.contains(v)
        forward.append(v)
        return AnyIterator(input.edges.indices.filter { !repeated && input.edges[$0].source == v }.makeIterator())
    }

    func incomingEdges(of v: Int) -> AnyIterator<Int> {
        let repeated = reverse.contains(v)
        reverse.append(v)
        return AnyIterator(input.edges.indices.filter { !repeated && input.edges[$0].target == v }.makeIterator())
    }

    func source(of edge: Int) -> Int? { input.edges[edge].source }
    func destination(of edge: Int) -> Int? { input.edges[edge].target }
    func outDegree(of v: Int) -> Int { input.edges.filter { $0.source == v }.count }
    func inDegree(of v: Int) -> Int { input.edges.filter { $0.target == v }.count }

    func snapshot(_ graph: KeyedGraph<Int, [Int], [Int]>) -> QuotientObservation.Snapshot {
        var result = QuotientObservation.Snapshot()
        result.keys = Array(graph.vertices())
        result.members = result.keys.map { graph[$0] ?? [-1] }
        result.links = graph.edges().map { .init(source: $0.source, target: $0.destination, edges: graph[$0]) }
        result.outgoing = result.keys.map { graph.outgoingEdges(of: $0).map(\.destination) }
        result.incoming = result.keys.map { graph.incomingEdges(of: $0).map(\.source) }
        result.listings = listings
        result.forward = forward
        result.reverse = reverse
        return result
    }
}

extension Fixture {
    func quotientResult(_ strategy: String) throws -> QuotientObservation {
        let direct = SingleReadGraph(input)
        let reduced = SingleReadGraph(input)
        var initializations = 0
        var visits: [Int] = []
        func start() -> [Int] {
            initializations += 1
            return []
        }
        func collect(_ edges: inout [Int], _ edge: Int) {
            visits.append(edge)
            edges.append(edge)
        }

        let groups: [[Int]]
        let first: KeyedGraph<Int, [Int], [Int]>
        let second: KeyedGraph<Int, [Int], [Int]>
        switch strategy {
            case "partition":
                // Leave the last group empty and vertices with its residue unassigned.
                let width = 2 + input.parameter % 3
                groups = (0 ..< width).map { group in
                    input.order.indices.filter { group < width - 1 && input.order[$0] % width == group }
                }
                let partition = VertexPartition(groups: groups)
                first = direct.quotient(by: partition)
                second = reduced.quotient(by: partition, initialEdgeValue: start(), accumulate: collect)
            case "tarjan", "kosaraju", "default":
                let original = SingleReadGraph(input)
                let components: StronglyConnectedComponentsResult<Int>
                if strategy == "kosaraju" {
                    components = original.components.strong(using: .kosaraju())
                    first = direct.components.condensation(using: .kosaraju())
                } else {
                    components = original.components.strong(using: .tarjan())
                    first = strategy == "default" ? direct.components.condensation() : direct.components.condensation(using: .tarjan())
                }
                groups = components.components
                second = components.condensation(in: reduced, initialEdgeValue: start(), accumulate: collect)
            default: throw ProbeError.unknownOperation(strategy)
        }
        return QuotientObservation(
            groups: groups,
            direct: direct.snapshot(first),
            reduced: reduced.snapshot(second),
            initializations: initializations,
            visits: visits
        )
    }
}
