import Graphs
import VerificationModel

/// The listing and each incidence row can be opened once per operation.
/// Leave the default counts in place so counting consumes the corresponding sequence.
final class SinglePassInput: BidirectionalGraph, VertexListGraph {
    private let input: Input
    private var listed = false
    private var incoming: Set<Int> = []
    private var outgoing: Set<Int> = []
    private(set) var rereads: [String] = []

    init(_ input: Input) { self.input = input }

    func vertices() -> [Int] {
        if listed { rereads.append("vertices") }
        defer { listed = true }
        return listed ? [] : input.order
    }

    func outgoingEdges(of vertex: Int) -> [Int] {
        guard outgoing.insert(vertex).inserted else {
            rereads.append("outgoing \(vertex)")
            return []
        }
        return input.edges.indices.filter { input.edges[$0].source == vertex }
    }

    func incomingEdges(of vertex: Int) -> [Int] {
        guard incoming.insert(vertex).inserted else {
            rereads.append("incoming \(vertex)")
            return []
        }
        return input.edges.indices.filter { input.edges[$0].target == vertex }
    }

    func source(of edge: Int) -> Int? { input.edges[edge].source }
    func destination(of edge: Int) -> Int? { input.edges[edge].target }
}

/// Each query sees a fresh single-pass graph. Rereading a row is a failure even
/// when the missing edges do not change the answer.
final class WalkQueries<G: BidirectionalGraph & VertexListGraph> where G.VertexDescriptor == Int {
    let input: Input
    private let view: (SinglePassInput) -> G
    private let id: (G.EdgeDescriptor) -> Int
    private(set) var rereads: [String] = []

    init(_ input: Input, view: @escaping (SinglePassInput) -> G, id: @escaping (G.EdgeDescriptor) -> Int) {
        self.input = input
        self.view = view
        self.id = id
    }

    func query<T>(_ name: String, _ operation: (G) -> T) -> T {
        let client = SinglePassInput(input)
        let result = operation(view(client))
        rereads += client.rereads.map { "\(name) \($0)" }
        return result
    }

    func route(_ path: GraphPath<Int, G.EdgeDescriptor>) -> Route {
        Route(source: path.source, destination: path.destination, vertices: path.vertices, edges: path.edges.map(id))
    }
}

extension Fixture {
    var directedWalks: WalkQueries<SinglePassInput> {
        WalkQueries(input, view: { $0 }, id: { $0 })
    }

    var undirectedWalks: WalkQueries<UndirectedGraphView<SinglePassInput>> {
        // IDs after the original arcs denote the corresponding flipped incidences.
        WalkQueries(input, view: { $0.undirected() }, id: { $0.base + ($0.flipped ? input.edges.count : 0) })
    }
}
