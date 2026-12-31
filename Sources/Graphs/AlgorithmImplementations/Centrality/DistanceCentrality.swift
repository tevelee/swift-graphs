#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import OrderedCollections

    extension ShortestDistancesAlgorithm where Graph: VertexListGraph, Graph.VertexDescriptor: Hashable {
        /// Retain the capacity of one row while visiting sources in vertex order.
        @inlinable
        func forEachDistanceRow(
            from sources: [Graph.VertexDescriptor],
            in graph: Graph,
            observation: AlgorithmObservation<Event>?,
            visit: (Graph.VertexDescriptor, [Graph.VertexDescriptor: Distance]) -> Void
        ) -> Bool {
            let strategy = rowListingBinding(for: self, of: Graph.VertexDescriptor.self)?(sources) ?? self
            var row = SparsePropertyMap<Graph.VertexDescriptor, Distance>()
            for source in sources {
                if graph.hasRunOut { return false }
                row.values.removeAll(keepingCapacity: true)
                guard strategy.shortestDistances(from: source, in: graph, storingIn: &row, observation: observation),
                    !graph.hasRunOut, row[source] != nil, !graph.hasRunOut
                else { return false }
                visit(source, row.values)
            }
            return !graph.hasRunOut
        }
    }

    /// Centrality measured using a distance strategy. Observers receive the underlying search events.
    public struct DistanceCentrality<Base: ShortestDistancesAlgorithm>: CentralityAlgorithm
    where Base.Graph: VertexListGraph, Base.Graph.VertexDescriptor: Hashable {
        public typealias Graph = Base.Graph
        public typealias Event = Base.Event
        @usableFromInline enum Measure { case closeness, harmonic }
        @usableFromInline let base: Base
        @usableFromInline let measure: Measure
        @usableFromInline let convert: (Base.Distance) -> Double

        @inlinable
        init(base: Base, measure: Measure, convert: @escaping (Base.Distance) -> Double) {
            self.base = base
            self.measure = measure
            self.convert = convert
        }

        /// Computes outgoing distances once per vertex. A negative or nonfinite distance invalidates its score.
        /// If a search stops early, the result contains no scores.
        @inlinable
        public func centrality(in graph: Graph, observation: AlgorithmObservation<Event>?) -> CentralityResult<Graph.VertexDescriptor> {
            var scores: [Graph.VertexDescriptor: Double] = [:]
            let vertices = graph.vertexIndex().descriptors.elements
            let cancellation = GraphCancellation(Graph.self)
            let complete = base.forEachDistanceRow(from: vertices, in: graph, observation: observation) { source, row in
                // Equality, hashing and conversion can all run client code, including on the rescaled pass.
                func sum(rescaling: Bool) -> Double? {
                    var total = 0.0
                    for vertex in vertices {
                        let isSource = vertex == source
                        guard !cancellation.hasRunOut else { return nil }
                        if isSource { continue }
                        let distance = row[vertex]
                        guard !cancellation.hasRunOut else { return nil }
                        guard let distance else {
                            if measure == .harmonic { continue }
                            return 0
                        }
                        let value = convert(distance)
                        guard !cancellation.hasRunOut else { return nil }
                        guard value.isFinite && value >= 0 else { return 0 }
                        if value > 0 {
                            switch measure {
                                case .closeness: total += rescaling ? value / Double.greatestFiniteMagnitude : value
                                case .harmonic: total += 1 / value
                            }
                        }
                    }
                    return total
                }

                guard let total = sum(rescaling: false) else { return }
                switch measure {
                    case .closeness:
                        if total.isFinite {
                            scores[source] = closenessScore(count: vertices.count, total: total)
                        } else {
                            // Finite distances can overflow their sum. Rescale just that row.
                            guard let scaled = sum(rescaling: true) else { return }
                            scores[source] = closenessScore(count: vertices.count, total: scaled) / Double.greatestFiniteMagnitude
                        }
                    case .harmonic: scores[source] = total
                }
            }
            guard complete else { return .incomplete }
            return CentralityResult(values: scores, vertices: vertices)
        }
    }

    @inlinable
    func closenessScore(count: Int, total: Double) -> Double {
        total > 0 ? Double(count - 1) / total : 0
    }

    extension CentralityAlgorithm {
        /// Sums reciprocal hop counts to the other reachable vertices.
        @inlinable
        public static func harmonic<G: IncidenceGraph & VertexListGraph>() -> Self
        where Self == DistanceCentrality<BreadthFirstSearch<G>>, G.VertexDescriptor: Hashable {
            .harmonic(using: BreadthFirstSearch<G>())
        }

        /// Scores each vertex by the reciprocal of its mean distance to the other vertices.
        ///
        /// Supply a complete search with finite, nonnegative distances. A vertex
        /// scores zero if any destination is unreachable or the total distance is zero.
        @inlinable
        public static func closeness<A: ShortestDistancesAlgorithm>(using strategy: A) -> Self
        where Self == DistanceCentrality<A>, A.Distance: BinaryInteger, A.Graph: VertexListGraph, A.Graph.VertexDescriptor: Hashable {
            .init(base: strategy, measure: .closeness, convert: { Double($0) })
        }

        /// Scores each vertex by the reciprocal of its mean distance to the other vertices.
        ///
        /// Supply a complete search with finite, nonnegative distances. A vertex
        /// scores zero if any destination is unreachable or the total distance is zero.
        @inlinable
        public static func closeness<A: ShortestDistancesAlgorithm>(using strategy: A) -> Self
        where Self == DistanceCentrality<A>, A.Distance: BinaryFloatingPoint, A.Graph: VertexListGraph, A.Graph.VertexDescriptor: Hashable {
            .init(base: strategy, measure: .closeness, convert: { Double($0) })
        }

        /// Uses the supplied distances for harmonic centrality. Sums reciprocals of positive distances. Unreachable and zero-cost destinations contribute zero.
        @inlinable
        public static func harmonic<A: ShortestDistancesAlgorithm>(using strategy: A) -> Self
        where Self == DistanceCentrality<A>, A.Distance: BinaryInteger, A.Graph: VertexListGraph, A.Graph.VertexDescriptor: Hashable {
            .init(base: strategy, measure: .harmonic, convert: { Double($0) })
        }

        /// Uses the supplied distances for harmonic centrality. Sums reciprocals of positive distances. Unreachable and zero-cost destinations contribute zero.
        @inlinable
        public static func harmonic<A: ShortestDistancesAlgorithm>(using strategy: A) -> Self
        where Self == DistanceCentrality<A>, A.Distance: BinaryFloatingPoint, A.Graph: VertexListGraph, A.Graph.VertexDescriptor: Hashable {
            .init(base: strategy, measure: .harmonic, convert: { Double($0) })
        }
    }
#endif
