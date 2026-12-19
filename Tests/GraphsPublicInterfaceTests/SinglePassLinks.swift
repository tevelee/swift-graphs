import Graphs

final class SinglePassLinks: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = SimpleEdge<Int>
    var listings = 0
    var rows: [Int] = []

    var vertexCount: Int { 3 }
    func vertices() -> AnyIterator<Int> {
        listings += 1
        return AnyIterator((0 ..< (listings == 1 ? 3 : 0)).makeIterator())
    }

    func edges() -> [EdgeDescriptor] { [.init(source: 0, destination: 1), .init(source: 1, destination: 2)] }
    func edgeIdentity(of edge: EdgeDescriptor) -> Int { min(edge.source, edge.destination) }
    func source(of edge: EdgeDescriptor) -> Int? { edge.source }
    func destination(of edge: EdgeDescriptor) -> Int? { edge.destination }
    func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] {
        defer { rows.append(vertex) }
        guard !rows.contains(vertex) else { return [] }
        return (0 ..< 3).filter { abs($0 - vertex) == 1 }.map { .init(source: vertex, destination: $0) }
    }
}
