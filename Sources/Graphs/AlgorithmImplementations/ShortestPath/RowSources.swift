// Strategies that already enumerate every vertex can reuse the outer source
// listing. Streaming searches such as BFS still read just one source at a time.
protocol RowListingStrategy {
    associatedtype RowVertex
    func sharingListing(_ vertices: [RowVertex]) -> Self
}

// A sparse distance row does not need the names of unreachable vertices.
// Signed strategies still need the complete listing for their relaxation bounds.
protocol StreamingRowStrategy {
    func sharingIncidences() -> Self
}

// A sequence of roots needs the same input sharing as a sequence of sparse rows.
@usableFromInline
func sharingIncidences<Strategy>(of strategy: Strategy) -> Strategy? {
    (strategy as? any StreamingRowStrategy)?.sharingIncidences() as? Strategy
}

extension ObservedAlgorithm: StreamingRowStrategy where Base: StreamingRowStrategy {
    func sharingIncidences() -> Self {
        .init(base: base.sharingIncidences(), observation: observation)
    }
}

extension ObservedAlgorithm: RowListingStrategy where Base: RowListingStrategy {
    func sharingListing(_ vertices: [Base.RowVertex]) -> Self {
        .init(base: base.sharingListing(vertices), observation: observation)
    }
}

// Open the strategy without requiring constrained existential casts.
// Keep the listing lazy for strategies that stream one source at a time.
@usableFromInline
func rowListingBinding<Strategy, Vertex>(for strategy: Strategy, of _: Vertex.Type) -> (([Vertex]) -> Strategy)? {
    func prepare<S: RowListingStrategy>(_ value: S) -> (([Vertex]) -> Strategy)? {
        value.sharingListing as? ([Vertex]) -> Strategy
    }
    guard let shared = strategy as? any RowListingStrategy else { return nil }
    return prepare(shared)
}

@usableFromInline
struct RowSources<G: VertexListGraph, Strategy, Row>: Sequence {
    let graph: G
    let strategy: Strategy
    let sparse: Bool
    @usableFromInline let row: (Strategy, G.VertexDescriptor) -> Row

    @usableFromInline
    init(_ graph: G, using strategy: Strategy, sparse: Bool = false, row: @escaping (Strategy, G.VertexDescriptor) -> Row) {
        self.graph = graph
        self.strategy = strategy
        self.sparse = sparse
        self.row = row
    }

    @usableFromInline
    struct Iterator: IteratorProtocol {
        @usableFromInline typealias Vertex = G.VertexDescriptor
        @usableFromInline let rows: RowSources
        @usableFromInline var strategy: Strategy
        @usableFromInline var sources: G.Vertices.Iterator?
        @usableFromInline var listing: IndexingIterator<[Vertex]>?
        @usableFromInline let cancellation = GraphCancellation(G.self)
        @usableFromInline var finished = false

        // Bind the strategy once. Keep the per-row pull visible to clients
        // so Swift can specialize the concrete vertex iterator.
        @usableFromInline
        mutating func openSources() {
            if rows.sparse, let shared = sharingIncidences(of: strategy) {
                strategy = shared
                sources = rows.graph.vertices().makeIterator()
            } else if let bind = rowListingBinding(for: strategy, of: Vertex.self) {
                let vertices = cancellation.collected(rows.graph.vertices())
                strategy = bind(vertices)
                listing = vertices.makeIterator()
            } else {
                sources = rows.graph.vertices().makeIterator()
            }
        }

        @inlinable
        mutating func next() -> Row? {
            // A later request may come from a task that was never cancelled.
            guard !finished else { return nil }
            let row = advance()
            if row == nil { finished = true }
            return row
        }

        @inlinable
        mutating func advance() -> Row? {
            guard !cancellation.hasRunOut else { return nil }
            if sources == nil && listing == nil { openSources() }
            guard !cancellation.hasRunOut, let source = listing?.next() ?? sources?.next(), !cancellation.hasRunOut else { return nil }
            let result = rows.row(strategy, source)
            return cancellation.hasRunOut ? nil : result
        }
    }

    @usableFromInline
    func makeIterator() -> Iterator {
        Iterator(rows: self, strategy: strategy)
    }
}
