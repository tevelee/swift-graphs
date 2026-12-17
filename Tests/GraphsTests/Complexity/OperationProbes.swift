import Graphs

/// Copies share a cursor. A second iterator cannot silently replay the input.
final class CountedSequence<Element>: Sequence, IteratorProtocol {
    let elements: [Element]
    private(set) var iterations = 0
    private(set) var pulls = 0
    private(set) var yielded = 0

    init(_ elements: [Element]) { self.elements = elements }

    func makeIterator() -> CountedSequence {
        iterations += 1
        return self
    }

    func next() -> Element? {
        pulls += 1
        guard yielded < elements.count else { return nil }
        defer { yielded += 1 }
        return elements[yielded]
    }

    var consumedOnce: Bool { iterations == 1 && yielded == elements.count && pulls == yielded + 1 }
}

final class CountedMap<Value>: MutablePropertyMap {
    private(set) var reads: [Int] = []
    private(set) var writes: [Int] = []
    private(set) var values: [Int: Value] = [:]
    let fallback: Value

    init(_ fallback: Value) { self.fallback = fallback }

    subscript(key: Int) -> Value {
        get {
            reads.append(key)
            return values[key] ?? fallback
        }
        set {
            writes.append(key)
            values.updateValue(newValue, forKey: key)
        }
    }
}

/// Edge descriptors are input offsets, including for parallel edges.
final class CountedGraph: BidirectionalGraph, VertexListGraph {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int

    let arcs: [(Int, Int)]
    let adjacency: [[Int]]
    let incoming: [[Int]]
    private(set) var incomingRows: [Int] = []
    private(set) var incomingSequences: [CountedSequence<Int>] = []
    private(set) var incomingDegrees: [Int] = []
    private(set) var counts = 0
    private(set) var listings: [CountedSequence<Int>] = []
    private(set) var degrees: [Int] = []
    private(set) var rows: [Int] = []
    private(set) var sequences: [CountedSequence<Int>] = []
    private(set) var sources: [Int] = []
    private(set) var destinations: [Int] = []
    private(set) var costs: [Int] = []

    init(vertices: Int, arcs: [(Int, Int)]) {
        self.arcs = arcs
        var rows = Array(repeating: [Int](), count: vertices)
        var reversed = rows
        for (index, edge) in arcs.enumerated() {
            rows[edge.0].append(index)
            reversed[edge.1].append(index)
        }
        incoming = reversed
        adjacency = rows
    }

    var vertexCount: Int {
        counts += 1
        return adjacency.count
    }

    func vertices() -> CountedSequence<Int> {
        let listing = CountedSequence(Array(adjacency.indices))
        listings.append(listing)
        return listing
    }

    func outgoingEdges(of vertex: Int) -> CountedSequence<Int> {
        rows.append(vertex)
        let sequence = CountedSequence(adjacency[vertex])
        sequences.append(sequence)
        return sequence
    }

    func incomingEdges(of vertex: Int) -> CountedSequence<Int> {
        incomingRows.append(vertex)
        let sequence = CountedSequence(incoming[vertex])
        incomingSequences.append(sequence)
        return sequence
    }

    func inDegree(of vertex: Int) -> Int {
        incomingDegrees.append(vertex)
        return incoming[vertex].count
    }

    func outDegree(of vertex: Int) -> Int {
        degrees.append(vertex)
        return adjacency[vertex].count
    }

    func source(of edge: Int) -> Int? {
        sources.append(edge)
        return arcs[edge].0
    }

    func destination(of edge: Int) -> Int? {
        destinations.append(edge)
        return arcs[edge].1
    }

    func weight<W>(_ value: @escaping (Int) -> W) -> CostDefinition<CountedGraph, W> {
        .init { edge, graph in
            graph.costs.append(edge)
            return value(edge)
        }
    }

    var edgePulls: Int { sequences.reduce(0) { $0 + $1.yielded } }
    var localOnly: Bool { listings.isEmpty && counts == 0 }
}

enum GraphFamily: CaseIterable {
    case star, chain, dense, diamonds, disconnected, parallel

    /// Vertex zero reaches a known prefix, independently of any traversal.
    func make(size: Int) -> (graph: CountedGraph, reached: Range<Int>) {
        let steps = 0 ..< size
        switch self {
            case .star:
                return (CountedGraph(vertices: size + 1, arcs: steps.map { (0, $0 + 1) }), 0 ..< (size + 1))
            case .chain:
                return (CountedGraph(vertices: size + 1, arcs: steps.map { ($0, $0 + 1) }), 0 ..< (size + 1))
            case .dense:
                let arcs = steps.flatMap { u in steps.map { v in (u, v) } }
                return (CountedGraph(vertices: size, arcs: arcs), steps)
            case .diamonds:
                var arcs: [(Int, Int)] = []
                for index in steps {
                    let root = 3 * index
                    arcs += [(root, root + 1), (root, root + 2), (root + 1, root + 3), (root + 2, root + 3)]
                }
                return (CountedGraph(vertices: 3 * size + 1, arcs: arcs), 0 ..< (3 * size + 1))
            case .disconnected:
                let island = steps.map { ($0 + 2, $0 + 3) }
                return (CountedGraph(vertices: size + 3, arcs: [(0, 1)] + island), 0 ..< 2)
            case .parallel:
                return (CountedGraph(vertices: 2, arcs: Array(repeating: (0, 1), count: size)), 0 ..< 2)
        }
    }
}
