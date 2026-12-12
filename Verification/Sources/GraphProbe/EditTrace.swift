import Graphs
import VerificationEngine
import VerificationModel

private final class Token: Sendable {}

private enum TrackedProperty: VertexProperty, EdgeProperty {
    static let defaultValue: Token? = nil
}

private struct TrackedToken {
    weak var value: Token?
}

private struct EditableGraph<G: MutablePropertyGraph & BidirectionalGraph & VertexListGraph & EdgeListGraph>
where G.VertexDescriptor: Hashable, G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues {
    var graph: G
    var vertices: [Int: G.VertexDescriptor] = [:]
    var edges: [Link: G.EdgeDescriptor] = [:]
    var vertexTokens: [Int: TrackedToken] = [:]
    var edgeTokens: [Int: TrackedToken] = [:]

    mutating func apply(_ edit: Edit, step: Int) throws {
        switch edit {
            case .insert(let label):
                let token = Token()
                vertices[label] = graph.addVertex { $0[TrackedProperty.self] = token }
                vertexTokens[step] = TrackedToken(value: token)
            case .remove(let label):
                guard let vertex = vertices.removeValue(forKey: label) else { throw ProbeError.invalidInput }
                graph.remove(vertex: vertex)
                edges = edges.filter { $0.key.from != label && $0.key.to != label }
            case .connect(let from, let to):
                guard let source = vertices[from], let target = vertices[to] else { throw ProbeError.invalidInput }
                let token = Token()
                edges[Link(from, to)] = graph.addEdge(from: source, to: target) { $0[TrackedProperty.self] = token }
                edgeTokens[step] = TrackedToken(value: token)
            case .disconnect(let from, let to):
                guard let edge = edges.removeValue(forKey: Link(from, to)) else { throw ProbeError.invalidInput }
                graph.remove(edge: edge)
        }
    }

    func snapshot() -> EditSnapshot {
        func label(_ vertex: G.VertexDescriptor?) -> Int { vertices.first { $0.value == vertex }?.key ?? -1 }
        let source = vertices.keys.min().flatMap { vertices[$0] }
        let hops = source.map { graph.unweightedDistances(from: $0) } ?? [:]
        let rows = graph.vertices().map { vertex in
            EditSnapshot.Vertex(label: label(vertex), incoming: graph.inDegree(of: vertex), outgoing: graph.outDegree(of: vertex), hops: hops[vertex])
        }
        let links = graph.edges().map { Link(label(graph.source(of: $0)), label(graph.destination(of: $0))) }
        return withExtendedLifetime(graph) {
            EditSnapshot(
                vertices: rows,
                links: links,
                vertexProperties: vertexTokens.compactMap { $0.value.value == nil ? nil : $0.key },
                edgeProperties: edgeTokens.compactMap { $0.value.value == nil ? nil : $0.key }
            )
        }
    }

    mutating func execute(_ edits: [Edit]) throws -> [EditSnapshot] {
        try edits.enumerated().map { index, edit in
            try apply(edit, step: index + 1)
            return snapshot()
        }
    }
}

extension EditBackend {
    var worker: WorkerOperation {
        WorkerOperation(id) { (edits: [Edit]) in
            switch self {
                case .list:
                    var fixture = EditableGraph(graph: AdjacencyList())
                    return try fixture.execute(edits)
                case .matrix:
                    var fixture = EditableGraph(graph: AdjacencyMatrix())
                    return try fixture.execute(edits)
                case .csr:
                    var fixture = EditableGraph(graph: StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges()))
                    return try fixture.execute(edits)
                case .coo:
                    var fixture = EditableGraph(graph: StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges()))
                    return try fixture.execute(edits)
            }
        }
    }
}
