import Graphs
import VerificationModel

enum ProbeError: Error {
    case invalidInput
    case unknownOperation(String)
}

typealias Vertex = AdjacencyList.VertexDescriptor
typealias Edge = AdjacencyList.EdgeDescriptor

struct Fixture {
    let input: Input
    let graph: AdjacencyList
    let vertices: [Vertex]
    let edges: [Edge]
    let vertexIDs: [Vertex: Int]
    let edgeIDs: [Edge: Int]

    init(_ input: Input) throws {
        guard (0 ... 8).contains(input.count), input.edges.count <= 64, (0 ... 32).contains(input.parameter),
            Set(input.order) == Set(0 ..< input.count), input.order.count == input.count,
            [input.source, input.target].compactMap({ $0 }).allSatisfy((0 ..< input.count).contains),
            input.edges.allSatisfy({ (0 ..< input.count).contains($0.source) && (0 ..< input.count).contains($0.target) })
        else { throw ProbeError.invalidInput }
        self.input = input
        var graph = AdjacencyList()
        let vertices = (0 ..< input.count).map { _ in graph.addVertex() }
        var edges = [Edge]()
        for arc in input.edges {
            guard let edge = graph.addEdge(from: vertices[arc.source], to: vertices[arc.target]) else { throw ProbeError.invalidInput }
            edges.append(edge)
        }
        self.graph = graph
        self.vertices = vertices
        self.edges = edges
        vertexIDs = Dictionary(uniqueKeysWithValues: vertices.enumerated().map { ($1, $0) })
        edgeIDs = Dictionary(uniqueKeysWithValues: edges.enumerated().map { ($1, $0) })
    }

    var weight: CostDefinition<AdjacencyList, Double> { .init { edge, _ in Double(input.edges[edgeIDs[edge]!].weight) } }
    var capacity: CostDefinition<AdjacencyList, Int> { .init { edge, _ in input.edges[edgeIDs[edge]!].capacity } }
    func vertex(_ descriptor: Vertex) -> Int { vertexIDs[descriptor] ?? -1 }
    func edge(_ descriptor: Edge) -> Int { edgeIDs[descriptor] ?? -1 }
    func route(_ path: Path<Vertex, Edge>) -> Route {
        Route(source: vertex(path.source), destination: vertex(path.destination), vertices: path.vertices.map(vertex), edges: path.edges.map(edge))
    }
}
