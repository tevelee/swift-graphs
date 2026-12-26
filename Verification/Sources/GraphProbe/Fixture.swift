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
        guard input.isWellFormed else { throw ProbeError.invalidInput }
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
    func route(_ path: GraphPath<Vertex, Edge>) -> Route {
        Route(source: vertex(path.source), destination: vertex(path.destination), vertices: path.vertices.map(vertex), edges: path.edges.map(edge))
    }
}

func weightedStorage<G: IncidenceGraph & MutableGraph>(_ empty: G, count: Int, arcs: [Arc]) throws -> (G, [G.VertexDescriptor], CostDefinition<G, Double>)
where G.EdgeDescriptor: Hashable {
    var backend = empty
    let labels = (0 ..< count).map { _ in backend.addVertex() }
    var weights: [G.EdgeDescriptor: Double] = [:]
    for arc in arcs {
        guard let edge = backend.addEdge(from: labels[arc.source], to: labels[arc.target]) else { throw ProbeError.invalidInput }
        weights[edge] = Double(arc.weight)
    }
    return (backend, labels, .map(weights, default: .infinity))
}
