#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import OrderedCollections

    /// Bron-Kerbosch algorithm for finding all maximal cliques.
    ///
    /// This algorithm finds all maximal cliques using the Bron-Kerbosch algorithm
    /// with pivoting for improved performance. An edge joins its two ends whichever way it points, so on a
    /// directed graph the cliques are those of its underlying undirected graph.
    /// Self-loops and parallel edges do not affect clique membership.
    ///
    /// - Complexity: O(3^(n/3)) in worst case, but typically much faster in practice
    public struct BronKerboschCliqueDetection<Graph: IncidenceGraph & VertexListGraph>
    where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted while Bron-Kerbosch clique detection advances.
        public enum Event {
            /// Exploration of a clique candidate started.
            case cliqueExplorationStarted([Vertex])
            /// A maximal clique was found.
            case cliqueFound([Vertex])
            /// A pivot vertex was chosen.
            case pivotChosen(Vertex)
            /// The search backtracked to a clique candidate.
            case cliqueBacktracked([Vertex])
        }

        /// Typed selectors for Bron-Kerbosch events.
        public enum EventCases {
            /// Selects clique-exploration starts.
            public static var cliqueExplorationStarted: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .cliqueExplorationStarted(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects discovered maximal cliques.
            public static var cliqueFound: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .cliqueFound(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects chosen pivots.
            public static var pivotChosen: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .pivotChosen(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects backtracked clique candidates.
            public static var cliqueBacktracked: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .cliqueBacktracked(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// The graph to find cliques in.
        @usableFromInline
        let graph: Graph

        /// Creates a new Bron-Kerbosch clique detection algorithm.
        ///
        /// - Parameter graph: The graph to find cliques in
        @inlinable
        public init(on graph: Graph) {
            self.graph = graph
        }

        /// Finds all maximal cliques using Bron-Kerbosch with pivoting.
        ///
        /// - Parameter observation: An optional algorithm observation.
        /// - Returns: The clique detection result
        @inlinable
        public func findCliques(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CliqueDetectionResult<Vertex> {
            CliqueDetectionResult(cliques: Array(cliqueIterator(observation: observation)))
        }

        @usableFromInline struct Frame {
            @usableFromInline var remaining: Set<Int>
            @usableFromInline var explored: Set<Int>
            @usableFromInline var choices: IndexingIterator<[Int]>
            @inlinable init(remaining: Set<Int>, explored: Set<Int>, choices: IndexingIterator<[Int]>) {
                self.remaining = remaining
                self.explored = explored
                self.choices = choices
            }
        }

        @usableFromInline
        func neighborSets(_ vertices: OrderedSet<Vertex>, reciprocal: Bool) -> [Set<Int>] {
            if reciprocal {
                let outgoing = vertices.map { vertex in
                    Set(graph.successors(of: vertex).compactMap { $0 == vertex ? nil : vertices.firstIndex(of: $0) })
                }
                return outgoing.indices.map { index in outgoing[index].filter { outgoing[$0].contains(index) } }
            }
            let adjacency = graph.weakNeighborIndex(over: vertices)
            return vertices.map { vertex in
                Set(
                    (adjacency[vertex] ?? []).compactMap { next in
                        next == vertex ? nil : vertices.firstIndex(of: next)
                    }
                )
            }
        }

        @inlinable
        func cliqueIterator(
            minimumSize: Int = 0,
            required: Set<Vertex> = [],
            reciprocal: Bool = false,
            observation: AlgorithmObservation<Event>?
        ) -> AnyIterator<[Vertex]> {
            let vertices = OrderedSet(graph.vertices())
            let seeds = required.compactMap { vertices.firstIndex(of: $0) }.sorted()
            guard !vertices.isEmpty, vertices.count >= minimumSize, seeds.count == required.count else { return AnyIterator { nil } }
            // An edge joins its ends in either direction, as in the colorings, so the relation is symmetric.
            let neighbors = neighborSets(vertices, reciprocal: reciprocal)
            var clique: [Vertex] = []
            var stack: [Frame] = []
            let cancellation = GraphCancellation(Graph.self)

            func push(_ candidates: Set<Int>, _ excluded: Set<Int>) {
                observation?.receive(.cliqueExplorationStarted(clique))
                let pivot = Self.choosePivot(from: candidates.union(excluded), in: candidates, neighbors: neighbors)
                observation?.receive(.pivotChosen(vertices[pivot]))
                let choices = candidates.subtracting(neighbors[pivot]).sorted()
                stack.append(Frame(remaining: candidates, explored: excluded, choices: choices.makeIterator()))
            }

            func backtrack() {
                clique.removeLast()
                observation?.receive(.cliqueBacktracked(clique))
            }

            // Start at the required clique. Its common neighbors are exactly its possible extensions.
            var initial = Set(vertices.indices)
            for index in seeds {
                guard initial.contains(index) else { return AnyIterator { nil } }
                initial.formIntersection(neighbors[index])
                clique.append(vertices[index])
            }
            guard clique.count + initial.count >= minimumSize else { return AnyIterator { nil } }
            if initial.isEmpty {
                var emitted = false
                return AnyIterator {
                    guard !emitted, !cancellation.hasRunOut else { return nil }
                    emitted = true
                    observation?.receive(.cliqueFound(clique))
                    return clique
                }
            }
            push(initial, [])
            return AnyIterator {
                // A leaf stays on the current path until the next request.
                if clique.count > required.count { backtrack() }
                while !stack.isEmpty, !cancellation.hasRunOut {
                    let top = stack.count - 1
                    guard let index = stack[top].choices.next() else {
                        stack.removeLast()
                        if clique.count > required.count { backtrack() }
                        continue
                    }
                    let adjacent = neighbors[index]
                    let candidates = stack[top].remaining.intersection(adjacent)
                    let excluded = stack[top].explored.intersection(adjacent)
                    stack[top].remaining.remove(index)
                    stack[top].explored.insert(index)
                    guard clique.count + 1 + candidates.count >= minimumSize else { continue }
                    clique.append(vertices[index])
                    if candidates.isEmpty && excluded.isEmpty {
                        observation?.receive(.cliqueFound(clique))
                        return clique
                    }
                    push(candidates, excluded)
                }
                return nil
            }
        }

        @usableFromInline
        static func choosePivot(from choices: Set<Int>, in candidates: Set<Int>, neighbors: [Set<Int>]) -> Int {
            // Ties go to the earliest vertex in list order, so the search does not depend on set order.
            let scored = choices.sorted().lazy.map { vertex in
                let adjacent = neighbors[vertex]
                let (smaller, larger) = adjacent.count < candidates.count ? (adjacent, candidates) : (candidates, adjacent)
                let degree = smaller.reduce(0) { count, neighbor in count + (larger.contains(neighbor) ? 1 : 0) }
                return (vertex: vertex, degree: degree)
            }
            // The caller handles the empty union before choosing a pivot.
            return scored.max { $0.degree < $1.degree }!.vertex
        }
    }

    extension BronKerboschCliqueDetection: CliqueDetectionAlgorithm {
        @inlinable
        public func findCliques(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CliqueDetectionResult<Graph.VertexDescriptor> {
            BronKerboschCliqueDetectionAlgorithm<Graph>()
                .findCliques(in: graph, observation: observation)
        }
    }
#endif
