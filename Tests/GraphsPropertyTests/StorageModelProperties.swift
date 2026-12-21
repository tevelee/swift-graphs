import Graphs
import PropertyBased
import Testing

/// One mutation of a graph. Indices pick among the live vertices or edges, modulo their count.
enum Step: Hashable, Sendable, CustomTestStringConvertible {
    case addVertex
    case addEdge(Int, Int)
    case removeEdge(Int)
    case removeVertex(Int)

    var testDescription: String {
        switch self {
            case .addVertex: "+v"
            case .addEdge(let a, let b): "+e(\(a),\(b))"
            case .removeEdge(let a): "-e(\(a))"
            case .removeVertex(let a): "-v(\(a))"
        }
    }

    /// Up to 40 steps, mostly additions so graphs grow before they shrink.
    static var sequences: Generator<[Step], some SendableSequenceType> {
        zip(Replay.probe, zip(Gen.int(in: 0 ... 9), Gen.int(in: 0 ... 15), Gen.int(in: 0 ... 15)).array(of: 0 ... 40))
            .map { _, raw in
                raw.map { kind, a, b in
                    switch kind {
                        case 0 ... 2: .addVertex
                        case 3 ... 6: .addEdge(a, b)
                        case 7 ... 8: .removeEdge(a)
                        default: .removeVertex(a)
                    }
                }
            }
    }
}

/// The reference model: live vertex IDs and live edges in insertion order.
private struct Model {
    var vertices: [Int] = []
    var edges: [(id: Int, source: Int, target: Int)] = []
    var nextID = 0
}

/// Applies the same steps to a storage backend and to the model, and compares them after every step.
///
/// Check live descriptors, endpoints, incident edges and degrees against the model.
/// A simple backend keeps one edge per ordered pair, so adding an existing pair
/// must return the existing edge.
private func compare<G: MutableGraph & BidirectionalGraph & VertexListGraph & EdgeListGraph>(
    _ name: String,
    _ empty: G,
    simple: Bool,
    _ steps: [Step]
) where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
    var graph = empty
    var model = Model()
    var vertexOf: [Int: G.VertexDescriptor] = [:]
    var edgeOf: [Int: G.EdgeDescriptor] = [:]
    for (index, step) in steps.enumerated() {
        let at = "\(name) after step \(index + 1) \(step.testDescription)"
        switch step {
            case .addVertex:
                vertexOf[model.nextID] = graph.addVertex()
                model.vertices.append(model.nextID)
                model.nextID += 1
            case .addEdge(let a, let b):
                guard !model.vertices.isEmpty else { continue }
                let s = model.vertices[a % model.vertices.count]
                let t = model.vertices[b % model.vertices.count]
                let edge = graph.addEdge(from: vertexOf[s]!, to: vertexOf[t]!)
                if simple, let existing = model.edges.first(where: { $0.source == s && $0.target == t }) {
                    #expect(edge == edgeOf[existing.id], "\(at): adding an existing pair returns the existing edge")
                    continue
                }
                #expect(edge != nil, "\(at): addEdge")
                guard let edge else { return }
                edgeOf[model.nextID] = edge
                model.edges.append((model.nextID, s, t))
                model.nextID += 1
            case .removeEdge(let a):
                guard !model.edges.isEmpty else { continue }
                let removed = model.edges.remove(at: a % model.edges.count)
                graph.remove(edge: edgeOf.removeValue(forKey: removed.id)!)
            case .removeVertex(let a):
                guard !model.vertices.isEmpty else { continue }
                let v = model.vertices.remove(at: a % model.vertices.count)
                graph.remove(vertex: vertexOf.removeValue(forKey: v)!)
                for edge in model.edges where edge.source == v || edge.target == v { edgeOf[edge.id] = nil }
                model.edges.removeAll { $0.source == v || $0.target == v }
        }

        let vertexID = Dictionary(uniqueKeysWithValues: vertexOf.map { ($1, $0) })
        let edgeID = Dictionary(uniqueKeysWithValues: edgeOf.map { ($1, $0) })
        #expect(graph.vertexCount == model.vertices.count, "\(at): vertexCount")
        #expect(graph.edgeCount == model.edges.count, "\(at): edgeCount")
        #expect(Set(graph.vertices().map { vertexID[$0] ?? -1 }) == Set(model.vertices), "\(at): vertices()")
        #expect(Set(graph.edges().map { edgeID[$0] ?? -1 }) == Set(model.edges.map(\.id)), "\(at): edges()")
        for edge in model.edges {
            let endpoints = [graph.source(of: edgeOf[edge.id]!), graph.destination(of: edgeOf[edge.id]!)].map { $0.flatMap { vertexID[$0] } }
            #expect(endpoints == [edge.source, edge.target], "\(at): endpoints of edge \(edge.id)")
        }
        for v in model.vertices {
            let outgoing = graph.outgoingEdges(of: vertexOf[v]!).map { edgeID[$0] ?? -1 }.sorted()
            let incoming = graph.incomingEdges(of: vertexOf[v]!).map { edgeID[$0] ?? -1 }.sorted()
            let expectedOutgoing = model.edges.filter { $0.source == v }.map(\.id).sorted()
            let expectedIncoming = model.edges.filter { $0.target == v }.map(\.id).sorted()
            #expect(graph.outDegree(of: vertexOf[v]!) == expectedOutgoing.count, "\(at): out-degree of \(v)")
            #expect(graph.inDegree(of: vertexOf[v]!) == expectedIncoming.count, "\(at): in-degree of \(v)")
            #expect(outgoing == expectedOutgoing, "\(at): outgoing edges of \(v)")
            #expect(incoming == expectedIncoming, "\(at): incoming edges of \(v)")
        }
    }
}

/// Stateful, model-based tests: random sequences of additions and removals on every mutable storage backend.
@Suite(.replaySeed)
struct StorageModelProperties {

    @Test func adjacencyListMatchesTheModel() async {
        await propertyCheck(count: iterations, input: Step.sequences) { compare("AdjacencyList", AdjacencyList(), simple: false, $0) }
    }

    @Test func adjacencyMatrixMatchesTheModel() async {
        await propertyCheck(count: iterations, input: Step.sequences) { compare("AdjacencyMatrix", AdjacencyMatrix(), simple: true, $0) }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
        @Test func csrStorageMatchesTheModel() async {
            await propertyCheck(count: iterations, input: Step.sequences) {
                compare("CSR", StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage()), simple: false, $0)
                compare("Cached CSR", StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges()), simple: false, $0)
            }
        }

        @Test func cooStorageMatchesTheModel() async {
            await propertyCheck(count: iterations, input: Step.sequences) {
                compare("COO", StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage()), simple: false, $0)
                compare("Cached COO", StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges()), simple: false, $0)
            }
        }
    #endif
}
