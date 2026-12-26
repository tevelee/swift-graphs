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
                    !graph.hasRunOut, row[source] != nil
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
            let vertices = graph.centralityIndex().descriptors.elements
            let complete = base.forEachDistanceRow(from: vertices, in: graph, observation: observation) { source, row in
                var total = 0.0
                for vertex in vertices where vertex != source {
                    guard let cost = row[vertex] else {
                        if measure == .harmonic { continue }
                        scores[source] = 0
                        return
                    }
                    let value = convert(cost)
                    guard value.isFinite && value >= 0 else {
                        scores[source] = 0
                        return
                    }
                    if value > 0 { total += measure == .harmonic ? 1 / value : value }
                }
                switch measure {
                    case .closeness:
                        if total.isFinite {
                            scores[source] = closenessScore(count: vertices.count, total: total)
                        } else {
                            // Finite distances can overflow their sum. Rescale just that row
                            // before taking the reciprocal of the mean.
                            let scale = Double.greatestFiniteMagnitude
                            let scaled = vertices.reduce(0.0) { sum, vertex in
                                guard vertex != source, let cost = row[vertex] else { return sum }
                                return sum + convert(cost) / scale
                            }
                            scores[source] = closenessScore(count: vertices.count, total: scaled) / scale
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

        /// Uses the supplied distances for closeness centrality. Returns zero for unreachable destinations or a zero total distance.
        @inlinable
        public static func closeness<A: ShortestDistancesAlgorithm>(using strategy: A) -> Self
        where Self == DistanceCentrality<A>, A.Distance: BinaryInteger, A.Graph: VertexListGraph, A.Graph.VertexDescriptor: Hashable {
            .init(base: strategy, measure: .closeness, convert: { Double($0) })
        }

        /// Uses the supplied distances for closeness centrality. Returns zero for unreachable destinations or a zero total distance.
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
