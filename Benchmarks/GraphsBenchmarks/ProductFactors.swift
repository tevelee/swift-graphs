import Graphs

// The descriptors in a saved row can outlive their destinations.
struct ProductStar: IncidenceGraph, Sendable {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int

    let edges: [Int]
    let removed: Bool

    @inline(never) func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? edges : [] }
    func source(of edge: Int) -> Int? { 0 }
    @inline(never) func destination(of edge: Int) -> Int? { removed ? nil : edge }
}

struct StreamedProductStar: IncidenceGraph, Sendable {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int

    let edges: [Int]
    func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
        AnyIterator((vertex == 0 ? edges : []).makeIterator())
    }
    func outDegree(of vertex: Int) -> Int { vertex == 0 ? edges.count : 0 }
    func source(of edge: Int) -> Int? { 0 }
    func destination(of edge: Int) -> Int? { edge }
}
