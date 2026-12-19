import Graphs

/// Every listing and every incidence row can be opened once per query.
final class SinglePassGraph: BidirectionalGraph, VertexListGraph, EdgeListGraph {
    let spec: GraphSpec
    private var listed = false
    private var scanned = false
    private var outgoing: Set<Int> = []
    private var incoming: Set<Int> = []
    private(set) var reopened = false

    init(_ spec: GraphSpec) { self.spec = spec }

    var vertexCount: Int { Array(vertices()).count }
    func vertices() -> AnyIterator<Int> {
        if listed { reopened = true }
        defer { listed = true }
        return AnyIterator((listed ? [] : Array(spec.vertices.reversed())).makeIterator())
    }

    func edges() -> [Int] {
        if scanned { reopened = true }
        defer { scanned = true }
        return scanned ? [] : Array(spec.arcs.indices)
    }

    func outgoingEdges(of v: Int) -> [Int] {
        guard outgoing.insert(v).inserted else {
            reopened = true
            return []
        }
        return spec.arcs.indices.filter { spec.arcs[$0].source == v }
    }

    func incomingEdges(of v: Int) -> [Int] {
        guard incoming.insert(v).inserted else {
            reopened = true
            return []
        }
        return spec.arcs.indices.filter { spec.arcs[$0].target == v }
    }

    func source(of edge: Int) -> Int? { spec.arcs[edge].source }
    func destination(of edge: Int) -> Int? { spec.arcs[edge].target }
}
